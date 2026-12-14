"""Apply W49 to verified W48 inputs in an isolated workspace."""
from pathlib import Path
import sys,os,subprocess,json,hashlib,shutil,plistlib
sys.path.insert(0,'scripts')
import mac_mini_queue as q
from patch import change,diff
base=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
src=work/'source'
assert not (home/'run.txt').exists()
(home/'run.txt').write_text(str(ev.parent)+'\n')
for f in list(base.glob('*.in'))+[Path(__file__),base/'patch.py']: shutil.copy2(f,ev/f.name)
prev=home.parent/'performance-daily-wave48-20261213'
e=Path((prev/'run.txt').read_text().strip())/'evidence'
identity=json.loads((base.parent/'w48/identity.json').read_text())
assert q.digest(e/'before.json')==identity['inputs'] and q.digest(prev/'turn/delta.json')==identity['cases']['turnImages']['delta']
assert q.digest(e/'args.json')==json.loads((e.parent/'run.json').read_text())['evidence_sha256']['args.json']
shutil.copy2(e/'args.json',ev/'args.json')
prior=json.loads((e/'before.json').read_text())
delta=json.loads((prev/'turn/delta.json').read_text())
before=q.working_files(Path.cwd(),q.ROOTS)
(ev/'before.json').write_text(json.dumps(before,sort_keys=True))
drift=[k for k in set(before)|set(prior) if k.startswith(('CuePhys/','CuePhys.xcodeproj/','Packages/')) and prior.get(k)!=before.get(k)]
# The independent camera work must not become a second variable in this comparison.
frozen={k:prev/'final-inputs'/k for k in delta}
frozen['CuePhys/Core/Scene/P01CameraMotion.swift']=e/'P01CameraMotion.swift'
assert set(drift)<=set(frozen),drift
(ev/'source-diff.json').write_text(json.dumps(drift,sort_keys=True))
for rel,entry in before.items():
    f=src/rel
    f.parent.mkdir(parents=True,exist_ok=True)
    source=frozen.get(rel,Path(rel))
    q.copy_file(source,f)
    f.chmod(0o755 if entry['executable'] else 0o644)
assert q.working_files(src,q.ROOTS)=={**before,**{f:prior[f] for f in frozen},**delta}
bid='com.youbilliards.w49checks'
for key,count in [('CuePhys.xcodeproj/project.pbxproj',8),('CuePhys/Resources/Info.plist',2)]:
    p=src/key
    t=p.read_text()
    assert t.count('w48checks')==count
    p.write_text(t.replace('w48checks','w49checks').replace('W48 核对','W49 调瞄'))
view='CuePhys/Core/Scene/AngleSceneView.swift'
v=(src/view).read_text()
impl=change(v)
actual=change(v,True)
(src/view).write_text(actual)
(ev/'candidate.patch').write_text(diff(v,impl,view))
(ev/'measurement.patch').write_text(diff(impl,actual,view))
dd=work/'DerivedData'
out=home
script=(e/'incremental.py').read_text()
assert q.digest(e/'incremental.py')==json.loads((e.parent/'run.json').read_text())['evidence_sha256']['incremental.py']
(ev/'build.inc').write_text(script[script.index('aft=q.working_files'):].replace('com.youbilliards.w47checks',bid))
exec((ev/'build.inc').read_text(),globals())
