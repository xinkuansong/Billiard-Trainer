"""Use only the W71 fields common to the paired, ordered simulator and device runs."""
from pathlib import Path
import json,hashlib
if not __debug__:raise RuntimeError("assertions required")
def compare(t):
    sources={}
    last={}
    for tag in ['A1','B1','B2','A2','direct']:
        wave=74 if tag=='direct' else 71
        p=Path('output/performance-daily-wave%d-20261214/device'%wave)/tag/'state.json'
        data=p.read_bytes()
        sources[tag]=hashlib.sha256(data).hexdigest()
        s=json.loads(data)
        assert s['samples'][1]['velocity']==2
        current=s['samples'][1]['board']
        if not last:board=current
        assert current==board and all(v['board']==board for v in s['samples'])
        pred=s['results71'][-1].copy()
        assert pred.pop('g')==85 and list(map(str,pred['free']))==t['aims'][-1]
        last[tag]=pred
    variants=t.get('orders',[])
    assert len(variants)==4
    result=[]
    for i,v in enumerate(variants):
        names=['_'+str(k+1)for k in range(15)]
        if i&1:names[9],names[12]=names[12],names[9]
        if i&2:names[3],names[11]=names[11],names[3]
        assert v['index']==i and v['same'] and v['order']==names
        r=v['prediction']
        assert all(r.keys()==q.keys()and r['free']==q['free']for q in last.values())
        diff={name:[k for k in r if r[k]!=q[k]]for name,q in last.items()}
        result.append(dict(index=i,match=[k for k in diff if not diff[k]],different=diff,time=r['time'],
            pairs=[ev[1]for ev in r['events'] if ev[1].startswith('ballBall')]))
    return dict(source=sources,groups=result)
