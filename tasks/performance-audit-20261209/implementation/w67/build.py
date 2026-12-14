"""Native only. W65 contributes the shot driver and read-only data extraction, no direct path."""
from pathlib import Path
import os,sys,shutil,json,subprocess,plistlib,hashlib,difflib
sys.path.insert(0,'scripts')
import mac_mini_queue as q
root=Path.cwd()
h=Path(__file__).resolve().parent
out=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
src=work/'source'
def save(f,r):f.write_text(json.dumps(r,indent=1,sort_keys=True)+'\n')
bid='com.youbilliards.w67native'
assert not (out/'run.txt').exists()
(out/'run.txt').write_text(str(ev.parent)+'\n')
now=q.working_files(root,q.ROOTS)
save(ev/'before.json',now)
for k,row in now.items():
    p=src/k
    p.parent.mkdir(parents=True,exist_ok=True)
    q.copy_file(root/k,p)
    p.chmod(0o755 if row['executable']else 0o644)
for f in (h/'build.py',h/'Native67.swift.in',h.parent/'w65/shot.swift.in'):
    shutil.copy2(f,ev/f.name)
s='CuePhys/Core/Scene/AngleSceneView.swift'
v='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
def replace(t,key,val):
    assert t.count(key)==1,key
    return t.replace(key,val)
def after(f,key,val):
    p=src/f
    p.write_text(replace(p.read_text(),key,key+'\n'+val))
after(s,'private final class LayoutAwareSceneView: SCNView {','    override class var layerClass:AnyClass {NativeLayer66.self}')
for name in ('will','did'):
    after(s,'    func renderer(_ renderer: SCNSceneRenderer, '+name+'RenderScene scene: SCNScene, atTime time: TimeInterval) {','        Frames66.shared.observe(renderer,"'+name+'")')
after(vm,'private func launchBalls(solved: SolvedShot, recorder: TrajectoryRecorder) {','        Native66.shared.mark("contact")')
after(vm,'private func finishStrike() {','        Native66.shared.mark("stop")')
after(vm,'        onShotWillStart?()\n        let generation = UUID()','        Native66.shared.mark("strike")')
after(vm,'turnPace: P01CameraMotion.TurnPace? = nil) -> Bool {','        Native66.shared.mark(view == .thirdPerson ? "toThird":"toFirst")')
p=src/v
key='            applyPagePreferences()\n            if isShotSimulation'
p.write_text(replace(p.read_text(),key,'''            if isDailyClearance && !Native66.shared.started && ProcessInfo.processInfo.arguments.contains("-native66") {
                Native66.shared.started=true
                Task { @MainActor in await Native66.shared.run(vm,dailyController) {toggleDailyCamera()} }
            }
'''+key))
helpers='\n'.join(row[1:] for row in (h.parent/'w62/joint.patch').read_text().splitlines() if row.startswith('+'))
def piece(a,b):return helpers[helpers.index(a):helpers.index(b,helpers.index(a))]
helpers=piece('    private func vector(_ v:SCNVector3)','    // This fixture measures equivalence')+piece('    private func pause(_ ms:UInt64)','    private func move(_ model:')
shot=(ev/'shot.swift.in').read_text()
shot=replace(shot,'let arm=proc.arguments.contains("-bounded65") ? 2:1','let arm=66')
shot=shot.replace('v.activeDirectTable === direct','model.scene.closeupViewport === v')
shot=replace(shot,'            row["pending"]=direct.counts65','            row["rate"]=v.preferredFramesPerSecond')
shot=replace(shot,'        if let stick=model.scene.cueStick?.rootNode {probes.append(stick)}','''        guard probes.count==16, let stick=model.scene.cueStick?.rootNode, !stick.childNodes.isEmpty else {save("missing nodes");return}
        probes.append(stick)
        probes.append(contentsOf:stick.childNodes)
        meta["children"]=stick.childNodes.map { $0.name ?? "" }
        meta["initial"]=probes.map {bits51($0.presentation)}
        meta["lights"]=model.scene.recipeLightNodes.map { n -> [String:Any] in
            ["name":n.name ?? "", "kind":n.light?.type.rawValue ?? "", "intensity":n.light?.intensity ?? 0,
             "shadow":n.light?.castsShadow ?? false, "hidden":n.isHidden]
        }
        meta["lightState"]=String(describing:model.scene.safeClothSupportState)
        meta["cameraFOV"]=model.scene.cameraNode.camera?.fieldOfView ?? 0''')
shot=replace(shot,'        direct.calls65.removeAll()','')
shot=replace(shot,'        frames.tag(arm)','')
shot=replace(shot,'        frames.tag(0)','        meta["final"]=probes.map {bits51($0.presentation)}')
shot=replace(shot,'        meta["calls"]=direct.calls65','')
assert 'direct.' not in shot
shot=replace(shot,'        save("prepared")', """        save("prepared")
        let signal=folder.appendingPathComponent("record67.go")
        for _ in 0..<1200 {
            if FileManager.default.fileExists(atPath:signal.path) {break}
            if !permitted65() {save("lost foreground");return}
            await pause(50)
        }
        guard FileManager.default.fileExists(atPath:signal.path), permitted65(), !proc.isLowPowerModeEnabled else {save("not armed");return}
        await pause(350)
        guard permitted65() else {save("interrupted");return}
        sample65("start67")""")
body=(ev/'Native67.swift.in').read_text().replace('__HELPERS__',helpers).replace('__SHOT__',shot)
storage=(h.parent/'w63/Endurance.swift.in').read_text()
body+='\n'+storage[storage.index('private final class Storage63:'):]+'    }\n}\n'
with (src/s).open('a') as f:f.write('\n#if DEBUG\n'+body+'\n#endif\n')
subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',src/s],check=True)
fixed={'target':[s,v,vm]}
patch=[]
for rel in fixed['target']:
    text=(src/rel).read_text()
    assert 'TableDrawQueue' not in text and 'DirectTableView' not in text
    patch.extend(difflib.unified_diff((root/rel).read_text().splitlines(True),text.splitlines(True),'a/'+rel,'b/'+rel))
(ev/'probe.patch').write_text(''.join(patch))
a=Path('output/performance-daily-wave65-20261214/rack/device/A/args.json')
args=json.loads(a.read_bytes())
assert args[-2:]==['-daily.directRenderingTrial','-manual63']
save(ev/'args.json',args[:-2]+['-native66'])
local=(h.parent/'w55/device.py').read_text()
tool=local[local.index('    proj=src/'):local.index('def run(which):')].replace('球迹 W55 对照','球迹 W67 原生')
exec('if True:\n'+tool)
verify(work/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app')
