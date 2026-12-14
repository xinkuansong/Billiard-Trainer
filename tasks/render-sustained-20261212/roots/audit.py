"""Read-only comparison of alternating same-process CPU measures."""
import hashlib,json
from statistics import median
from pathlib import Path
if not __debug__:raise RuntimeError("assertions required")
root=Path('output/local-test-runs/f49e3bd8ef4b4364989311bcb9461f57/evidence')
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
for p,h in json.loads((root/'inputs.json').read_bytes()).items():assert sha(p)==h
assert json.loads((root.parent/'run.json').read_bytes())['exit_code']==0
r=json.loads((root/'time.json').read_bytes())
rows=r.pop('rows')
assert r['cases']==96048 and r['timedCount']>0 and len(rows)==34 and len(set(a['digest'] for a in rows))==1
r.update(run=root.parent.name,sha=sha(root/'time.json'))
for key in ['cpu','wall']:
    groups={'aa':[],'ab':[],'ba':[]}
    samples=[[],[]]
    for i in range(17):
        a,b=rows[2*i:2*i+2]
        noise=i%4==0
        assert all(x['pair']==i and x['control']==noise and x[key]>0 for x in [a,b])
        assert [a['arm'],b['arm']]==([1,0] if i in [2,4,5,7,10,12,13,15] else [0,1])
        label='aa' if noise else ('ab' if a['arm']==0 else 'ba')
        if a['arm']==1:a,b=b,a
        groups[label].append(100*(1-b[key]/a[key]))
        if not noise:
            for x in [a,b]:samples[x['arm']].append(x[key]/r['timedCount'])
    ratios=groups['ab']+groups['ba']
    limit=max(5,2*median(map(abs,groups['aa'])))
    ok=median(ratios)>limit and min(median(groups[k]) for k in ('ab','ba'))>0 and sum(x>0 for x in ratios)>=10
    r[key]=dict(nsPerCall=[median(a) for a in samples],saving=median(ratios),positive=sum(x>0 for x in ratios),
        ab=median(groups['ab']),ba=median(groups['ba']),gate=limit,passed=ok,groups=groups)
print(json.dumps(r,indent=2))
