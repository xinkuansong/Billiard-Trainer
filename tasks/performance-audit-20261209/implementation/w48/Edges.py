"""Constrain layer opacity to the explicitly opaque 3D table and notify delayed pocket actions."""
import sys,os,subprocess,json,hashlib,shutil,plistlib,difflib
from pathlib import Path
sys.path.insert(0,'scripts')
import mac_mini_queue as q
base=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
ev=Path((home/'run.txt').read_text().strip())/'evidence'
r=json.loads((ev.parent/'run.json').read_text())
assert r['task']=='daily-w48-refresh' and r['state']=='failed' and r['hold']
work=ev.parent/'work'
dd=work/'DerivedData'
src=work/'source'
out=home/'verify'
out.mkdir()
before=json.loads((ev/'before.json').read_bytes())
view='CuePhys/Core/Scene/AngleSceneView.swift'
marker='CuePhys/Core/Scene/PocketLeatherMarker.swift'
assert q.working_files(src,q.ROOTS)=={**before,**json.loads((home/'refine/delta.json').read_bytes())}
v=(src/view).read_text()
m=(src/marker).read_text()
start=v.index('            // Static case only.')
end=v.index('        } catch {save(',start)
orig=(ev/'Visual.swift.in').read_text()
short=orig[orig.index('            zero()'):orig.index('            results["foreground"]')]
v=v[:start]+short+(base/'Edge.swift.in').read_text()+v[end:]
for key in ('before','release','loupe'):
    needle='            capture(model,"'+key+'")'
    assert v.count(needle)==1
    v=v.replace(needle,'            results["opaque'+key+'"]=[view.isOpaque,view.metal.isOpaque,view.backgroundColor?.cgColor.alpha==1]\n'+needle)
def rep(t,a,b):
    assert t.count(a)==1,a
    return t.replace(a,b)
t=rep(v,'private final class IdleSignal48:', 'final class IdleSignal48:')
t=rep(t,'        idleSignal48 = signal','''        idleSignal48 = signal
        for case let marker as PocketLeatherMarker in table.closeupPocketNodes {
            marker.idleDisplay48 = signal
        }''')
t=rep(t,'    private func resize38() {','''    private(set) var opaqueAdjustments48 = 0
    private func resize38() {
        if !metal.isOpaque, isOpaque, backgroundColor?.cgColor.alpha == 1,
           let table=scene as? AngleTrainingScene, table.tablePreferencePage == .dailyClearance,
           table.currentCameraMode == .perspective3D {
            metal.isOpaque = true
            opaqueAdjustments48 += 1
        }''')
mm=rep(m,'    let pocketIndex: Int','    weak var idleDisplay48: IdleSignal48?\n    let pocketIndex: Int')
mm=rep(mm,'        if newStyle == .target, confirmsSelection','        idleDisplay48?.send()\n        if newStyle == .target, confirmsSelection')
mm=rep(mm,'    func confirmSelection(delay: TimeInterval = 0) {','''    func confirmSelection(delay: TimeInterval = 0) {
        defer { idleDisplay48?.send() }''')
mm=rep(mm,'    func cancelSelectionFeedback() {','''    func cancelSelectionFeedback() {
        if idleDisplay48 != nil, !selectionPulse.isHidden { idleDisplay48?.send() }''')
(src/view).write_text(t)
(src/marker).write_text(mm)
def diff(a,b,f):return ''.join(difflib.unified_diff(a.splitlines(True),b.splitlines(True),'a/'+f,'b/'+f))
(out/'edge.patch').write_text(diff(v,t,view)+diff(m,mm,marker))
script=(ev/'incremental.py').read_text()
exec(script[script.index('aft=q.working_files'):].replace('com.youbilliards.w47checks','com.youbilliards.w48checks'),globals())
