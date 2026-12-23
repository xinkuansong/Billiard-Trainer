#!/usr/bin/env python3
"""Offline source-bound handbook. Only curated metadata and derived local inventories."""
import argparse, csv, datetime, hashlib, importlib, json, os, re, sys, tempfile, unicodedata
from pathlib import Path
from collections import defaultdict
ROOT=Path(__file__).resolve().parents[2]
CODE=Path(__file__).resolve().parent
sys.path.insert(0,str(ROOT/'scripts/handbook'))
import contract, assess, followup
DOC=ROOT/'docs/handbook'
TASK=ROOT/'tasks/product-handbook'
INDEX=DOC/'CURRENT.json'
VOLUMES=['产品总览','功能大全','界面与交互','训练与教学','物理与算法','场景与资产','技术架构','账号与数据','会员与商业化','国际化与品牌','质量与测试','发布与运维']
VOLS={'V%02d'%(i+1):n for i,n in enumerate(VOLUMES)}
PROVIDERS=('content','surfaces','systems','engineering','inventory')
SENSITIVE=re.compile(r'PRIVATE KEY-----|(?:Bearer|Basic)\s+[a-zA-Z0-9+/=.]{20,}|[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}|/Users/|(?:api[_-]?key|token|password|secret)\s*[:=]\s*\S+|FAKE_PRIVATE_|<\s*/?\s*(script|iframe|img|svg|object|embed)\b|javascript:',re.I)
RX=re.compile(r'^(.+?)(?:#L(\d+)(?:-L?(\d+))?)?$')
ALLOWED={'docs','tasks','scripts','CuePhys','CuePhysTests','CuePhysUITests','CuePhysLiveActivity','CuePhys.xcodeproj','project.yml','.kiro','content','backend','Packages','AGENTS.md','website','tests'}
def require(test,why):
    if not test:raise ValueError(why)
def sha(data):return hashlib.sha256(data).hexdigest()
def digest(data):return sha(json.dumps(data,sort_keys=True,ensure_ascii=False,separators=(',',':')).encode())
def locate(source,root=None):
    if root is None:root=ROOT
    m=RX.fullmatch(source)
    require(m is not None,'bad source')
    name,a,b=m.groups()
    require(not contract.PROTECTED.search(name),'excluded path')
    if a:require(0<int(a)<=int(b or a),'bad line range')
    path=Path(name)
    require(path.parts and path.parts[0] in ALLOWED and '..' not in path.parts and not path.is_absolute() and
            not any(x.startswith('.') and x!='.kiro' for x in path.parts) and not re.search(
                r'[#\\\x00-\x1f:%?]|(?:private|secrets?|credentials|\.env|\.p12|\.pem|\.key|\.mobileprovision|\.log|\.sqlite|\.xcconfig)(?:/|$)|^tasks/product-handbook/(?:ACCEPTANCE|QUESTIONS|runs/)',name,re.I),'disallowed source '+name)
    base=root
    if path.parts[0]=='website':
        base=root.parent/'23.website/company-site'
        path=Path(*path.parts[1:])
        require(str(path)=='docs/R5-CANDIDATE.md','not registered')
    f=base/path
    require(not SENSITIVE.search(name),'restricted source')
    require(not base.is_symlink() and f.resolve()==base.resolve()/path and not f.is_symlink(),'symlink '+name)
    return f,int(a or 0),int(b or a or 0)
def stamp(source,root=None):
    if root is None:root=ROOT
    p,a,b=locate(source,root)
    if not p.is_file():return 'missing'
    if a:
        lines=p.read_bytes().splitlines(keepends=True)
        if b<a or b>len(lines):return 'missing'
        return sha(b''.join(lines[a-1:b]))
    with p.open('rb') as f:
        h=hashlib.sha256()
        for chunk in iter(lambda:f.read(262144),b''):h.update(chunk)
    return h.hexdigest()
def sources_table():
    return contract.anchors(TASK/'SOURCES.tsv',locate)[0]

def authored():
    for folder in ('cards','changes'):
        for f in sorted((DOC/folder).glob('*/*.md')):
            locate(str(f.relative_to(ROOT)))
            text=f.read_text()
            m=re.match(r'^# [^\n]+\n+```json\n(.*?)\n```\n+(.*)',text,re.S)
            require(m is not None,'malformed card')
            it=json.loads(m[1])
            require(it['id']==f.stem,'wrong card')
            it.update(body=m[2].strip(),card=str(f.relative_to(ROOT)))
            yield it

def validate(items):
    ids=set()
    for i in items:
        k=i['id']
        require(re.fullmatch(r'[a-zA-Z0-9_.-]+',k) and k not in ids and k not in ('.','..','__proto__','constructor','prototype'),'duplicate or invalid id '+k)
        ids.add(k)
        require((i.get('schema',1)==1 or (i.get('schema')==2 and i.get('claims') and 'relations' in i)) and i.get('scope','WORK')=='WORK' and i['volume'] in VOLS and
                i['state'] in ('已核','待核','冲突','过期'),'schema/scope/state '+k)
        require(i.get('visibility','internal')=='internal','not internal '+k)
        require(all(isinstance(i.get(j),str) and i[j].strip() for j in ('title','body','summary')) and
                all(isinstance(i.get(j),list) and all(isinstance(v,str) and v for v in i[j]) for j in ('aliases','sources','related')) and i['sources'],'empty fields '+k)
        require(not SENSITIVE.search(json.dumps(i,ensure_ascii=False)),'restricted data '+k)
        for s in i['sources']:locate(s)
    for i in items:
        missing=set(i['related'])-ids
        require(not missing,'dangling '+i['id']+' '+str(missing))
        require(i['id'] not in i['related'],'self relation '+i['id'])
    return items
def reverse(items):
    rev=defaultdict(set)
    for item in items:
        if 'relations' in item:
            links=[edge['to'] for edge in item['relations'] if edge['type'] in contract.PROPAGATE]
        else:links=item['related']
        for dep in links:rev[dep].add(item['id'])
    return rev

def roots(items,names):
    names=set(names)
    return {i['id'] for i in items if i['id'] in names or
            any(alias in names for alias in i.get('aliases',[])) or
            any(s in names or s.split('#')[0] in names for s in i['sources']+i.get('assessment',{}).get('evidence',[])+([i['card']] if 'card' in i else []))}
def touched(items,names):
    rev=reverse(items)
    direct=roots(items,names)
    allids=set(direct)
    stack=list(direct)
    while stack:
        for k in rev[stack.pop()]:
            if k not in allids:allids.add(k);stack.append(k)
    return sorted(direct),sorted(allids-direct)
from reader import norm,tokens,rank
def atomic(path,data):
    path.parent.mkdir(exist_ok=True,parents=True)
    with tempfile.NamedTemporaryFile(mode='w',dir=path.parent,delete=False,encoding='utf-8') as f:
        f.write(data)
    os.replace(f.name,path)
def collect(providers=None):
    items,_,_=gather(PROVIDERS if providers is None else providers)
    return items

def gather(providers):
    groups,details=contract.anchors(TASK/'SOURCES.tsv',locate)
    items=list(authored())
    gaps=[]
    for name in providers:
        require(name in PROVIDERS,'unknown provider')
        if not (CODE/(name+'.py')).is_file():
            gaps.append(name+'.unavailable')
            continue
        try:
            mod=importlib.import_module(name)
            group=list(mod.entries(ROOT))
        except (ValueError, OSError, KeyError, TypeError, IndexError, ImportError, SyntaxError) as exc:
            gaps.append(name+'.'+type(exc).__name__)
            continue
        if not group:gaps.append(name+'.empty')
        for x in group:x['provider']=name
        items.extend(group)
    items=[contract.normalize(x,groups) for x in items]
    items.sort(key=lambda x:x['id'])
    # A deliberately partial or unavailable extractor must never make the other
    # primary sources unreadable. Only allow known external namespaces here.
    namespaces={'engineering':'engineering','inventory':'inventory','archive':'inventory',
                'asset':'surfaces','view':'surfaces','systems':'systems','bank':'content','theory':'content'}
    offline=(set(PROVIDERS)-set(providers))|{x.split('.')[0] for x in gaps}
    ids={x['id'] for x in items}
    for x in items:
        unavailable={target for target in x['related'] if target not in ids and
                     namespaces.get(target.split('.')[0]) in offline}
        if unavailable:
            x['related']=[target for target in x['related'] if target not in unavailable]
            x['relations']=[edge for edge in x['relations'] if edge['to'] not in unavailable]
            x['unavailable_links']=sorted(unavailable)
            if x['state']=='已核':x['state']='待核'
            gaps.extend('unavailable-link:'+s for s in sorted(unavailable))
        if x.get('provider') and x['id'].endswith('.coverage') and x['state']!='已核':gaps.append(x['id'])
    validate(items)
    contract.check(items,locate)
    return items,gaps,details
def now():return datetime.datetime.now().astimezone().isoformat(timespec='seconds')
def table(items):
    return {c['id']:c for c in items}
def diff(a,b):
    x,y=table(a['items']),table(b['items'])
    return dict(added=sorted(y.keys()-x.keys()),removed=sorted(x.keys()-y.keys()),changed=sorted(k for k in x.keys()&y.keys() if x[k]!=y[k]))
def source_set(items):
    return sorted({r for it in items for r in it['sources']+([it['card']] if 'card' in it else [])})
def fingerprint(refs,previous=None):
    # Only reuse file hashes with an identical inode, size and nanosecond timestamps.
    by_path=defaultdict(list)
    for ref in refs:by_path[ref.split('#')[0]].append(ref)
    hashes={}; meta={}
    for name,group in by_path.items():
        path=locate(name)[0]
        if not path.is_file():
            hashes.update((r,'missing') for r in group);continue
        st=path.stat()
        key=[st.st_dev,st.st_ino,st.st_size,st.st_ctime_ns,st.st_mtime_ns]
        meta[name]=key
        same=previous and previous.get('meta',{}).get(name)==key
        lines=None
        for r in group:
            if same and r in previous['hashes']:value=previous['hashes'][r]
            elif r==name:value=stamp(r)
            else:
                if lines is None:lines=path.read_bytes().splitlines(keepends=True)
                _,a,b=locate(r)
                value=sha(b''.join(lines[a-1:b])) if 0<a<=b<=len(lines) else 'missing'
            hashes[r]=value
        end=path.stat()
        require(key==[end.st_dev,end.st_ino,end.st_size,end.st_ctime_ns,end.st_mtime_ns],'source changed while reading '+name)
    return hashes,meta
def source_diff(a,b):
    return {k for k in a.keys()|b.keys() if a.get(k)!=b.get(k)}

def setup(root):
    global ROOT,DOC,TASK,INDEX
    ROOT=root.resolve()
    DOC=ROOT/'docs/handbook';TASK=ROOT/'tasks/product-handbook'
    INDEX=DOC/'CURRENT.json'
    for p in (DOC,TASK,DOC/'editions',TASK/'audit'):
        require(p.resolve()==p,'unsafe directory')

def read_bytes(p):
    require(p.resolve()==p and p.is_file(),'unsafe file')
    return p.read_bytes()
def pointer():
    return json.loads(read_bytes(INDEX)) if INDEX.exists() else None
def load_edition(name):
    require(re.fullmatch('[a-f0-9]{20}',name),'invalid edition')
    folder=DOC/'editions'/name
    manifest=json.loads(read_bytes(folder/'manifest.json'))
    require(digest(manifest)[:20]==name,'manifest changed')
    data=read_bytes(folder/'handbook.json')
    require(sha(data)==manifest['handbook.json'],'edition changed')
    d=json.loads(data)
    validate(d['items'])
    contract.check(d['items'],locate)
    d['generation']=name
    return d

def current():
    info=pointer()
    if not info:return None
    try:return load_edition(info['generation'])
    except (ValueError,OSError,KeyError,TypeError):
        if not info.get('previous'):return None
        d=load_edition(info['previous'])
        d['missing'].append('current.unavailable');return d

def history(scope):
    import receipts
    key=scope.split('/')
    require(len(key)==3,'历史需版本/Build/收件号')
    raw,r=receipts.read_verified(ROOT/'releases',*key)
    require(not r.get('conflicts'),'ambiguous receipt')
    d=json.loads(raw)
    validate(d['items'])
    d['scope']=scope
    d['generation']=sha(raw)[:20]
    d['released']=bool(r.get('released') and not r.get('fixture'))
    d['fixture']=bool(r.get('fixture'))
    d['missing']=sorted(set(d.get('missing',[])+r.get('missing',[])))
    d.setdefault('stale',[])
    d.setdefault('date','unknown')
    return d

def prepare(items,gaps,details,old=None,full=False):
    rows,receipts=assess.load(sys.modules[__name__])
    rulings=assess.tags(sys.modules[__name__],rows,receipts)
    refs=set(source_set(items))|assess.refs(rows)
    refs.update([s.split('#')[0] for s in list(refs)])
    hashes,meta=fingerprint(sorted(refs),None if full else old)
    for ref in hashes:
        if hashes[ref]=='missing':gaps.append('missing:'+ref)
    evidence={}
    drift=set()
    for ref in sorted(refs):
        path=ref.split('#')[0]
        if ref in details and details[ref]['mode']!='stable':drift.add(ref)
        evidence[ref]=dict(path=path,fragment=hashes[ref],file=hashes[path],**details.get(ref,{}))
    for x in items:
        for c in x['claims']:
            c['id']=x['id']+'/'+c['key']
            c['input']=digest([x['id'],{k:v for k,v in c.items() if k!='input'},
                               [evidence[s] for s in c['sources']],x['relations'],x['scope']])
    warnings=sorted({i['id'] for i in items if any(r in drift or hashes[r]=='missing' for r in i['sources'])})
    return dict(schema=2,scope='WORK',date=now(),volumes=VOLS,
                inputs=digest([hashes,rulings]) if rulings else digest(hashes),rulings=rulings,
                proofs=assess.proofs(sys.modules[__name__],rows,hashes),
                hashes=hashes,meta=meta,evidence=evidence,items=items,
                missing=sorted(set(gaps)),stale=warnings,generator=generator())

def generator():
    return {f.name:sha(f.read_bytes()) for f in sorted([*CODE.glob('*.py'), CODE/'reader.html'])
            if f.stem in (*PROVIDERS,'chronicle','contract','kb','reader','maintenance','lifecycle','sitegen','assess','followup')}

def trial(providers,old=None,full=False):
    items,gaps,details=gather(providers)
    return prepare(items,gaps,details,old,full)

def read(where):
    if where.startswith('edition/'):return load_edition(where.split('/',1)[1])
    if where!='WORK':return history(where)
    try:d=current()
    except (ValueError,OSError,TypeError,KeyError):d=None
    if not d:
        d=trial(SELECTED)
        d['stale']=sorted(table(d['items']))
        d['missing'].append('index.unavailable')
        d['generation']='unverified'
    return d

def live(data):
    if data['scope']!='WORK':return set()
    h,_=fingerprint(data['hashes'],data)
    changes=source_diff(data['hashes'],h)
    direct,linked=touched(data['items'],changes)
    try:
        k=sys.modules[__name__]
        dirty=source_diff(data.get('rulings',{}),assess.tags(k,*assess.load(k)))
    except (OSError,ValueError,TypeError,KeyError):
        dirty=set(data.get('rulings',{}))
    return set(direct+linked)|set(closure(data['items'],dirty))
def closure(items,names):
    starts=roots(items,names)
    rev=reverse(items)
    paths={x:[x] for x in starts}
    queue=sorted(starts)
    for x in queue:
        for dep in sorted(rev[x]):
            if dep not in paths:
                paths[dep]=paths[x]+[dep];queue.append(dep)
    return paths
def health(data,historic=False):
    byid=table(data['items'])
    pending=set(data['stale'])
    missing=list(data['missing'])
    if not historic:
        pending.update(live(data))
        if data.get('audit'):
            import maintenance
            try:maintenance.ledger(sys.modules[__name__],data)
            except (ValueError,OSError,KeyError):
                pending.update(byid);missing.append('audit.unavailable')
        freshness=data.get('freshness',{})
        if freshness.get('search')!=freshness.get('page'):
            pending.update(byid);missing.append('mixed.generations')
        if data['generator']!=generator():
            missing.append('generator.changed')
            pending.update(byid)
        if 'index.unavailable' in missing or 'current.unavailable' in missing:
            pending.update(byid)
    return pending,sorted(set(missing))

def seek(data,args):
    items=data['items'];byid=table(items);key=' '.join(args.args)
    pending,missing=health(data,args.at!='WORK')
    result=dict(scope=args.at,generation=data['generation'],date=data['date'],
                released=data.get('released',False),fixture=data.get('fixture',False),
                missing=sorted(set(missing)),freshness=data.get('freshness',{}))
    if args.cursor:
        require(args.cursor.split(':')[0]==data['generation'],'generation changed')
        offset=int(args.cursor.split(':')[1])
        require(offset>=0,'bad cursor')
    else:offset=0
    stages=followup.current(data,pending)
    if args.command=='todo':
        import lifecycle
        result.update(followup.summary(data,pending))
        selected=getattr(args,'stage',None)
        if key in data.get('followup',{}).get('labels',[]) and not selected:
            selected,key=key,''
        todo=[]
        for x in items:
            row=lifecycle.outstanding(x,pending)
            if not row:continue
            state,owner,gap=row
            entry=dict(id=x['id'],volume=x['volume'],title=x['title'],state=state,owner=owner,gap=gap)
            if x['id'] in stages:entry['stage']=stages[x['id']]
            if selected and entry.get('stage')!=selected:continue
            if not key or norm(key) in norm(' '.join(entry.values())):todo.append(entry)
        return dict(result,total=len(todo),queue=todo[offset:offset+args.limit],
                    next_cursor=(data['generation']+':'+str(offset+args.limit)) if len(todo)>offset+args.limit else None)
    if args.command=='changes':
        import maintenance
        audit=maintenance.ledger(sys.modules[__name__],data)
        history=[r for r in reversed(audit['history']) if not key or key in r['objects'] or
                 key in (r['task'],r.get('id')) or key in r['change']['sources'] or key in r['change']['files']]
        return dict(result,total=len(history),history=history[offset:offset+args.limit],
                    next_cursor=(data['generation']+':'+str(offset+args.limit)) if len(history)>offset+args.limit else None)
    if args.command=='impact':
        paths=closure(items,args.args)
        starts=roots(items,args.args)
        unbound=[s for s in args.args if not roots(items,[s])]
        return dict(result,direct=sorted(starts),indirect=sorted(set(paths)-starts),paths=paths,
                    stale=sorted(set(paths)&pending),unmatched=unbound,complete=not (unbound or missing or set(paths)&pending))
    if args.command=='diff':
        other=read(key)
        return dict(result,**diff(other,data),sources_changed=sorted(source_diff(other['hashes'],data['hashes'])),
                    stale_before=other['stale'],stale_after=sorted(pending))
    if args.command=='show':hits=[byid[key]] if key in byid else []
    elif args.command=='list':hits=[i for i in items if not key or i['volume']==key]
    else:
        hits=followup.select(data,pending,key)
        if hits is None:hits=rank(items,key)
    result.update(total=len(hits),matches=[],conflicts=[i['id'] for i in hits if i['state']=='冲突'],
                  pending=[i['id'] for i in hits if i['id'] in pending],
                  next_cursor=(data['generation']+':'+str(offset+args.limit)) if len(hits)>offset+args.limit else None)
    rev=reverse(items)
    for x in hits[offset:offset+args.limit]:
        i=dict(x,used_by=sorted(rev[x['id']]))
        if x['id'] in stages:i['stage']=stages[x['id']]
        if i['id'] in pending:
            if i.pop('assessment',None):i['assessment_status']='待重新复核'
            i.update(state='过期',status_note='来源或依赖已变化，需回查原件')
            if i['id'] not in data['stale'] or missing:
                for c in i.get('claims',[]):c['review_state']='待核'
        i['matched_by']=('id' if key==i['id'] else 'alias' if norm(key) in map(norm,i['aliases']) else 'path' if any(key and key in s for s in i['sources']) else 'text')
        if args.command!='show':
            i.pop('body');i.pop('relations',None)
        else:i['evidence']={s:data.get('evidence',{}).get(s) for s in x['sources']+i.get('assessment',{}).get('evidence',[])}
        result['matches'].append(i)
    return result
def output(result,plain):
    if plain and 'matches' in result:
        print(result['scope'],result['date'],result['generation'])
        if result['missing']:print('覆盖缺口',*result['missing'][:6])
        for i in result['matches']:
            print(i['id'],i['title'],i['state'],i.get('stage',''),'\n',i['summary'])
            if 'assessment' in i:
                a=i['assessment']
                print(a['scope'],'·',a['finding'])
                if a['gap']:print('待办',a['owner'],a['gap'])
                if 'body' in i:print('补充查证','\n'.join(a['evidence']))
            if 'body' in i:print(i['body'].removeprefix(i['summary']).strip(),'\n引用',*i['related'],'\n使用者',*i['used_by'],'\n依据','\n'.join(i['sources']))
        if not result['matches']:print('没有匹配项。请核查原件与未登记范围。')
        if result['next_cursor']:print('下一页 --cursor',result['next_cursor'])
        if result['conflicts']:print('冲突',*result['conflicts'])
    else:print(json.dumps(result,ensure_ascii=False,indent=2))

def main():
    global SELECTED
    ap=argparse.ArgumentParser(description='CuePhys 产品全书 · 本机离线查证')
    ap.add_argument('command',choices='find show impact diff list changes todo inspect check verify sync build reconcile review'.split())
    ap.add_argument('args',nargs='*')
    ap.add_argument('--root',type=Path,default=ROOT)
    ap.add_argument('--at',default='WORK')
    ap.add_argument('--json',action='store_true')
    ap.add_argument('--cursor')
    ap.add_argument('--stage',choices=tuple(followup.GROUPS),help='只筛选 todo 的主因')
    ap.add_argument('--limit',type=int,default=3)
    ap.add_argument('--providers',default=','.join(PROVIDERS))
    ap.add_argument('--full',action='store_true')
    ap.add_argument('--event',type=Path)
    ap.add_argument('--preview',action='store_true')
    ap.add_argument('--site',action='store_true')
    args=ap.parse_args()
    if args.stage and args.command!='todo':ap.error('--stage requires todo')
    setup(args.root)
    SELECTED=list(filter(None,args.providers.split(',')))
    require(args.limit>0,'positive limit')
    if args.command in ('show','impact','diff','find','list','changes','todo'):
        require(args.command in ('list','changes','todo') or args.args,'query required')
        require(not SENSITIVE.search(' '.join(args.args)),'sensitive input')
        output(seek(read(args.at),args),not args.json)
    else:
        require(args.at=='WORK','archived scope is read only')
        import lifecycle
        report=lifecycle.process(sys.modules[__name__],args)
        output(report,False)
        if report.get('error'):raise SystemExit(2)
if __name__=='__main__':
    try:main()
    except (ValueError,KeyError,OSError,TypeError,ImportError,IndexError) as e:
        print('无法核实，请检查原件、输入和版本。',type(e).__name__,file=sys.stderr)
        sys.exit(2)
