"""Create a build-only mixed-surface proof using current app inputs. No installation or edits to the checkout."""
import sys,os,subprocess,shutil,json,hashlib,difflib,plistlib
from pathlib import Path
sys.path.insert(0,'scripts')
import mac_mini_queue as q
from patch import load,sub,diff
base=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
run=Path((home/'run.txt').read_text().strip())
assert json.loads((run/'run.json').read_text())['task']=='daily-w49-wake'
assert json.loads((run/'run.json').read_text())['hold']
ev=run/'evidence'
work=run/'work'
dd=work/'DerivedData'
src=work/'source'
out=home/'stage'
out.mkdir()
before=json.loads((ev/'before.json').read_bytes())
prior={**before,**json.loads((home/'early/delta.json').read_text())}
assert q.working_files(src,q.ROOTS)==prior
view='CuePhys/Core/Scene/AngleSceneView.swift'
scene='CuePhys/Core/Scene/AngleTrainingScene.swift'
geom='CuePhys/Core/Geometry/AimCloseupCoords.swift'
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
page='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
marker='CuePhys/Core/Scene/PocketLeatherMarker.swift'
latest=q.working_files(Path.cwd(),q.ROOTS)
(out/'current.json').write_text(json.dumps(latest,sort_keys=True))
# Extract only the uninstrumented E1/F1/W48/W49 classes, not a stale copy of page code.
trial=out/'trial'
for k in [view,vm]:
    t=trial/k
    t.parent.mkdir(exist_ok=True,parents=True)
    shutil.copy2(home.parent/'performance-daily-wave48-20261213/final-inputs'/k,t)
subprocess.run(['/usr/bin/patch','-p1','-f','-i',str(home/'early/candidate.patch')],cwd=trial,check=True)
raw=(trial/view).read_text()
host=raw[raw.index('// SceneKit may post changes'):raw.rindex('#endif')]
host=sub(host,'class Host38:UIView, Projection38 {','''private final class Host38: UIView, LayoutReportingSurface {
    var onLayout: (() -> Void)?
    var onWindowChange: (() -> Void)?''')
host=sub(host,'    let device:MTLDevice? = MTLCreateSystemDefaultDevice()\n    private(set) lazy var core = Draw38(device!)','    let device: MTLDevice?\n    private let core: Draw38')
host=sub(host,'    override init(frame:CGRect) {\n        super.init(frame:frame)','''    init(device: MTLDevice, commands: MTLCommandQueue) {
        self.device = device
        core = Draw38(device, commands: commands)
        super.init(frame: .zero)''')
host=sub(host,'        resetIdle49()\n        resize38()','        resetIdle49()\n        resize38()\n        onWindowChange?()')
host=sub(host,'        super.layoutSubviews()\n        resize38()','        super.layoutSubviews()\n        resize38()\n        onLayout?()')
host=sub(host,'    init(_ d:MTLDevice) {','    init(_ d:MTLDevice, commands: MTLCommandQueue) {')
host=sub(host,'        commands=d.makeCommandQueue()!','        self.commands=commands')
host=sub(host,'final class Draw38:', 'private final class Draw38:')
host=sub(host,'func local38(', 'private func local38(')
host='\n'.join(l for l in host.splitlines() if not any(x in l for x in ('idleDraws48','opaqueAdjustments48','var count: Int { nodes.count','func contains(_ node: SCNNode)')))+'\n'
host=host.replace('retireIdle49(early: false)','retireIdle49()').replace('retireIdle49(early: true)','retireIdle49()').replace('func retireIdle49(early: Bool)','func retireIdle49()')
host=sub(host,'core.issue(metal,serial,CACurrentMediaTime(),target,false,sinceWake)','core.issue(metal)')
a=host.index('    func issue(_ layer:')
b=host.index('    private func attachments',a)
host=host[:a]+'''    func issue(_ layer: CAMetalLayer) {
        queue.async { [self] in
            autoreleasepool { draw(layer) }
        }
    }
'''+host[b:]
a=host.index('    private func draw(_ layer:')
b=host.index('        guard let d=layer.nextDrawable()',a)
host=host[:a]+'''    private func draw(_ layer: CAMetalLayer) {
'''+host[b:]
host=host.replace('func issue38(_ target:Double)','func issue38()').replace('issue38(-1)','issue38()').replace('issue38(0)','issue38()')
rename={'Host38':'DirectTableView','Draw38':'TableDrawQueue','local38':'tableLocalPoint','IdleSignal48':'TableIdleSignal','IdleObservation49':'TableIdleObservation','idleSignal48':'idleSignal','idleBatch49':'idleObservers','bindIdle48':'bindIdleObservers','resetIdle49':'resetObserverOwner','idleDisplay48':'idleDisplaySignal','retireIdle49':'retireIdleObservers','resize38':'updateDrawableSize','issue38':'requestTableDraw','requestFirstAim39':'requestFirstAimFrame','prepareFirstAim49':'prepareFirstAimFrame'}
def clean(t):
    for a,b in rename.items():t=t.replace(a,b)
    return t
original={k:Path(k).read_text() for k in [view,scene,geom,vm,marker]}
changes={}
s=original[view]
s=sub(s,'    static func world(at point: CGPoint, in renderer: SCNView','    @MainActor static func world(at point: CGPoint, in renderer: TableSceneViewport')
s=sub(s,'    func makeUIView(context: Context) -> SCNView {','    func makeUIView(context: Context) -> UIView {')
s=sub(s,'        let scnView = LayoutAwareSceneView()','''        let scnView = TableViewportFactory.make(scene: scene, perspective: cameraMode == .perspective3D,
                                                 color: backgroundColor)''')
for method in ['func updateUIView(_ uiView: SCNView, context: Context) {','static func dismantleUIView(_ uiView: SCNView, coordinator: Coordinator) {']:
    s=sub(s,method,method.replace('uiView: SCNView','surface: UIView')+'\n        guard let uiView = surface as? TableSceneViewport else { preconditionFailure("Unknown table surface") }')
s=''.join(l.replace(': SCNView',': TableSceneViewport') if ': SCNView' in l and not any(x in l for x in ('mergedOverlay','LayoutAwareSceneView:','//')) else l for l in s.splitlines(True))
s=sub(s,'            let displayed = mergedOverlay ?? view','            let displayed: TableSceneViewport = (mergedOverlay as TableSceneViewport?) ?? view')
s=sub(s,'            displayLinkCallbackCount += 1','''            displayLinkCallbackCount += 1
            defer {
                if let direct = scnView as? DirectTableView, direct.isPlaying { direct.requestTableDraw() }
            }''')
s=s+'\n'+load('Viewport')+'\n'+load('Factory')+'\n'+clean(host)
changes[view]=s
changes[scene]=sub(original[scene].replace(': SCNView',': TableSceneViewport'),'    func lockCueBallScreenAnchor(', '    @MainActor func lockCueBallScreenAnchor(')
changes[geom]=original[geom].replace(': SCNView',': TableSceneViewport')
changes[vm]=sub(original[vm],'        nudgeFreeAim(byDegrees: delta, tableAimCamera: rig)','''        let direct = scene.closeupViewport as? DirectTableView
        direct?.prepareFirstAimFrame(scene)
        nudgeFreeAim(byDegrees: delta, tableAimCamera: rig)
        direct?.requestFirstAimFrame(scene)''')
changes[view]=sub(changes[view],'private final class DirectTableView:', 'final class DirectTableView:')
assert latest[marker]==before[marker]
changes[marker]=clean((src/marker).read_text())
assert all('DailyReplay47' not in v and 'Receipts49' not in v for v in changes.values())
assert 'allowsClothTapWhileAiming' in s and 'allowsClothTapWhileAiming' in Path(page).read_text()
# Restore all current source paths in this copy except the isolated signing and URL identities.
keep={'CuePhys.xcodeproj/project.pbxproj','CuePhys/Resources/Info.plist'}
app=lambda k:k.startswith(('CuePhys/','CuePhys.xcodeproj/','Packages/'))
assert {k for k in prior if app(k)}=={k for k in latest if app(k)}
for k in latest:
    if app(k) and latest[k]!=prior[k] and k not in keep:
        (src/k).write_bytes(Path(k).read_bytes())
for k in changes:
    assert (src/k).read_text()==original[k]
    (src/k).write_text(changes[k])
(out/'candidate.patch').write_text(''.join(diff(original[k],t,k) for k,t in changes.items()))
files=q.working_files(src,q.ROOTS)
assert all(files[k]==latest[k] for k in latest if app(k) and k not in keep and k not in changes)
exec((ev/'build.inc').read_text(),globals())
