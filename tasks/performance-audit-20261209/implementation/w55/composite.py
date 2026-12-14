"""W55 offline attribution. Keep W54's raw receipts, root commands and system association."""
from pathlib import Path
import sys,json,statistics as st,hashlib,collections
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'w52'))
from trace52 import group,xml,val,fmt,sha,read
baseline=read(here.parent/'w54/result.json')
def merge(pairs):
    result=[]
    for a,b in sorted(pairs):
        if b<=a: continue
        if result and result[-1][1]>=a:result[-1][1]=max(result[-1][1],b)
        else:result.append([a,b])
    return result
def total(x):return round(sum(b-a for a,b in merge(x))/1e6,5)
def overlap(x,y):return total((max(a,c),min(b,d))for a,b in x for c,d in y)
def run(kind,d):
    ref=baseline[kind]
    for name in ('pipeline.json','deadlines.json','direct.json'):
        assert sha(d/name)==ref['hashes'][name],name
    p=read(d/'pipeline.json');deadline=read(d/'deadlines.json')
    diag={r['idx']:r for r in deadline['rows']}
    origin=p['origin']
    def raw(name):
        path=d/(name+'.xml')
        assert sha(path)==p['xml']['gesture/'+path.name]
        return list(xml(path))
    gpu=group(raw('metal-gpu-intervals'),'cmdbuffer-id')
    def span(z):
        t=val(z,'start')
        return t,t+val(z,'duration')
    def fragments(ids):return [span(z)for i in ids for z in gpu[i]if fmt(z,'channel-name')=='Fragment']
    samples=[]
    for r,n in zip(p['rows'],p['rows'][1:]):
        i=r['k']
        if i!=2 and i not in diag:continue
        assert n['k']==i+1 and n['candidates']==r['candidates']==1
        if i!=2:
            match=diag[i]
            assert r['appMatch'] and r['table']==match['table'] and match['cmds']==r['commands']
        tx=fragments(r['commands']); nxt=fragments([n['table']])
        assert len(tx)==r['passes']
        cost=total(tx);both=overlap(tx,nxt)
        t=min(span(z)[0]for c in r['commands']for z in gpu[c])
        first=(t-origin)/1e6
        ahead=lambda z:round(r['targetRefresh']-z,4)
        planned=i>2 and diag[i]['target']>0
        # The system target and the first refresh after the previous exchange need not coincide.
        samples.append(dict(kind=kind,k=i,passes=len(tx),cost=cost,both=both,full=both==cost,firstAhead=ahead(first),
          queueAhead=ahead(r['queued']),work=round(r['compComplete']-first,4),margin=ahead(r['compComplete']),
          nextAfterStart=round((min(nxt)[0]-t)/1e6,4),tableAhead=ahead(r['end']),
          targetDeferred=planned,miss=r['miss'],long=(i in ref['long'])if i>2 else None))
    assert sum(x['long']or 0 for x in samples)==len(ref['long'])
    return samples
data=sum((run(k,Path(sys.argv[1])/k/'gesture')for k in ('stills','feedback','core')),[])
def summary(rows):
    return dict(n=len(rows),full=sum(r['full']for r in rows),miss=sum(r['miss']>0 for r in rows),long=sum(r['long']or 0 for r in rows),
        **{k:round(st.median(r[k]for r in rows),4)for k in ('firstAhead','queueAhead','cost','both','work','margin')})if rows else {}
heavy=[r for r in data if r['passes']==35]
same=[r for r in heavy if r['k']>2 and not r['targetDeferred']]
sets={'second':[r for r in data if r['k']==2],'light':[r for r in data if r['passes']==3 and not r['targetDeferred']],
      'onTime':[r for r in same if not r['miss']],'late':[r for r in same if r['miss']],
      'fullOnTime':[r for r in same if r['full'] and not r['miss']],'fullLate':[r for r in same if r['full'] and r['miss']],
      'deferred':[r for r in heavy if r['targetDeferred']]}
stats={k:summary(s)for k,s in sets.items()}
for k,s in stats.items():print(k,s)
for r in heavy:print(r['kind'],r['k'],*[r[k]for k in ('cost','full','firstAhead','queueAhead','margin','targetDeferred','miss')])
(here/'composite.json').write_text(json.dumps(dict(stats=stats,rows=data),indent=1)+'\n')
