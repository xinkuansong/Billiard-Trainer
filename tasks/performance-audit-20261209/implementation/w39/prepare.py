"""Produce an isolated F1 probe from the exact W38 E1 sources. No product edits."""
from pathlib import Path
import sys, json, hashlib
here=Path(__file__).resolve().parent
e=here.parent/'w38'
out=Path(sys.argv[1])
out.mkdir(exist_ok=True,parents=True)
assert not (out/'run.txt').exists()
hashes=json.loads((e/'E1.json').read_text())['sha']
def load(p):
 b=(e/p).read_bytes()
 assert hashlib.sha256(b).hexdigest()==hashes[p],p
 return b.decode()
def change(s,x,y):
 assert s.count(x)==1,x
 return s.replace(x,y)
for n in ('args.json','run.py'):(out/n).write_text(load(n))
(out/'device.py').write_text(load('device.py').replace("'E1'","'F1'"))
(out/'setup.py').write_text(Path(__file__).read_text())
probe=load('probe.py')+'''
# A successful free-aim update leaves its camera transaction in nudgeFreeAim's defer.
line39='        nudgeFreeAim(byDegrees: delta, tableAimCamera: rig)'
patch(vm,line39,line39+'\\n        scene.closeupViewport?.requestFirstAim39(scene)')
'''
(out/'probe.py').write_text(probe)
old=load('Surface.swift')
v=change(old,'    func issue38(_ target:Double) {','''    func requestFirstAim39(_ table:AngleTrainingScene) {
        guard isPlaying, sinceWake==0, serial>0, window != nil, !isHidden,
              scene === table, pointOfView === table.cameraNode,
              table.currentCameraMode == .perspective3D, table.cameraRig?.temporaryTopDownActive == false
              else {return}
        let t=CACurrentMediaTime()
        let previous=serial
        issue38(0)
        if trace {
            LampMotion.shared.log(["k":"wakeAim39","t":t,"seq":serial,"sent":previous+1==serial,
                                   "returned":CACurrentMediaTime()])
        }
    }
    func issue38(_ target:Double) {''')
v=change(v,'        cmd.addCompletedHandler { buf in','''        if trace && index<=4 {
            cmd.addScheduledHandler { buf in
                rec.log(["k":"scheduled39","seq":id,"t":CACurrentMediaTime(),"status":buf.status.rawValue])
            }
        }
        cmd.addCompletedHandler { buf in
            if trace && index<=4 {
                rec.log(["k":"completed39","seq":id,"t":CACurrentMediaTime()])
            }''')
(out/'Surface.swift').write_text(v)
pr=load('projection.swift')
new=change(pr,'    ref.scene=nil','''    // Only after all measured samples. Inspect the previously unexplained count.
    ref.allowsCameraControl=false
    func recognizers(_ view:UIView)->[[String:Any]] {
        (view.gestureRecognizers ?? []).map {g in
            ["type":String(describing:type(of:g)),"enabled":g.isEnabled,
             "touches":(g as? UITapGestureRecognizer)?.numberOfTouchesRequired ?? 0,
             "taps":(g as? UITapGestureRecognizer)?.numberOfTapsRequired ?? 0,
             "min":(g as? UIPanGestureRecognizer)?.minimumNumberOfTouches ?? 0,
             "max":(g as? UIPanGestureRecognizer)?.maximumNumberOfTouches ?? 0]
        }
    }
    LampMotion.shared.log(["k":"gestures39","reference":recognizers(ref),"host":recognizers(host)])
    ref.scene=nil''')
(out/'projection.swift').write_text(new)
s=change(change(load('LampMotion.swift'),old,v),pr,new)
(out/'LampMotion.swift').write_text(s)
