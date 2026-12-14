"""Review only the existing first two frames. Distinct variants and orders, not repeated estimates."""
from pathlib import Path
import json,hashlib
h=Path(__file__).resolve().parent
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
runs=[]
for name,source in [('effects',h.parent/'w56/timing.json'),('header',h.parent/'w56/row-timing.json'),('press',h/'timing.json'),('gate',h/'gate/timing.json')]:
    t=json.loads(source.read_bytes())
    for r in t['runs']:
        row=dict(group=name,sha=sha(source),pid=t['pid'],mode=r['mode'],frames=[])
        for idx,f in enumerate(r['rows'][:2],1):
            assert f['k']==idx and f['appMatch'] and f['candidates']==1
            row['frames'].append(dict(k=idx,pose=f.get('input'),passes=f['passes'],tableMargin=round(f['targetRefresh']-f['end'],5),
                compositeGPUMargin=round(f['targetRefresh']-f['compEnd'],5),completionMargin=f['margin'],
                leadAtRead=round(f['targetRefresh']-f['sampled'],5),
                generationLead=round(f['targetRefresh']-f['generation'],5),
                compositorStartLead=round(f['targetRefresh']-f['firstComposite'],5),
                startToRead=round(f['sampled']-f['firstComposite'],5),
                startToFirstSurface=round(f['reads'][0]['ms']-f['firstComposite'],5),
                firstSurfaceToTable=round(f['sampled']-f['reads'][0]['ms'],5),
                readToEnd=round(f['compEnd']-f['sampled'],5),elapsedBeforeRead=round(f['sampled']-f['end'],5),miss=f['miss']))
        runs.append(row)
for i in (0,1):
    rows=[r['frames'][i]for r in runs]
    print('frame',i+1,'late',sum(x['miss']>0 for x in rows),'of',len(rows))
    for x in rows:print(*[x[k] for k in ('passes','generationLead','compositorStartLead','startToRead','startToFirstSurface','firstSurfaceToTable','leadAtRead','readToEnd','miss')])
(h/'history.json').write_text(json.dumps(runs,indent=1)+'\n')
