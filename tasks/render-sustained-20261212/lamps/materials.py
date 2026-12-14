"""Compare current package material subsets with archived SceneKit import. Read only."""
from pathlib import Path
import hashlib, json, re, subprocess
if not __debug__:raise RuntimeError("assertions required")
model=Path('CuePhys/Resources/ModelTrial20261010_TaiQiuZhuo.usdz')
digest=hashlib.sha256(model.read_bytes()).hexdigest()
assert digest in Path('CuePhys/Core/Scene/ModelAssetTrial.swift').read_text()
archive=Path('output/local-test-runs/d2f8b17a13d74432937e2abf56dc44de')
data=(archive/'evidence/geometry.json').read_bytes()
assert hashlib.sha256(data).hexdigest()==json.loads((archive/'run.json').read_bytes())['evidence_sha256']['geometry.json']
match,=[n for n in json.loads(data)['nodes'] if any(e['material']=='TaiNi' for e in n['elements'])]
proc=subprocess.Popen(['/usr/bin/usdcat',model],stdout=subprocess.PIPE)
byMesh={}
active=None
for line in proc.stdout:
    if m:=re.match(rb'^\s*def Mesh "([^"]+)"',line):
        active=m[1].decode()
        byMesh.setdefault(active,[])
    if m:=re.match(rb'^\s*def GeomSubset "([^"]+)"',line):
        byMesh[active].append(m[1].decode())
assert proc.wait()==0
name,=[k for k,v in byMesh.items() if 'TaiNi' in v]
assert name==match['node']=='Plane_001'
assert byMesh[name]==[e['material'] for e in match['elements']]
print(json.dumps(dict(model=digest,mesh=name,oldSceneKitAndCurrentSubsets=byMesh[name]),indent=2))
