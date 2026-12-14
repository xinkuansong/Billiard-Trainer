"""Reuse the sealed Mac fixture. Only change submesh ownership and the diagnostic callback."""
from pathlib import Path
import hashlib,json,os,subprocess,shutil
from itertools import combinations
import struct,math
assertion_enabled=__debug__
if not assertion_enabled: raise RuntimeError("checks required")
here=Path(__file__).resolve().parent
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
orig=Path('output/local-test-runs/245706cf640e49adb31cd0e3018c0934')
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
model=json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
for f in (pkg/'assets/table.usdz',Path('CuePhys/Resources/ModelTrial20261010_TaiQiuZhuo.usdz')):
    assert hashlib.sha256(f.read_bytes()).hexdigest()==model
manifest=json.loads((orig/'run.json').read_bytes())
assert manifest['exit_code']==0
def load(key):
    data=(orig/'evidence'/key).read_bytes()
    assert hashlib.sha256(data).hexdigest()==manifest['evidence_sha256'][key]
    return data
for f in ('host.py','PLAN.md','handoff.swift'):
    shutil.copyfile(here/f,ev/f)
for f in ['camera.bin','balls.bin','plane.bin','response.bin','fold.bin','W30-W.surface']+['W30-'+s+'.json' for s in ('yaw','roll','spread','fade','edge','high')]:
    (ev/f).write_bytes(load(f))
balls=[b for b in struct.iter_unpack('<4f',load('balls.bin')) if b[3]>0]
assert len(balls)==5 and all(abs(h-.028575)<1e-6 for x,z,h,w in balls)
assert all(math.dist(a[:2],b[:2])>=.05715 for a,b in combinations(balls,2))
s=load('main.swift').decode()
assert s.count('["W","M","T","P"].map')==1
s=s.replace('["W","M","T","P"].map','["W"].map')
s=s[:s.index('func experiment() throws')]+(ev/'handoff.swift').read_text()+'\n'+s[s.index('do {try experiment()}'):]
(ev/'main.swift').write_text(s)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'scene'],stderr=log,check=True)
with (ev/'validation.log').open('w') as log:
    subprocess.run([work/'scene',pkg,ev,'2360','120','validate',work],env=dict(os.environ,MTL_DEBUG_LAYER='1'),stderr=log,check=True)
text=(ev/'validation.log').read_text().lower()
assert 'validation enabled' in text and 'error:' not in text
print((ev/'audit.json').read_text()[:1350])
