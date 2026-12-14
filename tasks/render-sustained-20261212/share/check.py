"""Functional test only. No device activity. Check GPU results against raw bytes."""
from pathlib import Path
import os,hashlib,json,subprocess,shutil,zlib
import numpy as np

if not __debug__:raise RuntimeError("requires assertions")
here=Path(__file__).resolve().parent
work=Path(os.environ['QIUJI_TEST_WORK'])
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
for name in ('check.py','PLAN.md','probe.swift','compare.metal'):
    shutil.copyfile(here/name,ev/name)
old=json.loads((here.parent/'grid/device.json').read_bytes())
base=Path('output/local-test-runs')/old['run']
record=json.loads((base/'run.json').read_bytes())
def frame(pose,version):
    digest=old[pose]['images'][version]
    name=f'Lamps/{pose}-{digest}.deflate'
    b=(base/'evidence'/name).read_bytes()
    assert hashlib.sha256(b).hexdigest()==record['evidence_sha256'][name]
    try:raw=zlib.decompress(b,-15)
    except zlib.error:raw=zlib.decompress(b)
    assert hashlib.sha256(raw).hexdigest()==digest
    return np.frombuffer(raw,'u1').reshape(1640,2360,4)
a,b,c,d=[frame(k,v) for k in ('third','first') for v in ('before','candidate')]
# Boundary canaries are synthetic, not modified captures.
zero=np.zeros_like(a)
last=zero.copy()
last[-1,-1,3]=1
edge=last.copy()
edge[0,-1,0]=255
first=edge.copy()
first[0,0,1]=1
frames={1:a,2:a,3:b,4:c,5:d,6:c,8:zero,9:last,10:edge,11:first,12:first}
expected=[]
for i,x in frames.items():
    x.tofile(work/f'{i}.raw')
    continuous=i-1 in frames
    diff=np.abs(x.astype('i2')-frames[i-1]).max(2) if continuous else np.zeros(1)
    expected.append(dict(id=i,compared=continuous,pixels=2360*1640 if continuous else 0,
                         changed=int(np.count_nonzero(diff)),peak=int(diff.max())))
(ev/'ids.json').write_text(json.dumps(list(frames)))
(ev/'expected.json').write_text(json.dumps(expected,indent=2))
subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'probe.swift','-o',work/'probe'],check=True)
with (ev/'validation.log').open('w') as log:
    subprocess.run([work/'probe',work,ev],env=dict(os.environ,MTL_DEBUG_LAYER='1'),stderr=log,check=True)
log=(ev/'validation.log').read_text().lower()
assert 'validation enabled' in log and 'error:' not in log
result=json.loads((ev/'delta.json').read_bytes())
assert result['results']==expected
print(result)
