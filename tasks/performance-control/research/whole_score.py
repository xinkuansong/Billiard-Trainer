"""Audit the one recorded simulator test. Units: input nanoseconds, output ms."""
from pathlib import Path
import sys,json,math,statistics as st,hashlib,collections
if not __debug__:raise RuntimeError("assertions required")
def analyze(p,*,single_ball_control=False):
    raw=p.read_bytes()
    d=json.loads(raw)
    rows=d['rows']
    assert len(rows)==123 and len(d['order'])==len(set(d['order']))==16
    assert len(d['aims'])==len(set(map(tuple,d['aims'])))==25
    assert all(row['equal'] and (row['calls']==0 if single_ball_control and row['group']=='middle-capture' else row['calls']>0) and row['bytes']>0 for row in rows)
    assert all(min(row[k] for k in ['cpuA','cpuB','wallA','wallB'])>0 for row in rows)
    rack=[row for row in rows if row['group']=='rack']
    for index in range(25):
        triple=[v for v in rack if v['index']==index]
        assert len(triple)==3 and len({(v['calls'],v['bytes'],v['events']) for v in triple})==1
        assert sum(v['null'] for v in triple)==1 and {v['oldFirst'] for v in triple if not v['null']}=={True,False}
    def stats(sub,prefix):
        a,b=([v[prefix+k]/1e6 for v in sub]for k in 'AB')
        def p95(values):return sorted(values)[math.ceil(.95*len(values))-1]
        gains=[100*(1-y/x) for x,y in zip(a,b)]
        return dict(ms=[st.median(v) for v in (a,b)],p95=[p95(v) for v in (a,b)],tailPct=100*(p95(b)/p95(a)-1),
            wins=sum(x>0 for x in gains),gain=st.median(gains),drift=st.median(map(abs,gains)),
            order=[st.median(pct for pct,row in zip(gains,sub) if row['oldFirst']==f) for f in (True,False)])
    groups={}
    for k in ['rack','same','ordinary-many-ball','near-short-rail-low-many-ball','middle-capture']:
        sel=[r for r in rows if (r['group'] if not r['null'] else 'same')==k]
        assert len(sel)=={'rack':50,'same':25}.get(k,16)
        groups[k]=dict(n=len(sel),calls=st.median(e['calls'] for e in sel),cpu=stats(sel,'cpu'),wall=stats(sel,'wall'))
    main=groups['rack']['cpu']
    threshold=max(5,2*groups['same']['cpu']['drift'])
    passed=main['gain']>threshold and min(main['order'])>0 and main['tailPct']<=0 and all(groups[k]['cpu']['tailPct']<=5 for k in list(groups)[2:])
    return dict(evidence=hashlib.sha256(raw).hexdigest(),groups=groups,minimum=threshold,passed=passed)
if __name__=='__main__':print(json.dumps(analyze(Path(sys.argv[1]),single_ball_control=sys.argv[2:]==['--ball-pairs']),indent=1,allow_nan=False))
