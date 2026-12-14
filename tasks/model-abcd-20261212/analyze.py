"""Recheck sealed run hashes, inputs, timing order and paired effects."""
from pathlib import Path
import json, statistics as st, math, hashlib, sys

if not __debug__:
    raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
rid=sys.argv[1] if len(sys.argv)>1 else 'a7c2ea7a44b34b26ad29d2044785af48'
run=here.parents[1]/'output/local-test-runs'/rid
ev=run/'evidence'
meta=json.loads((run/'run.json').read_text())
assert meta['state']=='reclaimed' and meta['exit_code']==0
for name,h in meta['evidence_sha256'].items():
    assert hashlib.sha256((ev/name).read_bytes()).hexdigest()==h,name
def load(name):
    return json.loads((ev/name).read_text())
def paired(rows,arm,metric):
    return [100*(1-sum(row[arm][metric])/sum(row['A'][metric])) for row in rows]
def describe(rows,arm):
    v=paired(rows,arm,'gpu')
    fwd=[list(row).index('A')<list(row).index(arm) for row in rows]
    assert sum(fwd)==5
    halves=[st.median(y for y,x in zip(v,fwd) if x==b) for b in [True,False]]
    signal=st.median(v)
    n=sum(y>0 for y in v)
    floor=max(5,2*st.median(map(abs,paired(rows,'A2','gpu'))))
    return dict(pct=signal,wins=n,order=halves,screen=signal>floor and min(halves)>0 and n>=8,
                syncPct=st.median(paired(rows,arm,'sync')),rounds=v)
out=dict(run=rid,groups={})
arms=['A','B','C','D','A2']
identities={}
for route in ['W30','B3']:
    mesh=load(route+'-mesh.json')
    assert mesh['bins']==[16254,16424,16254]*2 and mesh['retained']==2250
    times=load(route+'-time.json')
    audit=load(route+'-audit.json')
    assert len(times)==300
    for key in ['third','edge','high','yaw','roll','spread']:
        name=route+'-'+key
        rows=[]
        for r in range(10):
            row={x['arm']:x for x in times if x['key']==key and x['round']==r}
            order=[arms[(a+r)%5] for a in [0,1,4,2,3]]
            assert list(row)==(order if r<5 else order[::-1])
            for a,x in row.items():
                assert len(x['inputs'])==12 and x['inputs']==identities.setdefault(key,x['inputs'])
                assert len(x['gpu'])==len(x['sync'])==12 and len(x['warm'])==4
                assert all(math.isfinite(y) and y>0 for y in x['gpu']+x['sync']+x['warm'])
                assert [x['first'],x['tail']]==audit['checks'][key][arms.index(a)]
                assert x['thermal']==0
            assert row['A']['first']==row['A2']['first'] and row['A']['tail']==row['A2']['tail']
            rows.append(row)
        effects={a:describe(rows,a) for a in arms[1:]}
        noise=st.median(map(abs,effects['A2']['rounds']))
        ms={a:st.median(st.mean(x[a]['gpu']) for x in rows) for a in arms}
        out['groups'][name]=dict(ms=ms,effects=effects,noise=noise,firstFrameChanges=[x['changedPixels'] for x in audit['diffs'][key]])
        d=effects['D']
        print(name,*[round(ms[a],3) for a in arms[:4]],*[round(effects[a]['pct'],2) for a in arms[1:4]],round(noise,2),d['wins'],d['screen'],round(d['syncPct'],2))
for arm in arms[1:4]:
    items=[x['effects'][arm] for x in out['groups'].values()]
    print(arm,st.median(x['pct'] for x in items),sum(x['wins'] for x in items),sum(x['screen'] for x in items))
(here/'results.json').write_text(json.dumps(out,indent=2)+'\n')
