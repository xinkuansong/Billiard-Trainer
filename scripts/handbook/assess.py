"""Explicit scope decisions. The normal publisher can consume receipts, never grant them."""
import argparse, json, sys
from pathlib import Path

SCOPES = {'历史定位','登记事实','产品决定','静态实现','实测记录','综合说明'}
FIELDS = {'scope','result','finding','gap','owner','evidence'}

def unique(pairs):
    if len(dict(pairs))!=len(pairs):
        raise ValueError('duplicate assessment')
    return dict(pairs)

def load(k):
    folder=k.DOC/'assessments'
    k.require(folder.resolve()==folder,'unsafe reviews')
    rows={}
    for f in sorted(folder.glob('*.json')):
        parts=json.loads(k.read_bytes(f),object_pairs_hook=unique)
        for name,a in parts.items():
            k.require(k.contract.ID.fullmatch(name) and name not in rows,'duplicate assessment '+name)
            k.require(set(a)==FIELDS and a['scope'] in SCOPES and a['result'] in ('pending','checked')
                and all(isinstance(a[n],str) for n in FIELDS-{'evidence'}) and a['finding'].strip()
                and isinstance(a['evidence'],list) and a['evidence']
                and not k.SENSITIVE.search(json.dumps(a,ensure_ascii=False)),'invalid assessment '+name)
            for n in ['owner','gap']:
                k.require(bool(a[n].strip())==(a['result']=='pending'),'missing or contradictory gap '+name)
            for s in a['evidence']:
                k.require(k.locate(s)[1]>0,'line citation required '+name)
            rows[name]=a
    p=k.TASK/'assessment-receipts.json'
    receipts=json.loads(k.read_bytes(p),object_pairs_hook=unique) if p.exists() else {}
    return rows,receipts

def tags(k,rows,receipts):
    return {name:k.digest([rows.get(name),receipts.get(name)]) for name in rows.keys()|receipts.keys()}

def refs(rows):
    return {s for a in rows.values() for s in a['evidence']}

def proofs(k,rows,h):
    return {name:k.digest([a,[[s,h[s],h[s.split('#')[0]]] for s in a['evidence']]])
            for name,a in rows.items()}

def original(x):
    x=dict(x)
    if 'assessment' in x:
        x.pop('assessment')
        x['state']='待核'
    return x

def signature(k,x,a,h):
    fields=original(x)
    fields['claims']=[{n:v for n,v in c.items() if n!='review_state'} for c in x['claims']]
    proof=[[s,h[s],h[s.split('#')[0]]] for s in a['evidence']]
    return k.digest([fields,a,proof])

def eligible(x,a,h):
    return (original(x)['state']=='待核' and
        all(c.get('review_state')=='已复核' and
            (a['result']=='pending' or c['kind'] not in ('冲突','待核')) for c in x['claims']) and
        all(h.get(s,'missing')!='missing' for s in a['evidence']))

def project(k,d):
    rows,receipts=load(k)
    k.require(d.get('rulings',{})==tags(k,rows,receipts),'assessment drift')
    stale=set(d['stale'])
    invalid=set()
    for x in d['items']:
        name=x['id']
        if name not in rows and name not in receipts:continue
        a=rows.get(name)
        r=receipts.get(name,{})
        if (not a or not r.get('reviewer') or not r.get('base') or name in stale or
            not eligible(x,a,d['hashes']) or r.get('digest')!=signature(k,x,a,d['hashes'])):
            invalid.add(name)
            continue
        x['assessment']=a
        if a['result']=='checked':x['state']='已核'
    d['stale']=sorted(stale|set(k.closure(d['items'],invalid)))
    for x in d['items']:
        if x['id'] in d['stale'] and x.pop('assessment',None):x['state']='待核'

def seal(k,base,reviewer,selected):
    """Separate, explicit review step after inspecting the originals. No implicit bulk renewal."""
    import lifecycle, maintenance
    with lifecycle.writer(k):
        d=k.current()
        k.require(d and d['generation']==base and not d['missing'],'review needs current base')
        k.require(k.contract.ID.fullmatch(reviewer) and not k.SENSITIVE.search(reviewer),'bad reviewer')
        rows,receipts=load(k)
        by=k.table(d['items'])
        names=set(selected)
        k.require(names and names<=rows.keys() and names<=by.keys(),'unknown target')
        k.require(tags(k,rows,receipts)==d['rulings'] and k.generator()==d['generator'],'sync changes before review')
        h,_=k.fingerprint(d['hashes'])
        k.require(h==d['hashes'] and proofs(k,rows,h)==d['proofs'],'evidence changed since review base')
        audit=maintenance.ledger(k,d)
        for name in sorted(names):
            x,a=by[name],rows[name]
            k.require(eligible(x,a,h) and all(k.contract.approved(c,audit['reviews'].get(c['id'],{}))
                for c in x['claims']),'review primary sources first '+name)
            receipts[name]=dict(base=base,reviewer=reviewer,digest=signature(k,x,a,h))
        k.atomic(k.TASK/'assessment-receipts.json',json.dumps(receipts,sort_keys=True,indent=2)+'\n')
        print(len(names),'scoped findings accepted')

if __name__=='__main__':
    sys.path.insert(0,str(Path(__file__).resolve().parent))
    import kb
    p=argparse.ArgumentParser(description='Record an independent evidence check for named handbook items')
    p.add_argument('--root',type=Path,default=kb.ROOT)
    p.add_argument('--base',required=True)
    p.add_argument('--reviewer',required=True)
    p.add_argument('ids',nargs='+')
    args=p.parse_args()
    kb.setup(args.root)
    seal(kb,args.base,args.reviewer,args.ids)
