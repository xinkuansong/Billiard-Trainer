"""W71 raw app-receipt matching and solve ledger. Preserve all 79 rows. No synthetic zero replacement."""
import sys,hashlib,json,math,itertools,statistics as st,collections,struct
from pathlib import Path
import numpy as np
from PIL import Image
h=Path(__file__).resolve().parent
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def ms(x):return round(1000*x,6)
def stats(vals):
    v=sorted(vals)
    if not v:return dict(n=0)
    return dict(n=len(v),mean=st.mean(v),p50=st.median(v),p95=v[math.ceil(len(v)*.95)-1],max=v[-1],min=v[0])
def gaps(seq):
    a=[ms(y-x) for x,y in zip(seq,seq[1:])]
    return dict(**stats(a),over20=sum(z>20 for z in a),within20=100*sum(z<=20 for z in a)/len(a) if a else None)
def diff(a,b):return sorted(k for k in a.keys()|b.keys()if a.get(k)!=b.get(k))
def vec(x):return [struct.unpack('>f',struct.pack('>I',v))[0]for v in x]
def match(w,d,steps):
    stable=w['p']==d['p'] and w['m']==d['m'] and w['p'][12:15]==w['m'][12:15]
    ids=[u['index']for u in steps if u['end']<=w['start'] and u['pose']==w['m']]
    return stable,ids[0] if stable and len(ids)==1 else None
def reduce(p,f):
    s=read(p/'state.json')
    b=read(p/'block.json')
    assert s['status']=='done' and s['pid']==read(p/'launch.json')['result']['process']['processIdentifier']
    tag=p.name
    assert s['ready69']['shas']==s['final69']['shas']==[f['N'if tag[0]=='A'else 'B']]
    z=s['steps'];ev=b['events']
    assert [u['index']for u in z]==list(range(1,80))and [u['delta']for u in z]==f['inputBits']
    assert all(u['sent']<=u['arrival']<=u['begin']<=u['end']for u in z)
    a,up=z[0]['arrival'],s['lift']
    cut=a+.300
    def pick(k):return sorted([u for u in ev if u['event']==k],key=lambda u:u.get('start',0))
    w,d,g,r=map(pick,['will','did','get','shown'])
    byid={u['id']:u['time'] for u in r}
    assert len(byid)==len(r) and len(set(x['id'] for x in g))==len(g)
    counts=collections.Counter(u['time'] for u in r if u['time']>0)
    pos=sorted(counts)
    records=[];hits={};bad=[]
    for i,v in enumerate(w):
        l=v['start'];e=w[i+1]['start']if i+1<len(w)else s['tick']
        ds=[x for x in d if l<=x['start']<e];gs=[x for x in g if l<=x['start']<=x['time']<e]
        if len(ds)!=1 or len(gs)!=1:
            bad.append([i,'association',len(ds),len(gs)]);continue
        x,y=ds[0],gs[0];t=byid.get(y['id'])
        steady,j=match(v,x,z)
        thread=v['thread']==x['thread']==y['thread']
        ok=bool(t and t>=max(y['time'],x['start']) and counts[t]==1 and thread)
        entry=dict(i=i,will=ms(l-a),ready=ms(y['time']-a),display=ms(t-a) if t else t,stable=steady,sameThread=thread,unique=ok,match=j if ok else None)
        records.append(entry)
        if ok and j and j not in hits:
            u=z[j-1]
            hits[j]=dict(i=i,t=t,at=ms(t-a),lag=ms(t-u['begin']),arrivalLag=ms(t-u['arrival']),
                         fromPlan=ms(t-u['planned']),during=t<=up)
    def window(l,e):
        stamps=[x for x in pos if l<=x<e]
        q=[k for k,v in hits.items()if l<=v['t']<e]
        return dict(seconds=e-l,shown=len(stamps),fps=len(stamps)/(e-l),gaps=gaps(stamps),directions=q,count=len(q),
                    distinctHz=len(q)/(e-l),lag=stats(hits[k]['lag']for k in q),fromPlan=stats(hits[k]['fromPlan']for k in q))
    solves=s['events71']
    bygen=collections.defaultdict(list)
    for e in solves:bygen[e['g']].append(e)
    rows=[]
    for u in z:
        idx=u['index']
        req=[x for x in solves if x['stage']=='request' and x['n']==idx]
        groups=[]
        for x in req:
            chain=bygen[x['g']]
            stages=[v['stage']for v in chain]
            groups.append(dict(g=x['g'],up=x['up'],stages=stages,
              queueAimSame=all(v['aim']==u['aim']for v in chain if v['stage']=='queue'),
              pending=x['scheduled'],inFlight=x['flight']))
        rows.append(dict(n=idx,planned=ms(u['planned']-a),sent=ms(u['sent']-a),arrival=ms(u['arrival']-a),
                         begin=ms(u['begin']-a),end=ms(u['end']-a),requests=groups,receipt=hits.get(idx)))
    q=[e for e in solves if e['stage']=='return']
    summaries=collections.Counter(v['stage'] for v in solves)
    total=len(z)
    indices=lambda key:[v['n']for v in rows if any(key in w['stages'] and not w['up'] for w in v['requests'])]
    last=rows[-1]
    source={k:sha(p/k)for k in ['state.json','block.json','launch.json','args.json','start.png','end.png']}
    (p/'ledger71.json').write_text(json.dumps(dict(rows=rows,frames=records),indent=1)+'\n')
    return dict(pid=s['pid'],sources=source,ledger=sha(p/'ledger71.json'),arm=s['ready69']['arm'],
       camera=dict(eye=vec(s['eye']),cue=vec(s['cue']),forward=vec(s['forward']),surface=s['surfY'],fov=s['cameraFOV']),
       conditions={k:sorted(set(v[k]for v in s['samples']))for k in ('thermal','lowPower','charging','level','brightness','attached','active')},
       timing={k:gaps([v[k]for v in z]) for k in ('planned','sent','arrival','begin','end')},
       queue=stats(ms(v['arrival']-v['sent'])for v in z),main=stats(ms(v['end']-v['arrival'])for v in z),
       gesture=window(a,up),steady=window(cut,up),onset=window(a,a+.09),after=window(up,up+.28),
       firstWill=ms(w[0]['start']-a)if w else None,firstPositive=next((ms(t-a)for t in pos if t>=a),None),
       firstTwo=rows[:2],firstMatch=next(iter(hits),None),last=last,lastAim=z[-1]['aim'],
       raw=dict(will=len(w),did=len(d),get=len(g),positive=len(pos),zero=sum(t==0 for t in byid.values()),missing=len(g)-len(byid),
           duplicate=sum(counts.values())-len(pos),sizes=sorted(set((u['width'],u['height'])for u in g)),bad=bad,
           unstable=sum(not r['stable']for r in records),wrongThread=sum(not r['sameThread']for r in records)),
       solve=dict(stages=summaries,requests=indices('request'),queued=indices('queue'),returned=indices('return'),
          previewed=indices('preview'),applied=indices('apply'),released=[x for x in solves if x['stage']=='request' and x['up']],
          cancelled=sum(x['cancel']for x in q),stale=sum(x['g']!=x['currentGeneration']for x in q),
          solveMs=stats(ms(x['end']-x['start'])for x in q),physicalResults=len(s['results71'])),
       final=dict(rest=s['rest'],buttons=[s.get('buttonStart'),s.get('buttonEnd')],complete=s['next'].get('complete'),
          current=s['next'].get('current'),matches=s['next']['direction']==z[-1]['aim'],table=s['next']['table'],
          boardSame=all(x['board']==s['samples'][0]['board']for x in s['samples']),
          releaseAfterLast=ms(up-z[-1]['end']),lastAfterUp=ms(hits[total]['t']-up) if total in hits else None,
          lastCameraStill=s['lastPose']==s['samples'][-1]['pose']))
def pixels(a,b):
    with Image.open(a)as left, Image.open(b)as right:
        assert left.size==right.size
        x=np.asarray(left.convert('RGBA'),dtype=np.int16); y=np.asarray(right.convert('RGBA'),dtype=np.int16)
        delta=np.abs(x-y)
        return dict(size=left.size,changed=int(np.any(delta,axis=2).sum()),peak=int(delta.max()),alpha=int(np.count_nonzero(delta[:,:,3])))
def pair(a,b,root,runs):
    x,y=[read(root/k/'state.json')for k in [a,b]]
    ra,rb=[runs[k]for k in [a,b]]
    mask=sorted(set(ra['steady']['directions']) & set(rb['steady']['directions']))
    j1,j2=[[None]+read(root/k/'ledger71.json')['rows']for k in [a,b]]
    def same(key):return stats(j2[i]['receipt'][key]-j1[i]['receipt'][key]for i in mask)
    def solved(s):
        gens={v['g']:(v['n'],v['up'])for v in s['events71']if v['stage']=='request'}
        return {gens[v['g']]:{k:w for k,w in v.items() if k!='g'}for v in s['results71'] if v['g']in gens}
    q1,q2=map(solved,[x,y])
    show=lambda z:[list(k)for k in sorted(z)]
    cmp={str(k):diff(q1[k],q2[k])for k in sorted(q1.keys()&q2.keys())}
    return dict(ids=[a,b],intersection=mask,lagDelta=same('lag'),planDelta=same('fromPlan'),
        directionMismatch=[v['index']for v,w in zip(x['steps'],y['steps'])if v['aim']!=w['aim']],
        poseMismatch=[v['index']for v,w in zip(x['steps'],y['steps'])if v['pose']!=w['pose']],
        start=diff(x['solved'],y['solved']),finish=diff(x['next'],y['next']),samples=[diff(v,w) for v,w in zip(x['samples'],y['samples'])],
        physicalCommon=cmp,onlyLeft=show(q1.keys()-q2.keys()),onlyRight=show(q2.keys()-q1.keys()),
        pixels={k:pixels(root/a/(k+'.png'),root/b/(k+'.png'))for k in ['start','end']})
if __name__=='__main__':
    if sys.argv[1]=='--checks':
        v=[0]*16;f=dict(m=v,p=v,start=2);t=[dict(index=1,end=1,pose=v)]
        assert match(f,f,t)==(True,1)
        assert match(f,f,t*2)==(True,None)
        assert match(f,dict(m=v,p=v[:-1]+[1]),t)==(False,None)
        assert match(f,f,[dict(index=1,end=3,pose=v)])==(True,None)
        assert gaps([1,1.016,1.05])['over20']==1
        print('association checks passed')
        sys.exit()
    root=Path(sys.argv[1])/'device'
    f=read(h/'frozen.json')
    runs={};pairs={}
    for k in f['order']:
        p=root/k
        if not (p/'state.json').exists()or read(p/'state.json')['status']!='done':break
        runs[k]=reduce(p,f)
        print(k,runs[k]['gesture']['fps'],runs[k]['steady']['count'],runs[k]['solve']['stages'],runs[k]['final'])
    for a,b in [('A1','B1'),('A2','B2'),('A1','A2'),('B1','B2')]:
        if b in runs and a in runs:pairs[a+b]=pair(a,b,root,runs)
    (h/'result.json').write_text(json.dumps(dict(runs=runs,pairs=pairs),indent=1,allow_nan=False)+'\n')
