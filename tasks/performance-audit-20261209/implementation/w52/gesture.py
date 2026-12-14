"""One XCTest method drives the actual UIKit pan recognizer in the new path only."""
import json,sys,subprocess,shutil
from pathlib import Path
sys.path.insert(0,'scripts')
base=Path(__file__).resolve().parent
sys.path.insert(0,str(base.parent/'w50'))
import mac_mini_queue as q
from patch import view,vm,sub,diff
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
read=lambda p:json.loads(p.read_bytes())
run=Path((home/'run.txt').read_text().strip())
assert read(run/'run.json')['task']=='daily-w52-equal' and read(run/'run.json')['hold']
ev=run/'evidence'
work=run/'work'
src=work/'source'
out=home/'gesture'
out.mkdir()
(out/'run.txt').write_text(str(run)+'\n')
before=read(ev/'before.json')
assert q.working_files(src,q.ROOTS)=={**before,**read(home/'delta.json')}
tests='CuePhysUITests/V52DailyClearanceUITests.swift'
old={k:(src/k).read_text() for k in (view,vm,tests)}
subprocess.run(['/usr/bin/patch','-p1','-s','-f','-i',str(base.parent/'w51/scale.patch')],cwd=src,check=True)
v=(src/view).read_text()
assert 'UIView defaults to 1x' in v
k='            panTouchOrigin = origin'
v=sub(v,k,k+'\n            Follow51.shared.touched(touch)')
k='        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {'
v=sub(v,k,k+'\n            Follow51.shared.pan(gesture)')
k='    private func handoff(_ model:PositionPlayViewModel,_ c:AngleSceneView.Coordinator,_ v:TableSceneViewport,toggle:()->Void) async {'
v=sub(v,k,(base.parent/'w51/Touches.swift.in').read_text()+k)
k='        if ProcessInfo.processInfo.arguments.contains("-w51Handoff") {'
v=sub(v,k,'''        if ProcessInfo.processInfo.arguments.contains("-w51Gesture") {
            armGesture(model)
            return
        }
'''+k)
v=sub(v,'dir.appendingPathComponent("state.json")','dir.appendingPathComponent(ProcessInfo.processInfo.arguments.contains("-daily.directRenderingTrial") ? "direct.json" : "native.json")')
(src/view).write_text(v)
k='        direct?.requestFirstAimFrame(scene)'
(src/vm).write_text(sub(old[vm],k,k+'\n        Follow51.shared.accepted(self,delta:delta)'))
args=read(home/'direct/args.json')
args.remove('-daily.directRenderingTrial')
args.append('-w51Gesture')
(src/tests).write_text(old[tests]+sub((base/'Gesture.swift.in').read_text(),'ARGS51',json.dumps(args,ensure_ascii=False)))
(base/'gesture.patch').write_text(''.join(diff(old[k],(src/k).read_text(),k)for k in old))
cmd=['make','-f',str(Path('scripts/Makefile').resolve()),'_test','PROJECT_FLAG=-project '+str(src/'CuePhys.xcodeproj'),'SCHEME=CuePhysUITour','BUILD_DIR='+str(work/'build'),'DERIVED_DATA='+str(work/'DerivedData'),'TEST_DESTINATION=platform=iOS,id='+uid,'ONLY_TESTING=CuePhysUITests/V52DailyClearanceUITests/testW51PhysicalPan','TEST_CODE_COVERAGE=NO','TEST_BUILD_SETTINGS=-jobs 7 ARCHS=arm64 CODE_SIGN_STYLE=Automatic']
(out/'common.json').write_text(json.dumps(cmd))
cmd+=['TEST_ACTION=build-for-testing','TEST_LOG='+str(out/'build.log'),'TEST_JUNIT='+str(out/'build.xml')]
with (out/'make.log').open('w') as log:subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT,check=True)
print('Built gesture method',flush=True)
