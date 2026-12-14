"""Only change retirement order for an accepted first aim callback in the held copy."""
from pathlib import Path
import sys,os,json,subprocess,shutil,hashlib,plistlib
sys.path.insert(0,'scripts')
import mac_mini_queue as q
from burst import burst,diff,sub
base=Path(__file__).resolve().parent
root=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
run=Path((root/'run.txt').read_text().strip())
r=json.loads((run/'run.json').read_text())
assert r['task']=='daily-w49-wake' and r['state']=='complete' and r['hold']
ev=run/'evidence'
work=run/'work'
src=work/'source'
dd=work/'DerivedData'
out=root/'early'
out.mkdir()
(out/'run.txt').write_text(str(run)+'\n')
before=json.loads((ev/'before.json').read_bytes())
assert q.working_files(src,q.ROOTS)=={**before,**json.loads((root/'short/delta.json').read_bytes())}
view='CuePhys/Core/Scene/AngleSceneView.swift'
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
v=(root.parent/'performance-daily-wave48-20261213/final-inputs'/view).read_text()
assert burst(v,True)==(src/view).read_text()
def early(text,instrument):
    prior='''    private func retireAfterFirstFrame49() {
        // A brief activation without any submission must not retire a pending change.
        guard isPlaying, sinceWake == 1 else { return }'''
    replace='''    func prepareFirstAim49(_ table: AngleTrainingScene) {
        // Only an accepted free-aim nudge can retire before the first draw.
        guard isPlaying, sinceWake == 0, idleBatch49 != nil, serial > 0,
              window != nil, !isHidden, scene === table, pointOfView === table.cameraNode,
              table.currentCameraMode == .perspective3D, table.cameraRig?.temporaryTopDownActive == false
              else { return }
        retireIdle49(early: true)
    }

    private func retireIdle49(early: Bool) {
        guard idleBatch49 != nil else { return }'''
    text=sub(text,prior,replace)
    text=sub(text,'        retireAfterFirstFrame49()','        if isPlaying, sinceWake == 1 { retireIdle49(early: false) }')
    if instrument:
        text=sub(text,'Double(serial),Double(count),(CACurrentMediaTime()-start)*1000','Double(early ? serial+1 : serial),Double(count),(CACurrentMediaTime()-start)*1000,early ? 1 : 0')
        text=sub(text,'    private var added49=0','    var aimCount49=0\n    private var added49=0')
        text=sub(text,'        handler(delta)\n        return true\n    }\n\n    func end47','        scnView?.aimCount49+=1\n        handler(delta)\n        return true\n    }\n\n    func end47')
        text=sub(text,'Double(sinceWake),target,stamp49]','Double(sinceWake),target,stamp49,Double(aimCount49)]')
        # No new graph logic outside accepted nudges. Reuse C ownership checks.
        a=text.index("            if !view.legacy49 {")
        text=text[:a]+text[text.index('            results["foreground"]',a):]
    return text
p=early(burst(v),False)
t=early(burst(v,True),True)
s=(src/vm).read_text()
anchor='        nudgeFreeAim(byDegrees: delta, tableAimCamera: rig)\n        scene.closeupViewport?.requestFirstAim39(scene)'
b=sub(s,anchor,'        scene.closeupViewport?.prepareFirstAim49(scene)\n'+anchor)
(out/'candidate.patch').write_text(diff(v,p,view)+diff(s,b,vm))
(out/'measurement.patch').write_text(diff(p,t,view))
(src/view).write_text(t)
(src/vm).write_text(b)
exec((ev/'build.inc').read_text(),globals())
