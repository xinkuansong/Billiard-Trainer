"""Follow up only the high-view outlier using the already frozen diagnostic source."""
import subprocess, os, json, hashlib, shutil
from pathlib import Path
if not __debug__:raise RuntimeError('assertions required')
src=Path('output/local-test-runs/d1515bac02c140489d3cce2d26cabe9b/evidence')
ev=Path(os.environ["QIUJI_TEST_EVIDENCE"])
work=Path(os.environ["QIUJI_TEST_WORK"])
here=Path(__file__).resolve().parent
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
def digest(f):return hashlib.sha256(Path(f).read_bytes()).hexdigest()
def replace(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
for p,h in json.loads((src/'inputs.json').read_bytes()).items():assert digest(p)==h
for p,h in json.loads(Path('output/local-test-runs/1c66dc067b89492390a8c0917141ac54/evidence/sha.json').read_bytes()).items():assert digest(p)==h
frames=json.loads((src/'B3-high.json').read_text())['frames']
assert len(frames)==1 and frames[0]['diff']['maximumChannelDifference']==35
for f in ['B3-base.surface','camera.bin','balls.bin']:shutil.copyfile(src/f,ev/f)
s=(src/'main.swift').read_text()
s=replace(s,'for route in ["W30","B3"] {','for route in ["B3"] {')
s=replace(s,'case "edge","high":','case "edge","high","drift":')
s=replace(s,'c=eye.simdTransform','''c=eye.simdTransform
            if key=="drift" {
                let step=Float(i<12 ? i-12:i-11)
                c.columns.3.x += 0.00035*step
                c.columns.3.z += 0.00050*step
            }''')
s=s[:s.index('        let continuous=')]+'''        let key="drift"
        try gather(route,f,nodes,key,(0..<24).map{State(key,$0)})
    }
}
'''+s[s.index('final class AngleTrainingScene'):]
(ev/'main.swift').write_text(s)
(ev/'inputs.json').write_text(json.dumps({str(p):digest(p) for p in [src/'main.swift',ev/'main.swift',here/'EDGE.md',here/'edge.py']},indent=2))
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'scene'],stderr=log,check=True)
env=os.environ.copy()
env.pop('MTL_CAPTURE_ENABLED',None)
subprocess.run([work/'scene',pkg,ev,'2360','180','motion',work],env=env,check=True)
