from pathlib import Path
import hashlib, json

root=Path(__file__).resolve().parents[2]
out=root/'output/frozen-direct-strike-20261103'
data=json.loads((out/'direct.json').read_text())
execution=json.loads((out/'execution.json').read_text())
assert execution['exit']==0
assert data['pocketNoseRestitution']==0.75
assert data['spinX']==data['spinY']==data['elevation']==0
rows=data['rows']
assert len(rows)==972 and all(r['settled'] for r in rows)
assert all(all(abs(x)<1e-5 for x in r['initialOmega']) for r in rows)
summary={'target':data['target'],'cases':len(rows),'baseline':[]}
for speed in sorted({r['cueSpeed'] for r in rows}):
    group=[r for r in rows if r['cueSpeed']==speed]
    assert len(group)==81 and len({r['angleDegrees'] for r in group})==81
    baseline=next(r for r in group if r['angleDegrees']==0)
    clean=[r['angleDegrees'] for r in group
           if r['pocket']=='pocket_3' and all(i in (50,51) for i in r['cushions'])]
    summary['baseline'].append(dict(cueSpeed=speed,initialBallSpeed=baseline['initialBallSpeed'],
        potted=baseline['pocket']=='pocket_3',pocket=baseline['pocket'],cushions=baseline['cushions'],
        selectedPocketOnlyJawAngles=clean))
manifest=json.loads((out/'source-manifest.json').read_text())
summary['sourceDrift']=[p for p,h in manifest.items() if hashlib.sha256((root/p).read_bytes()).hexdigest()!=h]
(out/'summary.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2))
print(json.dumps(summary,ensure_ascii=False,indent=2))
