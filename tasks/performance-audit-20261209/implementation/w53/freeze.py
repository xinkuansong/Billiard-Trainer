"""Record only the actual diagnostic inputs and immutable outputs before returning the managed build tree."""
from pathlib import Path
import hashlib,sys,plistlib,json
sys.path.insert(0,'scripts')
import mac_mini_queue as q
K=Path(__file__).resolve().parent
d=Path('output/performance-daily-wave53-20261213/gesture')
r=Path((d/'run.txt').read_text().strip())
t=Path('output/performance-daily-wave52-20261213/equal')
p=Path((t/'run.txt').read_text().strip())
read=lambda f:json.loads(f.read_bytes())
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
before=read(r/'evidence/before.json')
source=r/'work/source'
actual=q.working_files(source,q.ROOTS)
assert actual=={**before,**read(d/'delta.json')}
current=q.working_files(Path.cwd(),q.ROOTS)
def prod(x):return {k:v for k,v in x.items() if k.startswith(('CuePhys/','CuePhys.xcodeproj/','Packages/'))}
assert prod(before)==prod(read(p/'evidence/before.json'))
newer=sorted(k for k in set(prod(current))|set(prod(before)) if current.get(k)!=before.get(k))
print(newer)
(d/'workspace-drift.json').write_text(json.dumps(newer,indent=1)+'\n')
assert sha(d/'direct.json')==read(K/'pan.json')['W53']['sha']
assert (d/'before.txt').read_bytes()==(d/'after.txt').read_bytes()
s=read(d/'summary.json')
assert s['passedTests']==1 and s['failedTests']==s['skippedTests']==0
app=r/'work/DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
id=plistlib.loads((app/'Info.plist').read_bytes())['CFBundleIdentifier']
assert id=='com.youbilliards.w53checks'
same=[x for x in ('route.patch','handoff.patch','equal.patch','measurement.patch') if sha(p/'evidence'/x)==read(p/'run.json')['evidence_sha256'][x]]
assert len(same)==4
out=dict(run=r.name,parent=p.name,prodCount=len(prod(before)),bundle=id,
    uuid=(d/'CuePhys.uuid').read_text().split()[1],binary=sha(app/'CuePhys'),pid=read(d/'direct.json')['pid'],
    patch={f:sha(p/'evidence'/f)for f in same},gesture=sha(K.parent/'w52/gesture.patch'),timing=sha(K/'timing.patch'),
    buildInputs=sha(r/'evidence/before.json'),gestureInputs=sha(d/'delta.json'),w51Match=sha(K.parent/'w51/events.py'),
    results={n:sha(d/n)for n in ['direct.json','summary.json','device.log','tests.json','build.log','build-type.log']})
(K/'identity.json').write_text(json.dumps(out,indent=1)+'\n')
print(id,len(prod(before)),out['pid'])
