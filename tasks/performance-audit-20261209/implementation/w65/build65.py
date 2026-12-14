"""Apply the exact W62 joint patch to a managed disposable source tree, then replace only the diagnostic driver and logger."""
from pathlib import Path
import sys,json,hashlib,os,shutil,subprocess,plistlib
sys.path.insert(0,'scripts')
import mac_mini_queue as q
q65=Path(__file__).resolve().parent
h=q65.parent/'w63'
root=Path.cwd()
work=Path(os.environ['QIUJI_TEST_WORK'])
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
src=work/'source'
out=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
bid='com.youbilliards.w65queue'
assert out.name=='rack'
shutil.copy2(__file__,ev/'build65.py')
assert not (out/'run.txt').exists()
(out/'run.txt').write_text(str(ev.parent)+'\n')
read=lambda p:json.loads(p.read_bytes())
save=lambda p,r:p.write_text(json.dumps(r,indent=1)+'\n')
w62=h.parent/'w62'
frozen=read(w62/'joint.json')['manifest']
base=Path(Path('output/performance-daily-wave62-20261214/run.txt').read_text().strip())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
patch=w62/'joint.patch'
assert sha(patch)==frozen['combined']
assert all(sha(Path(k))==v for k,v in frozen['source'].items())
for name in ['input.json','args.json']:
    f=base/'evidence'/name
    assert sha(f)==read(base/'run.json')['evidence_sha256'][name]
    shutil.copy2(f,ev/name)
for f in (h/'build.py',h/'Endurance.swift.in'):shutil.copy2(f,ev/f.name)
now=q.working_files(root,q.ROOTS)
save(ev/'before.json',now)
for k,row in now.items():
    path=src/k
    path.parent.mkdir(parents=True,exist_ok=True)
    q.copy_file(root/k,path)
    path.chmod(0o755 if row['executable']else 0o644)
subprocess.run(['git','apply','--no-index',patch],cwd=src,check=True)
s=src/'CuePhys/Core/Scene/AngleSceneView.swift'
t=s.read_text()
raw=read(ev/'input.json')
probe=(ev/'Endurance.swift.in').read_text().replace('__INPUT__',str(raw['bits'])).replace('__SEED__',str(raw['seed']))
if out.name in ('manual','rack'):
    exec((h/'manual.py').read_text())
if out.name=='rack':
    exec((h/'rack.py').read_text())
if out.name=='match':
    exec((h/'link.py').read_text())
exec((q65/'edit.py').read_text())
i=t.index('        guard let payload=Data(base64Encoded:')
j=t.index('        model.board61=nil',i)+len('        model.board61=nil')
t=t[:i]+probe+t[j:]
t=t.replace('com.youbilliards.w62joint',bid)
t=t.replace('    private var events=[[String:Any]]()', '    private var events=[[String:Any]]()\n    func drain() -> [[String:Any]] {lock.withLock {let old=events;events=[];return old}}')
t=t.replace('    private let frames=FollowFrames51.shared','    private let frames=FollowFrames51.shared\n    private let storage63=Storage63()')
t=t.replace('        meta["frames"]=frames.snapshot()', '        meta["stamp"]=Date().timeIntervalSince1970\n        meta["tick"]=CACurrentMediaTime()')
s.write_text(t)
subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',s],check=True)
save(ev/'manifest.json',dict(w62=frozen,angle=sha(s),driver=sha(ev/'Endurance.swift.in')))
fixed={'target':frozen['source']}
if out.name=='rack':fixed['target']=set(fixed['target'])|{cue}
local=(h.parent/'w55/device.py').read_text()
tool=local[local.index('    proj=src/'):local.index('def run(which):')].replace('球迹 W55 对照','球迹 W65 调度' if out.name=='rack' else '球迹 W63 手测' if out.name=='manual' else '球迹 W63 能耗')
exec('if True:\n'+tool)
verify(work/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app')
print('built verified',bid)
