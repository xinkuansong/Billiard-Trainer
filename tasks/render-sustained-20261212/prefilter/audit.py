"""Audit retained evidence without relaunching any rendering."""
from pathlib import Path
from statistics import median
import math, hashlib, json

if not __debug__: raise RuntimeError("Checks required")
root=Path('output/local-test-runs/8e4d71b242e1444fb033255077313261/evidence')
old=Path('output/local-test-runs/1c66dc067b89492390a8c0917141ac54/evidence')
def sha(p): return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def read(p): return json.loads(p.read_bytes())

assert read(root.parent/'run.json')['exit_code']==0
hashes=read(root/'inputs.json')
for path,h in hashes.items(): assert sha(path)==h,path
for file in ('camera.bin','balls.bin'): assert sha(old/file)==sha(root/file)
out={'run':root.parent.name,'hashes':{},'classification':{},'routes':{}}
def load(name):
    p=root/name
    out['hashes'][name]=sha(p)
    return read(p)
def metric(rows,key):
    groups=dict(aa=[],ab=[],ba=[])
    values=[[],[]]
    assert len(rows)==18 and len(set(r['tail'] for r in rows))==1
    for i in range(9):
        pair=rows[2*i:2*i+2]
        assert [r['arm'] for r in pair]==([1,0] if i in [2,4,5,7] else [0,1])
        aa=i in [0,4,8]
        assert all(r['noise']==aa and r['pair']==i and len(r['warm'])==4 and len(r[key])==12 for r in pair)
        for r in pair:
            assert all(math.isfinite(v) and v>0 for v in r[key]+r['warm'])
            if not aa: values[r['arm']].extend(r[key])
        a,b=sorted(pair,key=lambda r:r['arm'])
        groups['aa' if aa else ('ab' if a==pair[0] else 'ba')].append(100*(1-sum(b[key])/sum(a[key])))
    limit=max(5,2*median(map(abs,groups['aa'])))
    v=groups['ab']+groups['ba']
    ab,ba=median(groups['ab']),median(groups['ba'])
    pos=sum(i>0 for i in v)
    return dict(medianMs=[median(z) for z in values],p95Ms=[sorted(z)[math.ceil(.95*len(z))-1] for z in values],
        saving=median(v),ab=ab,ba=ba,positive=pos,gate=limit,
        passed=median(v)>limit and min(ab,ba)>0 and pos>=5,pairs=groups)
c=load('classification.json')
assert len(c)==26
for fast in [False,True]:
    rows=[r for r in c if r['fast']==fast]
    assert [r['k'] for r in rows]==list(range(13))
    assert all(r['wrong']==0 and r['n']>=131072 and (r['skipped']==0)==(r['k'] in [6,7,12]) for r in rows)
    out['classification']['fast' if fast else 'safe']={k:sum(r[k] for r in rows) for k in ['n','near','skipped','wrong']}
for route in ['W30','B3']:
    prev=read(old/(route+'-checks.json'))
    x=load(route+'-checks.json')
    assert x['inputs'][:9]==prev['inputs'] and (x['width'],x['height'],x['samples'])==(2360,1640,4)
    checks=x['checks']
    assert x['exact'] and [(a['k'],a['pose']) for a in checks]==[(k,0) for k in range(13)]+[(0,1)]
    assert sha(root/(route+'-original.bgra8'))==checks[0]['a']
    assert all(a['a']==a['b']==a['aa']==a['restored'] and not any(a['delta'].values()) for a in checks)
    assert all(checks[a['k']]['a']==a['a'] for a in prev['checks'])
    assert checks[9]['a']==checks[10]['a'] and checks[0]['a']!=checks[-1]['a']
    assert 10000<x['marker']['changedPixels']<2360*1640
    v=out['routes'][route]=dict(gpu=x['gpu'],identical=len(checks),marked=x['marker']['changedPixels'])
    for kind in ('five','spread'):
        rows=load(route+'-'+kind+'.json')
        v[kind]={k:metric(rows,k) for k in ['ms','wall','cpu']}
        v[kind]['thermal']=sorted(set(r['thermal'] for r in rows))
        if kind=='five':assert rows[0]['tail']==checks[5]['a']
print(json.dumps(out,indent=2,allow_nan=False))
