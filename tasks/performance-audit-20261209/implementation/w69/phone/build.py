"""Use the archived W69 patch verbatim, then adapt the diagnostic host in the managed copy only."""
import sys,os,hashlib,subprocess,json,shutil,plistlib,difflib
from pathlib import Path
if not __debug__:raise RuntimeError('assertions required')
root=Path.cwd()
h=Path(__file__).resolve().parent
impl=h.parents[1]
sys.path[:0]=['scripts',str(impl/'w76/observed')]
from restore import resolve
import mac_mini_queue as q
read=lambda p:json.loads(p.read_bytes())
def save(p,x):p.write_text(json.dumps(x,ensure_ascii=False,indent=1,sort_keys=True)+'\n')
a=root/'output/local-test-runs/e1774848183d4b3a94920534678d6ca4'
old=a/'evidence'
for k in ['probe.patch','before.json','delta.json','args.json','frozen.json']:
    assert q.digest(old/k)==read(a/'run.json')['evidence_sha256'][k]
f=read(old/'frozen.json')
assert f['overlaySHA']==q.digest(old/'probe.patch') and f['N'].startswith('8c41d791') and f['B'].startswith('029ad2fb')
assert all(q.digest(root/k)==v for k,v in read(h/'identity.json').items())
now=read(root/'output/local-test-runs/67bd817f619d433c9db97b7d20332e1e/evidence/before.json')
ref=read(old/'before.json')
assert now.keys()==ref.keys() and [k for k in now if now[k]!=ref[k]]==['CuePhysUITests/CueLanguageUITests.swift']
repl,raw,drift=resolve(root,now)
bid='com.youbilliards.w69native'
out,uid=Path(sys.argv[1]).resolve(),sys.argv[2]
assert out==root/'output/performance-w69-phone-20261214' and not(out/'run.txt').exists()
assert read(out/'preflight.json')['device']==uid
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
src=work/'source'
assert work.parent==ev.parent and work.name=='work' and ev.name=='evidence'
assert shutil.disk_usage(out).free>=9*1024**3
(out/'run.txt').write_text(str(ev.parent)+'\n')
save(ev/'exactSources.json',repl);save(ev/'before.json',now);save(ev/'drift.json',drift)
for k,row in now.items():
    z=src/k
    z.parent.mkdir(parents=True,exist_ok=True)
    if k in raw:z.write_bytes(raw[k])
    else:q.copy_file(root/repl.get(k,k),z)
    z.chmod(0o755 if row['executable']else 0o644)
assert q.working_files(src,q.ROOTS)==now
for p in [*h.iterdir(),impl/'w76/observed/restore.py',old/'probe.patch',old/'args.json',old/'frozen.json']:
    if p.is_file():shutil.copyfile(p,ev/p.name)
shutil.copyfile(impl/'w55/device.py',ev/'base55.py')
subprocess.run(['patch','-s','-p1','-f','-F','0','-i',str(ev/'probe.patch')],cwd=src,check=True)
expected={k:v['sha256'] for k,v in read(old/'delta.json').items()if k.endswith('.swift')}
assert len(expected)==4 and all(q.digest(src/k)==v for k,v in expected.items())
edits={}
def put(k,t):
    p=src/k
    initial=p.read_text()
    assert t!=initial
    edits[k]=list(difflib.unified_diff(initial.splitlines(True),t.splitlines(True),'a/'+k,'b/'+k))
    p.write_text(t)
def one(t,x,y):
    assert t.count(x)==1,x
    return t.replace(x,y)
light='CuePhys/Core/Scene/MobileReferenceLighting.swift'
scene='CuePhys/Core/Scene/AngleSceneView.swift'
page='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
helper="""
#if DEBUG
enum Phone69 {
    static let manual = Bundle.main.bundleIdentifier == "com.youbilliards.w69native"
        && !ProcessInfo.processInfo.arguments.contains("-native66")
    static let args = ProcessInfo.processInfo.arguments + (manual ? [
        "-deeplink.dailyClearance","-dailyClearance.resetState","-dailyClearance.fixture=recommendationFullTable",
        "-dailyClearance.fixtureSettled","-v50.inMemoryStore","-v53.authenticatedProfileFixture",
        "-freeLayout.ephemeral"] : [])
}
#endif
"""
put(light,one((src/light).read_text(),'    static var arm:String? {','    static var arm:String? {\n        if Phone69.manual {return "B"}')+helper)
for k in ['CuePhys/App/RootView.swift','CuePhys/App/CuePhysApp.swift','CuePhys/Features/PositionPlay/ViewModels/DailyClearanceController.swift',
          'CuePhys/Data/Services/AuthState.swift','CuePhys/Data/Services/AccountDataCoordinator.swift',
          'CuePhys/Data/Services/APIClient.swift','CuePhys/Data/Services/ControlLayoutStore.swift',
          'CuePhys/Core/Training/TrainingQuotaLedger.swift','CuePhys/Core/Training/TrainingCheckpointStore.swift']:
    put(k,(src/k).read_text().replace('ProcessInfo.processInfo.arguments','Phone69.args'))
put(page,one((src/page).read_text(),'!Native66.shared.started && ProcessInfo.processInfo.arguments.contains("-native66")',
             '!Native66.shared.started && (Phone69.manual || ProcessInfo.processInfo.arguments.contains("-native66"))'))
t=(src/scene).read_text()
t=one(t,'guard liveKeys64().count==16, daily.phase == .playing, permitted65()','guard liveKeys64().count==16, daily.phase == .playing, (Phone69.manual || permitted65())')
t=one(t,'        sample65("ready")','''        sample65("ready")
        meta["selectedFPS"]=UserPreferences.shared.renderFrameRate.rawValue
        meta["hdr"]=model.scene.cameraNode.camera?.wantsHDR ?? false
        meta["scale"]=v.contentScaleFactor
        meta["bounds"]=[v.bounds.width,v.bounds.height]
        if Phone69.manual {
            let identity=surface69(model.scene,"ready69")
            save(identity ? "manualR21":"manualStock")
            return
        }''')
i=t.index('        guard currentBoard==originalBoard,bits51(model.scene.cameraNode)==[')
j=t.index('              choice=="_1"',i)
t=t[:i]+'''        guard currentBoard==originalBoard, bits51(model.scene.cameraNode).count==16,
'''+t[j:]
t=one(t,'layer.drawableSize==CGSize(width:1640,height:2360)','''UIDevice.current.userInterfaceIdiom == .phone, v.bounds.height > v.bounds.width,
              v.bounds.width > 0, abs(layer.drawableSize.width - v.bounds.width * v.contentScaleFactor) <= 1,
              abs(layer.drawableSize.height - v.bounds.height * v.contentScaleFactor) <= 1''')
t=one(t,'v.window?.screen.maximumFramesPerSecond==60','(v.window?.screen.maximumFramesPerSecond ?? 0) >= 60, UserPreferences.shared.renderFrameRate.rawValue==60, UIDevice.current.batteryLevel > 0.2')
# Permit stock A on its own native hardware path. Never treat a different SHA as a W69 pair.
t=one(t,'let arm=Surface69.arm,Surface69.sha(shader)==(arm=="B" ? Surface69.alternate:Surface69.original)','let arm=Surface69.arm, (arm=="A" || Surface69.sha(shader)==Surface69.alternate)')
put(scene,t)
(ev/'phone.patch').write_text(''.join(''.join(lines) for lines in edits.values()))
fixed=dict(target={k:q.digest(src/k) for k in set(expected)|set(edits)})
save(ev/'target.json',fixed)
local=(ev/'base55.py').read_text()
tool=local[local.index('    proj=src/'):local.index('def run(which):')].replace('球迹 W55 对照','球迹满桌')
exec('if True:\n'+tool)
assert 'CueLanguageUITests.swift' not in (ev/'build.log').read_text()
verify(work/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app')
