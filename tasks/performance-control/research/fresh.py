"""Time integral of issued versus displayed intent. No interpolation or FPS proxy."""
from aim import read,report,box,digest
from pathlib import Path
import math,struct,json,sys
if not __debug__:raise RuntimeError("assertions required")
def gap(a,b):
    x,z=a;u,v=b
    return math.degrees(math.atan2(abs(u*z-x*v),x*u+z*v))
assert [gap((1,0),v)for v in [(1,0),(-1,0),(1,-1),(1,1),(0,-1)]]==[0,180,45,45,90]
def f(u):return struct.unpack('<f',struct.pack('<I',u))[0]
def analyze(p):
    if p.name in {'B1','B2'}:
        for name,h in report[p.name]['sources'].items():assert digest(p/name)==h
    s=read(p/'state.json')
    z=s['steps'];t0=z[0]['sent'];a,b=t0+.3,t0+1.25
    assert z[-1]['sent']>=b and s['lift']>=b and len(z)==79
    base=read(box/'B1'/'state.json')['steps']
    assert [v['aim']for v in z]==[v['aim']for v in base]
    direction={e['index']:(f(e['aim'][0]),f(e['aim'][2]))for e in z}
    assert all(e['aim'][1]==0 and abs(gap(direction[j],direction[j+1])-abs(f(z[j]['delta'])))<1e-5 for j,e in enumerate(z[1:],1))
    mapping={tuple(e['pose'][12:15]):e['index']for e in z}
    assert len(mapping)==79
    events=read(p/'block.json')['events']
    def stream(k):return sorted([e for e in events if e['event']==k],key=lambda x:x['start'])
    stamps={e['id']:e['time']for e in events if e['event']=='shown'}
    shown=[];poses={}
    gs,ws,ds=map(stream,('get','will','did'))
    assert len(ws)==len(gs)==len(ds)==len(stamps)
    for g,w,d in zip(gs,ws,ds):
        t=stamps[g['id']]
        if not (t0<=t<=b):continue
        assert t>=max(g['time'],d['start']) and w['p']==d['p']
        i=mapping[tuple(w['p'][12:15])]
        assert z[i-1]['arrival']<=t and poses.setdefault(i,w['p'])==w['p']
        shown.append((t,i))
    assert shown[0][0]<=a and all(t<u and i<=j for (t,i),(u,j) in zip(shown,shown[1:]))
    assert len({tuple(m[8:11])for m in poses.values()})==len(poses)
    def summarize(field):
        issued=[(e[field],e['index'])for e in z]
        assert issued==sorted(issued)
        times=sorted({a,b}|{t for t,i in shown+issued if a<t<b})
        pieces=[]
        for t,end in zip(times,times[1:]):
            u,i=max(v for v in issued if v[0]<=t)
            _,j=max(v for v in shown if v[0]<=t)
            assert j<=i
            pieces.append((end-t,i-j,gap(direction[i],direction[j]),1000*(u-z[j-1][field])))
        def stats(k):
            total=sum(p[0]*p[k] for p in pieces)/(b-a)
            quantiles=[]
            for frac in [.5,.95,1]:
                r=0
                for p in sorted(pieces,key=lambda q:q[k]):
                    r+=p[0]
                    if r>=(b-a)*frac-1e-9:break
                quantiles.append(p[k])
            return [round(x,5)for x in [total]+quantiles]
        return dict(lag=stats(1),degrees=stats(2),spanMS=stats(3),samples=len(pieces))
    return dict(sources={name:digest(p/name) for name in ('state.json','block.json')},
                sent=summarize('sent'),arrival=summarize('arrival'),receipts=sum(t>=a for t,i in shown))
if __name__=='__main__':
    cases={v:box/v for v in ('B1','B2')}
    if len(sys.argv)==2:cases['W74']=Path(sys.argv[1])
    print(json.dumps({v:analyze(p) for v,p in cases.items()},indent=1))
