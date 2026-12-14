"""Timing only following a quiet-window timeout. Reuse validated artifacts."""
from pathlib import Path
import json,hashlib,os,shutil,subprocess,time
here=Path(__file__).resolve().parent
prev=Path('output/local-test-runs/d8be861f67c4478bbd6c1a8c6bff2108')
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']);work=Path(os.environ['QIUJI_TEST_WORK'])
def read(f):return json.loads(f.read_bytes())
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
old=read(prev/'run.json')
assert old['exit_code']!=0 and not list((prev/'evidence').glob('*-time.json'))
assert 'No quiet window' in (prev/'evidence/command.log').read_text()
for f,digest in old['evidence_sha256'].items():
    path=prev/'evidence'/f
    assert sha(path)==digest
    if f not in ('cpu.json','command.log'):shutil.copyfile(path,ev/f)
shutil.copyfile(here/'pack_time.py',ev/'pack_time.py')
proof={}
for f in (prev/'work').iterdir():
    if f.is_file() and not f.name.endswith('.rgba'):
        shutil.copy2(f,work/f.name)
        proof[f.name]=sha(f)
        assert sha(work/f.name)==proof[f.name]
(ev/'inputs.json').write_text(json.dumps(proof,indent=2))
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert sha(pkg/'assets/table.usdz')==read(here.parent/'lamps/materials.json')['model']
script=(here/'run.py').read_text()
exec(script[script.index('def utilization'):script.index('history=[]')])
history=[]
for i in range(100):
    history.append(utilization())
    (ev/'cpu.json').write_text(json.dumps(history))
    if len(history)>=3 and all(n==0 and v<850 for v,n in history[-3:]):break
    time.sleep(2)
else:raise RuntimeError('No compile-free window')
with (ev/'time.log').open('w') as log:
    subprocess.run([work/'native',pkg,ev,'2360','480','time',work],check=True,stderr=log,env=dict(os.environ,MTL_DEBUG_LAYER='0'))
history.append(utilization());(ev/'cpu.json').write_text(json.dumps(history))
images={}
for pose in ['base','turn','low','high','rack']:
    expected=read(Path('output/local-test-runs/06ebad01b5b54e38beae1e21538cded0/evidence')/(pose+'-time.json'))['images']['f15']
    h=read(ev/(pose+'-time.json'))['images']
    assert h['packed']==h['f15']==expected
    images[pose]=h
(ev/'images.json').write_text(json.dumps(images,indent=2))
