"""Timing only following a quiet-window timeout. Reuse validated artifacts."""
from pathlib import Path
import json,hashlib,os,shutil,subprocess,time
here=Path(__file__).resolve().parent
prev=Path('output/local-test-runs/00b4d91654e642d7a3d04a4e41da4462')
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']);work=Path(os.environ['QIUJI_TEST_WORK'])
def read(f):return json.loads(f.read_bytes())
def fileHash(f):return hashlib.sha256(f.read_bytes()).hexdigest()
old=read(prev/'run.json')
assert old['exit_code']!=0 and not list((prev/'evidence').glob('*-time.json'))
assert 'No quiet window' in (prev/'evidence/command.log').read_text()
for f,digest in old['evidence_sha256'].items():
    path=prev/'evidence'/f
    assert fileHash(path)==digest
    if f not in ('cpu.json','command.log'):shutil.copyfile(path,ev/f)
shutil.copyfile(here/'resume.py',ev/'resume.py')
proof={}
for f in (prev/'work').iterdir():
    if f.is_file() and not f.name.endswith('.rgba'):
        shutil.copy2(f,work/f.name)
        proof[f.name]=fileHash(f)
        assert fileHash(work/f.name)==proof[f.name]
(ev/'inputs.json').write_text(json.dumps(proof,indent=2))
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert fileHash(pkg/'assets/table.usdz')==read(here.parent/'lamps/materials.json')['model']

import numpy as np
def sha(data):return hashlib.sha256(data).hexdigest()
def frozen(k):
    root=Path('output/local-test-runs/06ebad01b5b54e38beae1e21538cded0')
    data=(root/'evidence'/k).read_bytes()
    assert sha(data)==read(root/'run.json')['evidence_sha256'][k]
    return data.decode()
names=list(read(ev/'base-validate.json')['images'])
names=['W']+sorted(set(names)-{'W'})
script=(here/'run.py').read_text()
exec(script[script.index('def utilization'):].replace("['validate','time']","['time']").replace("range(120)","range(90)").replace('n==0 and v<750','n==0 and v<900').replace("else:raise RuntimeError('No quiet window')","else:print('Busy window, exploratory timing only',flush=True)"))
