"""Hash W69 app source, W75 programs and native producer before contacting the device."""
from pathlib import Path
import json,sys,hashlib
if not __debug__:raise RuntimeError('assertions required')
h=Path(__file__).resolve().parent.relative_to(Path.cwd())
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def save(k,v):(h/k).write_text(json.dumps(v,indent=1,sort_keys=True)+'\n')
r=Path('output/local-test-runs')
def prior(job,name):
    path=r/job
    f=path/'evidence'/name
    assert sha(f)==read(path/'run.json')['evidence_sha256'][name]
    return f
raw=prior('2590fb1c33ee47baa5bed3896ecdce7d','ResponseProbe.bin')
a='e1774848183d4b3a94920534678d6ca4'
base=prior(a,'before.json')
args=prior(a,'args.json')
old=prior(a,'frozen.json')
src=prior('67bd817f619d433c9db97b7d20332e1e','before.json')
m,n=read(base),read(src)
assert len(m)==len(n)==4979 and m.keys()==n.keys()
drift={k:[m[k],n[k]] for k in m if m[k]!=n[k]}
assert list(drift)==['CuePhysUITests/CueLanguageUITests.swift']
i=Path('tasks/render-sustained-20261212/sun23/integration')
patch=i/'native.patch'
verified=i/'verified.json'
v=read(verified)
assert len(v['inputs'])==6 and v['inputs'].keys()==v['output'].keys()
assert all(m[k]['sha256']==digest for k,digest in v['inputs'].items())
assert sha(patch)==v['patch']=='c4758ab870f5d36950b651de3e2101b97e21b8435f092752647c28987a3eb207'
assert v['bundle']=='com.youbilliards.r23native'
s={k:hashlib.sha256(b.encode()).hexdigest()for k,b in read(raw)['shaders'].items()}
assert v['W75']==s and s['A']==s['N']==read(old)['B'] and len(set(s.values()))==3
assert s['B']=='896f7ba6348c18b5d8cd0f31737137829f7916bfc607b73dad99bb5c07296cb7'
keys=[verified,raw,patch,base,args,old,src,h/'PLAN.md',h.parent/'w73/source.py',h.parent/'w55/device.py',h.parent/'w66/measure.py',h.parent/'w69/analysis.py',h.parent/'w69/edges.py',Path('scripts/mac_mini_queue.py'),Path('scripts/local_test_lifecycle.py'),Path('scripts/Makefile')]
save('frozen.json',dict(inputs={str(k):sha(k) for k in keys},args=read(args),diagnostic=v['bundle'],target=v['output'],overlaySHA=sha(patch),N=s['A'],B=s['B'],order=['A1','B1','B2','A2'],drift=drift))
keys=[h/k for k in ['frozen.json','freeze.py','build.py','window.py','device.py','analysis.py']]
for p in keys[1:]:compile(p.read_text(),str(p),'exec')
save('tools.json',{str(k):sha(k) for k in keys})
print('W76',v['bundle'],s['A'][:8],s['B'][:8],len(v['output']))
