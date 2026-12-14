"""Describe this device trial without binding the trace identity to cleanup metadata."""
import json,sys,hashlib
from pathlib import Path
base=Path(__file__).resolve().parent
root=Path(sys.argv[1])
run=Path((root/'run.txt').read_text().strip())
ev=run/'evidence'
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
read=lambda p:json.loads(p.read_bytes())
before=read(ev/'before.json')
clean=read(ev/'clean.json')
actual=read(root/'delta.json')
meta=read(root/'summary.json')
archive=read(run/'run.json')['evidence_sha256']
for k in ('args.json','build.inc','clean.json','before.json','measurement.patch','integration.patch','w50.patch'):
    assert sha(ev/k)==archive[k]
for k in ('w50.patch','integration.patch','measurement.patch'):
    assert sha(base/k)==archive[k]
paths=list(sorted(clean))+['CuePhys/Core/Scene/P01CameraMotion.swift']
def source(k):
    return dict(current=sha(Path(k)),input=before[k]['sha256'],clean=clean.get(k,before[k])['sha256'],trial=actual.get(k,before[k])['sha256'])
result=dict(kit=meta,run=run.name,prior=sha(base.parent/'w49/integration.patch'),inputs=sha(ev/'before.json'),flags=sha(ev/'args.json'),
    sources={k:source(k) for k in paths},deltas={k:sha(base/k) for k in ('w50.patch','integration.patch','measurement.patch')},
    test={k:sha(root/k) for k in ('delta.json','build.log','probe/launch.json','probe/state.json')})
stage=read(root/'stage/delta.json')
assert all(stage[k]==v for k,v in clean.items())
assert set(stage)-set(clean)=={'CuePhys.xcodeproj/project.pbxproj','CuePhys/Resources/Info.plist'}
result['stage']={'kit':read(root/'stage/summary.json'),'delta':sha(root/'stage/delta.json'),'log':sha(root/'stage/build.log')}
print(json.dumps(result,indent=1))
