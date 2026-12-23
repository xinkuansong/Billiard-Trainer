"""One local change ledger, independent of the query and page caches."""
from pathlib import Path
import json, re, os, collections
from contextlib import nullcontext
import lifecycle as pub, assess, followup

# Keep the development workflow itself visible to the change ledger without
# treating its instructions, receipts or generated editions as product facts.
CONTROL_FILES=(
    '.agents/skills/*/SKILL.md','.agents/skills/*/agents/openai.yaml',
    '.cursor/skills/*/SKILL.md','.cursor/agents/*.md',
    'scripts/handbook/*.py','scripts/handbook/*.cjs','scripts/handbook/reader.html',
    'scripts/handbook/README.md','docs/handbook/assessments/*.json','scripts/Makefile'
)
CONFIG_METADATA={'Config/Debug.xcconfig','Config/Release.xcconfig',
                 'Config/WeChatLinks.xcconfig','Config/WeChat.entitlements'}
IDENTIFIER=re.compile(r'(?<!\d)1[3-9]\d{9}(?!\d)|[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}',re.I)

def private_labels(k,watch):
    # Some previous inventories have UUID-named test attachments. Compare old
    # and new with the same opaque key without losing change detection.
    # A hexadecimal digest can itself contain phone-like digits. Only redact
    # source paths, never re-hash the opaque keys stored by a previous sync.
    return {('redacted/'+k.digest(s) if IDENTIFIER.search(s) and
             not re.fullmatch(r'redacted/[0-9a-f]{64}',s) else s):v for s,v in watch.items()}

def control_path(name):
    path=Path(name)
    return any(len(path.parts)==len(Path(pattern).parts) and path.match(pattern) for pattern in CONTROL_FILES)

def restricted_name(k,name):
    # IconToken.swift and other design tokens are source files, not credentials.
    design=name.startswith('CuePhys/Core/DesignSystem/') and name.endswith('.swift')
    return (k.SENSITIVE.search(name) or re.search(r'(?i)password|secret|credential|private|(?:^|/)certificates?/|\.key(?:$|/)|\.env|\.p12|\.pem|\.mobileprovision|[\\#%:?\x00-\x1f]',name)
            or ('token' in name.lower() and not design))

def inventory(k,d):
    # No file contents are written. Large media outside the evidence set use stat markers.
    out={}
    for base in ['CuePhys','CuePhysTests','CuePhysUITests','CuePhysLiveActivity','content',
                 'backend','Packages','docs','tasks','scripts','.kiro','.cursor/rules','CuePhys.xcodeproj']:
        root=k.ROOT/base
        if root.is_symlink():continue
        for folder,dirs,files in os.walk(root):
            p=Path(folder)
            dirs[:]=[n for n in dirs if not n.startswith('.') and n not in
                      ('node_modules','build','output','tmp','vendor','DerivedData','handbook','product-handbook','private','secrets','credentials','xcuserdata')]
            for n in files:
                if n.startswith('.') or n=='PROGRESS.md':continue
                f=p/n
                if f.suffix.lower() not in {'.txt','.json','.md','.mdc','.csv','.tsv','.swift','.js','.ts','.py','.yml','.plist','.strings','.xcstrings','.metal','.usdz','.png','.heic','.jpg','.webp','.scn','.m4a','.wav','.mp4','.mov','.pbxproj','.sh'}:continue
                name=str(f.relative_to(k.ROOT))
                if name in d['hashes']:out[name]=d['hashes'][name];continue
                if k.contract.PROTECTED.search(name) or restricted_name(k,name):continue
                if f.is_symlink() or not f.is_file():continue
                st=f.stat()
                out[name]=k.sha(f.read_bytes()) if st.st_size<524288 and f.suffix.lower() not in ('.png','.jpg','.heic','.wav','.m4a','.webp') else 'stat:'+str(st.st_size)+'/'+str(st.st_mtime_ns)
    for n in ('project.yml','AGENTS.md'):
        if (k.ROOT/n).is_file():out[n]=k.stamp(n)
    for pattern in CONTROL_FILES:
        for f in k.ROOT.glob(pattern):
            n=str(f.relative_to(k.ROOT))
            if not restricted_name(k,n) and f.resolve()==f and f.is_file():
                out[n]=k.sha(k.read_bytes(f))
    for n in CONFIG_METADATA:
        f=k.ROOT/n
        if f.resolve()==f and f.is_file():
            st=f.stat()
            out[n]=f'stat:{st.st_size}/{st.st_mtime_ns}/{st.st_ctime_ns}'
    return private_labels(k,out)

def ledger(k,d):
    if not d or 'audit' not in d:return dict(events={},reviews={},history=[],watch={},pending=[],signals={})
    p=k.TASK/'audit'/d['audit']/'state.json'
    data=k.read_bytes(p)
    k.require(k.digest({'state.json':k.sha(data)})[:20]==d['audit'],'altered ledger')
    return json.loads(data)

def event_data(k,a):
    if not a.event:
        k.require(a.command!='review','receipt required')
        return {}
    k.require(a.command in ('review','sync','reconcile'),'wrong operation')
    k.require(not a.event.is_symlink() and a.event.resolve().is_relative_to(k.ROOT),'unsafe event location')
    data=json.loads(k.read_bytes(a.event.resolve()))
    k.require(isinstance(data,dict) and not k.SENSITIVE.search(json.dumps(data,ensure_ascii=False)),'unsafe event')
    basic={'id','base','scope'}
    required=basic|({'claim','decision','reviewer','sources','input'} if a.command=='review' else {'task','objects','reason','type','author'})
    if a.command=='review' and 'reviews' in data:
        required=basic|{'reviews','reviewer'}
        k.require(isinstance(data['reviews'],list) and data['reviews'],'empty review')
        for x in data['reviews']:
            k.require(set(x)=={'claim','input','sources','decision'} and isinstance(x['sources'],list),'bad claim fields')
        k.require(len(set(x['claim'] for x in data['reviews']))==len(data['reviews']),'duplicate decision')
    k.require(required<=data.keys()<=required|{'verification','missing','rollback','target','occurred'},'invalid fields')
    for key,value in data.items():
        if key=='reviews':continue
        if key in ('objects','sources'):
            k.require(isinstance(value,list) and value and all(isinstance(x,str) and x for x in value),'empty references')
        else:k.require(isinstance(value,str) and 0<len(value.strip())<=800,'bad value')
    k.require(k.contract.ID.fullmatch(data['id']) and data['scope']=='WORK','invalid identity')
    if 'type' in data:k.require(data['type'] in ('code','decision','correction','service','device','content','withdrawal'),'wrong event type')
    return data

def comparable(x):
    out=assess.original(x)
    out['claims']=[{k:v for k,v in c.items() if k not in ('review_state','input')} for c in x['claims']]
    return out

def difference(k,old,d,previous,watch):
    left,right=k.table(old['items']),k.table(d['items'])
    changed=k.source_diff(old['hashes'],d['hashes'])
    docs={i for i in left.keys()&right.keys() if comparable(left[i])!=comparable(right[i])}
    files=k.source_diff(previous,watch) if previous else set()
    gone,new=files-watch.keys(),files-previous.keys()
    by_hash=collections.defaultdict(list)
    for p in gone:by_hash[previous[p]].append(p)
    moves={s:by_hash[watch[s]] for s in new if watch[s] in by_hash and not watch[s].startswith('stat:')}
    return dict(added=sorted(right.keys()-left.keys()),removed=sorted(left.keys()-right.keys()),cards=sorted(docs),
                sources=sorted(changed),new_files=sorted(new),deleted_files=sorted(gone),possible_renames=moves,
                unmapped=sorted(s for s in files-(old['hashes'].keys()|d['hashes'].keys()) if not control_path(s)),
                rulings=sorted(k.source_diff(old.get('rulings',{}),d.get('rulings',{}))),
                rules=sorted(k.source_diff(old['generator'],d['generator'])),files=sorted(files))

def bind(k,d,state):
    items=d['items']
    claims={}
    by=k.table(items)
    deps={i['id']:[r['to'] for r in i['relations'] if r['type'] in k.contract.PROPAGATE] for i in items}
    signatures={i['id']:k.digest([comparable(i),[c['input'] for c in i['claims']],state['signals'].get(i['id'])]) for i in items}
    for obj,h in d.get('proofs',{}).items():
        if obj in signatures:signatures[obj]=k.digest([signatures[obj],h])
    for obj,x in by.items():
        path=[obj]; seen=set(path)
        for node in path:
            for dep in deps[node]:
                if dep not in seen:path.append(dep);seen.add(dep)
        upstream=sorted(signatures[n] for n in seen-{obj})
        for c in x['claims']:
            c['input']=k.digest([c['input'],upstream,state['signals'].get(obj),d['generator'].get('contract.py'),x.get('visibility'),d['hashes'].get(x.get('card'))])
            claims[c['id']]=c
    return claims

def run(k,a):
    write=a.command in ('build','sync','review','reconcile') and not a.preview
    with pub.writer(k) if write else nullcontext():
        return update(k,a,write)

def update(k,a,write):
    old=k.current()
    recovered=False
    backup=k.TASK/'audit/HEAD.json'
    if old is None and backup.exists():
        old=k.load_edition(json.loads(k.read_bytes(backup))['generation'])
        recovered=True
    k.require(not old or 'current.unavailable' not in old['missing'],'recover current manually')
    original=old and old['generation']
    state=ledger(k,old)
    event=event_data(k,a)
    if event and event['id'] in state['events']:
        k.require(state['events'][event['id']]['hash']==k.digest(event),'duplicate event conflict')
        return dict(status='replay',generation=original,id=event['id'])
    if event:k.require(event['base']==original,'stale base')
    full=a.full or a.command in ('verify','reconcile')
    d=k.trial(k.SELECTED,old,full)
    d['coverage']=list(k.SELECTED)
    if old:k.require(set(old.get('coverage',[]))<=set(k.SELECTED),'coverage narrowed')
    broken=[n for n in d['missing'] if '.unavailable' in n or '.empty' in n or 'Error' in n]
    if broken:return dict(status='incomplete',missing=broken,error=True)
    watch=inventory(k,d)
    previous=private_labels(k,state['watch'])
    diff=difference(k,old or d,d,previous,watch)
    note=getattr(a,'note',{})
    annotation=False
    registration='none'
    if note.get('mode')=='hook':
        if set(note['paths']).intersection(diff['files']+diff['sources']):
            registration='fallback'
    elif note.get('mode')=='finish':
        # A concurrent publisher may already have captured both tasks' file changes.
        # Preserve each task's attribution once for the observed content revision.
        paths=note['paths']
        key=k.digest([note,[watch.get(s,d['hashes'].get(s)) for s in paths]])
        seen=state.get('annotations',{})
        owned=set(paths).intersection(diff['files']+diff['sources'])
        annotation=(key not in seen and not owned and any(set(paths).intersection(
            r['change']['files']+r['change']['sources']) for r in reversed(state['history'])))
        if key in seen:registration='recorded'
        if annotation or owned:
            state.setdefault('annotations',{})[key]=note['task']
            registration='added'
    before=old['items'] if old else []
    items=d['items']
    left,right=k.table(before),k.table(items)
    seeds=set(diff['added']+diff['removed']+diff['cards'])
    if event and 'objects' in event:
        k.require(set(event['objects'])<=left.keys()|right.keys(),'unknown reference')
        for obj in event['objects']:
            state['signals'][obj]=event['id']
            seeds.add(obj)
    # Changes to rule semantics invalidate previous reviews, layout-only changes do not.
    code=set(diff['rules'])-{'sitegen.py','reader.py','lifecycle.py','maintenance.py'}
    if old and 'audit' in old and code:
        for x in items:
            if 'contract.py' in code or x.get('provider','')+'.py' in code or ('chronicle.py' in code and x['id'].startswith('archive.')):
                seeds.add(x['id'])
    # Compare both generations of the graph. A removed edge must not hide the old consumer.
    raw=set(diff['sources'])
    for group in [left,right]:
        for obj,x in group.items():
            if any(s in raw or s.split('#')[0] in raw for s in x['sources']+[x.get('card','')]):seeds.add(obj)
    old_paths=k.closure(before,seeds)
    new_paths=k.closure(items,seeds)
    impacted=set(old_paths)|set(new_paths)
    changed_proof=k.source_diff((old or {}).get('proofs',{}),d.get('proofs',{}))
    proof_impact=set(k.closure(before,changed_proof))|set(k.closure(items,changed_proof))
    claims=bind(k,d,state)
    dirty=set(state['pending'])
    # New inventory rows already carry a provisional or conflict state. The first
    # controlled run imports the pre-ledger prototype without fabricating reviews.
    outdated=set(d['stale'])|(impacted if 'audit' in (old or {}) else set())
    dirty.update(c['id'] for x in items if x['id'] in outdated and
                 (x['id'] in left or x['state']=='已核' or x['id'] in d['stale']) for c in x['claims'])
    dirty.intersection_update(claims)
    if old:
        prior={c['id']:c for x in before for c in x['claims']}
        for id,c in claims.items():
            if 'audit' in old and id in prior and c['input']!=prior[id]['input']:dirty.add(id)
    # A changed extractor or indirect edge invalidates the previous approval
    # even if the rendered statement happens to be identical. Retain its event.
    for key in list(state['reviews']):
        if key.split('/')[0] in impacted or key not in claims:
            del state['reviews'][key]
    if a.command=='review':
        k.require(not recovered,'restore generation first')
        for part in event.get('reviews',[event]):
            receipt={key:event[key] for key in ['scope','reviewer','id']}
            receipt.update(part)
            c=claims[receipt['claim']]
            k.require(c['id'].split('/')[0] not in impacted,'review target changed')
            k.require(receipt['decision'] in ('accept','reject') and k.contract.approved(c,dict(receipt,decision='accept')),'bad receipt')
            k.require(not any(d['hashes'][s]=='missing' or d['evidence'][s].get('mode') in ('changed','ambiguous','missing') for s in c['sources']),'check source first')
            state['reviews'][c['id']]=receipt
            dirty.add(c['id'])
    for key,c in claims.items():
        receipt=state['reviews'].get(key,{})
        if receipt and k.contract.approved(c,receipt):dirty.discard(key)
        c['review_state']='待核' if key in dirty else ('已复核' if receipt and k.contract.approved(c,receipt) else '见原件')
    d['stale']=sorted({s.split('/')[0] for s in dirty})
    before_assessment=d['stale']
    assess.project(k,d)
    followup.snapshot(d)
    revisions=proof_impact|set(diff['rulings'])|{x['id'] for x in items if x['id'] in left and
                left[x['id']].get('assessment')!=x.get('assessment')}
    state.update(pending=sorted(dirty),watch=watch)
    d['freshness']=dict(search=d['inputs'],page=d['inputs'],review='per-claim')
    report=dict(base=original,scope='WORK',coverage=d['coverage'],sources=len(d['evidence']),watched=len(watch),
                items=len(right),changes=diff,direct=sorted(seeds|changed_proof),indirect=sorted((impacted|proof_impact)-(seeds|changed_proof)),
                retired=sorted(impacted-right.keys()),active=sorted((impacted|proof_impact)&right.keys()),pending=d['stale'],
                unreviewed=len(dirty),missing=d['missing'],recovered=recovered,
                reused=sum(1 for s in d['meta'] if not full and old and old['meta'].get(s)==d['meta'][s]))
    report.update(followup.summary(d,set(d['stale'])))
    if a.args:
        report['targets']=sorted(set(k.closure(before,a.args))|set(k.closure(items,a.args)))
    if note:
        report['registration']=registration
        report['untracked_paths']=sorted(set(note['paths'])-watch.keys()-d['hashes'].keys()
                                         -set(diff['deleted_files'])-set(diff['sources']))
    if old and old.get('comparison') and not any(diff.values()) and not event:
        d['comparison']=old['comparison']
    else:
        d['comparison']=dict(base=original,site=bool(original and (k.DOC/'editions'/original/'index.html').exists()),
            added=diff['added'],changed=sorted((set(diff['cards'])|impacted|revisions)-set(diff['added'])-set(diff['removed'])),
            removed=diff['removed'],pending=[x['id'] for x in items if x['state']!='已核' or x['id'] in d['stale']],
            missing=sorted(set(d['missing']+diff['unmapped'])))
    if a.command=='verify':
        fast=k.trial(k.SELECTED,old,False)
        fast['coverage']=d['coverage']
        fast['comparison']=d['comparison']
        bind(k,fast,state)
        for x in fast['items']:
            for c in x['claims']:c['review_state']=claims[c['id']]['review_state']
        fast['stale']=before_assessment
        assess.project(k,fast)
        followup.snapshot(fast)
        k.require(pub.visible(fast)==pub.visible(d),'full/fast diverged')
        if old:
            folder=k.DOC/'editions'/original
            for name,h in json.loads(k.read_bytes(folder/'manifest.json')).items():
                k.require(k.sha(k.read_bytes(folder/name))==h,'incomplete generation')
            if (folder/'index.html').exists():
                import sitegen
                k.require(sitegen.render(dict(d,date=old['date']))==sitegen.render(dict(fast,date=old['date'],freshness=d['freshness'])),'site divergence')
        if old and old.get('generator') == d['generator']:
            k.require(old.get('followup') == d['followup'] or any(diff.values()),'pending queue drift')
        report['equivalent']=True
    if not write:
        report['status']='preview' if any(diff.values()) or event else 'unchanged'
        if a.command in ('check','verify'):report['error']=bool(any(diff.values()) or not old or recovered)
        return report
    if any(diff.values()) or event or not original or annotation:
        # A retry may discover another session's edit. Keep it in the global
        # diff without attributing it to a task that was already recorded.
        note=event or (note if registration in ('added','fallback') else {})
        task=note.get('task',a.command)
        decisions={x['claim'].split('/')[0] for x in event.get('reviews',[event]) if 'claim' in x}
        record=dict(task=task,base=original,time=k.now(),objects=sorted(impacted|revisions|decisions),
            change=diff,after=d['inputs'],reason=note.get('reason','原件核差，过程及原因未登记' if old else '首次收录'),
            verification=note.get('verification','待核'),rollback=note.get('rollback','按旧代查证'),
            first_release=None,missing=event.get('missing','实际分发与用户验收另核'))
        if note and not event:
            record['session']=dict(paths=note['paths'],mode=note['mode'],scope='工作区合并差异，任务说明只适用于所列路径')
            if annotation:
                record['objects']=sorted(set(record['objects'])|set(k.closure(items,note['paths'])))
        if event:
            record['id']=event['id']
            state['events'][event['id']]=dict(payload=event,hash=k.digest(event),time=record['time'])
        state['history'].append(record)
    k.require(k.fingerprint(d['hashes'],None if full else d)[0]==d['hashes'],'input drift')
    k.require(assess.tags(k,*assess.load(k))==d['rulings'],'decision drift')
    key=pub.write_once(k,k.TASK/'audit',{'state.json':pub.encode(state)})
    d['audit']=key
    d['recent']=[{n:r[n] for n in ('time','task','reason','base','objects','verification','missing') if n in r} for r in state['history'][-12:]]
    site=a.site or bool(original and (k.DOC/'editions'/original/'index.html').exists())
    generation,status=pub.publish(k,old,d,site)
    head=pub.encode(dict(generation=generation)).decode()
    if recovered:k.atomic(k.INDEX,head)
    if not backup.exists() or k.read_bytes(backup)!=head.encode():k.atomic(backup,head)
    if site:
        redirect='<!doctype html><html lang="zh"><meta charset="utf-8"><meta http-equiv="refresh" content="0;url=editions/'+generation+'/index.html"><title>CuePhys 产品全书</title><a href="editions/'+generation+'/index.html">打开当前全书</a></html>'
        target=k.DOC/'index.html'
        if not target.exists() or k.read_bytes(target)!=redirect.encode():k.atomic(target,redirect)
    return dict(report,status=status,generation=generation)
