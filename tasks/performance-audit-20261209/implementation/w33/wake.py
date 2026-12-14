"""Read W32 SCNView events or the isolated W33 wake-up comparison, offline."""
from pathlib import Path
import sys,json,math,statistics as st
from collections import Counter,defaultdict

def read(p):return json.loads(p.read_bytes())
def stats(values):
    x=sorted(values)
    assert all(math.isfinite(z) for z in x)
    if not x:return dict(n=0)
    return dict(n=len(x),mean=round(st.mean(x),5),p50=round(st.median(x),5),
                p95=round(x[math.ceil(len(x)*.95)-1],5),max=round(x[-1],5),
                over5=sum(z>5 for z in x),over25=sum(z>25 for z in x))
def times(rows,a='t',b='end'):
    return [(r[b]-r[a])*1000 for r in rows]
def run(root,prior):
    data=read(root/'motion.json')
    info=read(root/'done.json')
    assert info['status']=='complete'
    events=data['events']
    native='wake' in data['inputs'][0]
    inputs=data['inputs']
    driven=any(r['k']=='tick' for r in events)
    assert [i['i'] for i in inputs]==list(range(72,216) if driven else range(288))
    assert all(r['enabled'] for r in inputs)
    ref=read(prior/'motion.json')['inputs'][:72] if native else inputs[:72]
    q=defaultdict(list);m=defaultdict(list)
    for x in data['groups']:q[x['i']].append(x)
    for x in data['marks']:m[x['i']].append(x)
    def select(k):
        return sorted([r for r in events if r['k']==k and not r.get('custom',False)],key=lambda r:r['t'])
    g=select('get');ons=select('on')
    on={e['j']:e['t'] for e in ons}
    assert len(on)==len(ons) and len(g)==len(set(r['j'] for r in g))
    for i,r in enumerate(g):
        r['ms']=1000*(r['end']-r['t'])
        r['present']=on.get(r['j'],0)
        r['pending']=sum(z['end']<=r['t']<z['present'] for z in g[:i])
        r['after']=sum(z['end']<=r['end']<z['present'] for z in g[:i])
        r['returnToNext']=1000*(g[i+1]['t']-r['end']) if i+1<len(g) else None
    def overlap(l,h):
        return 1000*sum(max(0,min(h,e['end'])-max(l,e['t'])) for e in g)
    out=dict(pid=info['pid'],nativeWake=native,observed=len(g),
             missingAll=sum(x['j'] not in on for x in g),zeroAll=sum(r['t']==0 for r in ons),
             concurrentGet=sum(b['t']<a['end'] for a,b in zip(g,g[1:])))
    assert not out['concurrentGet']
    for n in ([1,2] if driven else ([0,1,2,3] if native else [0,3])):
        block=[x for x in inputs if x['i']//72==n];start=block[0].get('wake',block[0]['start']);end=block[-1]['end']
        def window(rows):return [e for e in rows if start<=e['t']<=end]
        acq=window(g);screen=window(ons);will=window(select('will'))
        pre=[e for e in g if start-.45<=e['t']<start]
        flags=[r for r in events if r['k'] in ('before','after') and r['n']==n]
        switch=[r for r in events if r['k']=='switch' and r['n']==n]
        trace=[]
        for r in block:
            i=r['i'];l=r['start'];h=r['end']
            assert len(q[i])==len(m[i])==1
            query=q[i][0];commit=m[i][0]
            assert l<=query['begin']<=query['end']<=commit['commit']<=commit['done']<=h
            wc=(commit['done']-commit['commit'])*1000-commit['cpu']
            wq=query['ms']-query['cpu']
            trace.append(dict(i=i,q=wq,c=wc,wait=wq+wc,total=(h-l)*1000,full=(h-r.get('wake',l))*1000,
                 wake=(r.get('woke',l)-r.get('wake',l))*1000,
                 overlap=overlap(query['begin'],query['end'])+overlap(commit['commit'],commit['done'])))
        displayed=[r['present'] for r in acq if r['present']>0]
        def metrics(rows):
            return dict(pending=Counter(e['pending'] for e in rows),post=Counter(e['after'] for e in rows),
                        get=stats(e['ms'] for e in rows),toPresent=stats((e['present']-e['t'])*1e3 for e in rows if e['present']>0),
                        returnToNext=stats(e['returnToNext'] for e in rows if e['returnToNext'] is not None))
        group=dict(span=round((end-start)*1000,3),pre450=metrics(pre),active=metrics(acq),
                   levels={str(p):stats(e['ms'] for e in acq if e['pending']==p) for p in set(x['pending'] for x in acq)},
                   calls={k:stats(r[k] for r in trace) for k in ['q','c','wait','total','full','wake','overlap']},
                   longWithGet=sum(r['wait']>5 and r['overlap']>0 for r in trace),
                   longOver5Overlap=sum(r['wait']>5 and r['overlap']>5 for r in trace),
                   poses=sum(a['pose']==b['pose'] for a,b in zip(ref,block)),aims=sum(a['aim']==b['aim'] for a,b in zip(ref,block)),
                   deltas=sum(a['delta']==b['delta'] for a,b in zip(ref,block)),
                   states=[{k:v for k,v in x.items() if k!='pose'} for x in flags],switch=switch,
                   fps=Counter(x.get('fps','unknown') for x in block),playing=sum(x.get('playing',False) for x in block),
                   gets=len(acq),will=len(will),visible=len(screen),invalid=len(acq)-len(displayed),
                   disorder=sum(b<=a for a,b in zip(displayed,displayed[1:])),
                   interval=stats((b['t']-a['t'])*1000 for a,b in zip(screen,screen[1:])),
                   timing=[dict(j=e['j'],t=round((e['t']-start)*1000,4),ms=round(e['ms'],4),prior=e['pending'],
                        screen=round((e['present']-start)*1000,4) if e['present']>0 else None) for e in acq])
        out[['A1','B1','B2','A2'][n]]=group
    return out
if __name__=='__main__':
    print(json.dumps(run(Path(sys.argv[1]),Path(sys.argv[2]) if len(sys.argv)>2 else None),indent=2))
