"""Construct a matched controller from the W50 uninstrumented input. No checkout files are edited."""
import json,sys,os,subprocess,shutil,plistlib
from pathlib import Path
sys.path.insert(0,'scripts')
base=Path(__file__).resolve().parent
sys.path.insert(0,str(base.parent/'w50'))
import mac_mini_queue as q
from patch import view,vm,page,diff,sub
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
prior=Path(sys.argv[3]).resolve()
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
src=work/'source'
assert not (home/'run.txt').exists()
(home/'run.txt').write_text(str(ev.parent)+'\n')
# W53 single gesture. Copy the frozen W52C app and add clocks to the existing completion only.
read=lambda p:json.loads(p.read_bytes())
for f in base.glob('*.py'):shutil.copy2(f,ev/f.name)
parent=Path(Path('output/performance-daily-wave50-20261213/run.txt').read_text().strip())/'evidence'
for d,files in [(parent,['integration.patch']),(prior,['before.json','route.patch','handoff.patch','equal.patch','measurement.patch'])]:
    for k in files:
        assert q.digest(d/k)==read(d.parent/'run.json')['evidence_sha256'][k]
before=q.working_files(Path.cwd(),q.ROOTS)
prev=json.loads((prior/'before.json').read_bytes())
def app(d):return {k:v for k,v in d.items() if k.startswith(('CuePhys/','CuePhys.xcodeproj/','Packages/'))}
drift=[k for k in set(app(before))|set(app(prev)) if prev.get(k)!=before.get(k)]
assert not drift,drift
(ev/'before.json').write_text(json.dumps(before,sort_keys=True))
for rel,row in before.items():
    f=src/rel
    f.parent.mkdir(parents=True,exist_ok=True)
    q.copy_file(Path(rel),f)
    f.chmod(0o755 if row['executable'] else 0o644)
def apply(p):
    subprocess.run(['/usr/bin/patch','-p1','-s','-f','-i',str(p.resolve())],cwd=src,check=True)
apply(parent/'integration.patch')
for k in ('route','handoff','equal','measurement'):apply(prior/(k+'.patch'))
assert q.working_files(src,q.ROOTS)=={**before,**read(home.parent/'performance-daily-wave52-20261213/equal/delta.json')}
apply(base.parent/'w52/gesture.patch')
out=home/'gesture'
out.mkdir()
(out/'run.txt').write_text(str(ev.parent)+'\n')
files=[view,'CuePhys.xcodeproj/project.pbxproj','CuePhys/Resources/Info.plist','CuePhysUITests/V52DailyClearanceUITests.swift']
old={k:(src/k).read_text() for k in files}
v=old[view]
v=sub(v,'    private struct Request {','''    private struct Request {
        let issued53, entered53: Double
        let ahead53: Int''')
k='    func issue(_ layer: CAMetalLayer, token: TableDrawToken, wake: UInt64?) {'
v=sub(v,k,k+'\n        let issueTime53 = CACurrentMediaTime()')
v=sub(v,'requests.append(Request(layer: layer','requests.append(Request(issued53: issueTime53, entered53: CACurrentMediaTime(), ahead53: requests.count, layer: layer')
v=sub(v,'draw(d, token: token, wake: request.wake)','draw(d, token: token, wake: request.wake, record: request)')
v=sub(v,'private func draw(_ d: CAMetalDrawable, token: TableDrawToken, wake: UInt64?) {','''private func draw(_ d: CAMetalDrawable, token: TableDrawToken, wake: UInt64?, record: Request) {
        let encode53 = CACurrentMediaTime()''')
k='        cmd.addCompletedHandler { command in'
v=sub(v,k,'''        let issued53 = record.issued53, entered53 = record.entered53, ahead53 = record.ahead53
        let drawable53 = d.drawableID
        let submit53 = CACurrentMediaTime()
        cmd.addCompletedHandler { command in
            FollowFrames51.shared.gpu53(drawable53, issued53, entered53, ahead53, encode53, submit53, command)''')
k='    func drawable(_ d:CAMetalDrawable,_ start:Double,_ end:Double) {'
v=sub(v,k,'''    func gpu53(_ drawable:Int, _ issue:Double, _ entered:Double, _ ahead:Int, _ encode:Double, _ submit:Double, _ cmd:MTLCommandBuffer) {
        let callback = CACurrentMediaTime()
        let (n,id) = next()
        guard n>0 else {return}
        let row:[String:Any] = ["n":n, "id":id, "event":"gpu53", "drawable":drawable,
           "issued":issue,"entered":entered,"ahead":ahead,"encode":encode,"submit":submit,
           "gpuStart":cmd.gpuStartTime,"gpuEnd":cmd.gpuEndTime,"callback":callback,
           "ok":cmd.status == .completed]
        append(row)
    }
'''+k)
(src/view).write_text(v)
for k in files[1:]:
    (src/k).write_text(old[k].replace('w52cchecks','w53checks').replace('球迹 W52C','球迹 W53'))
(ev/'timing.patch').write_text(''.join(diff(old[k],(src/k).read_text(),k)for k in files))
(ev/'delta.json').write_text(json.dumps({k:v for k,v in q.working_files(src,q.ROOTS).items() if before.get(k)!=v},sort_keys=True))
cmd=['make','-f',str(Path('scripts/Makefile').resolve()),'_test','PROJECT_FLAG=-project '+str(src/'CuePhys.xcodeproj'),'SCHEME=CuePhysUITour','BUILD_DIR='+str(work/'build'),'DERIVED_DATA='+str(work/'DerivedData'),'TEST_DESTINATION=platform=iOS,id='+uid,'ONLY_TESTING=CuePhysUITests/V52DailyClearanceUITests/testW51PhysicalPan','TEST_CODE_COVERAGE=NO','TEST_BUILD_SETTINGS=-jobs 7 ARCHS=arm64 CODE_SIGN_STYLE=Automatic']
(out/'common.json').write_text(json.dumps(cmd))
cmd+=['TEST_ACTION=build-for-testing','TEST_LOG='+str(out/'build.log'),'TEST_JUNIT='+str(out/'build.xml')]
with (out/'make.log').open('w') as log:subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT,check=True)
print('Built gesture method',flush=True)
