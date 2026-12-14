"""Probe only W50 segment 2 release and a controlled outstanding drawable across reattachment."""
import json,sys,os,subprocess,shutil,plistlib
from pathlib import Path
sys.path.insert(0,'scripts')
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
import mac_mini_queue as q
from patch import base,view,vm,page,diff,sub
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
prior=Path(sys.argv[3]).resolve()
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
src=work/'source'
assert not (home/'run.txt').exists()
(home/'run.txt').write_text(str(ev.parent)+'\n')
for f in (Path(__file__),base/'boundary/Boundary.swift.in'): shutil.copy2(f,ev/f.name)
for k in ('args.json','build.inc','clean.json','integration.patch','before.json'):
    assert q.digest(prior/k)==json.loads((prior.parent/'run.json').read_text())['evidence_sha256'][k]
before=q.working_files(Path.cwd(),q.ROOTS)
prev=json.loads((prior/'before.json').read_bytes())
def app(d):return {k:v for k,v in d.items() if k.startswith(('CuePhys/','CuePhys.xcodeproj/','Packages/'))}
# Use only the original input files. Never overlay unreviewed changes in the renderer.
assert set(app(before))==set(app(prev))
drift=[k for k,v in app(before).items() if prev[k]!=v]
assert not drift,drift
(ev/'before.json').write_text(json.dumps(before,sort_keys=True))
for rel,row in before.items():
    f=src/rel
    f.parent.mkdir(parents=True,exist_ok=True)
    q.copy_file(Path(rel),f)
    f.chmod(0o755 if row['executable'] else 0o644)
subprocess.run(['/usr/bin/patch','-p1','-f','-i',str(prior/'integration.patch')],cwd=src,check=True)
assert q.working_files(src,q.ROOTS)=={**before,**json.loads((prior/'clean.json').read_bytes())}
proj='CuePhys.xcodeproj/project.pbxproj'
plist='CuePhys/Resources/Info.plist'
files=[view,vm,page,proj,plist]
original={k:(src/k).read_text() for k in files}
v=original[view]
key='        context.coordinator.scnView = scnView'
v=sub(v,key,key+'\n        if isDailyViewport { Release50.shared.bridge = context.coordinator }')
key='    func renderer(_ renderer: SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) {'
v=sub(v,key,key+'\n        Boundary50.shared.rendered(renderer)')
key='''        guard token.current else { return }
        guard let (ms, depth) = attachments(d.texture),'''
v=sub(v,key,'''        let stopped = Boundary50.shared.pauseAfterDrawable()
        guard token.current else {
            if stopped { Boundary50.shared.mark("discard") }
            return
        }
        if stopped { Boundary50.shared.mark("staleEntered") }
        guard let (ms, depth) = attachments(d.texture),''')
prefix=(base.parent/'w47/Replay.swift').read_text().split('@MainActor final class DailyReplay47')[0]
v+='\n'+prefix+(base/'boundary/Boundary.swift.in').read_text()+'\n#endif\n'
(src/view).write_text(v)
p=original[page]
key='            applyPagePreferences()\n            if isShotSimulation'
p=sub(p,key,'''            if isDailyClearance && !Release50.shared.started {
                Release50.shared.started = true
                Task { @MainActor in await Release50.shared.run(vm) { toggleDailyCamera() } }
            }
'''+key)
(src/page).write_text(p)
m=original[vm]
for sig,tag in [('func setAimTableDragging(_ active: Bool) {','drag'),('private func drawFreeAimPreviewLine(preservingObservation: Bool = true) {','preview'),('func applySolvedShot(_ solved:SolvedShot,bankCatalog:[BankEngineSolution]=[],bankIndex:Int=0) {','result'),('private func requestLiveTrajectoryPreview(preservingObservation: Bool) {','live')]:
    m=sub(m,sig,sig+'\n        Release50.shared.note(self,"'+tag+'In")\n        defer { Release50.shared.note(self,"'+tag+'Out") }')
(src/vm).write_text(m)
def edit(k,a,b,n):
    f=src/k
    f.write_text(sub(f.read_text(),a,b,n))
edit(proj,'PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys','PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.w50checks',8)
edit(proj,'CODE_SIGN_ENTITLEMENTS = "$(CUEPHYS_ENTITLEMENTS)";','CODE_SIGN_ENTITLEMENTS = "";',2)
edit(plist,'$(WECHAT_APP_ID)','w50checks',2)
edit(plist,'<key>CFBundleDisplayName</key>\n\t<string>CuePhys</string>','<key>CFBundleDisplayName</key>\n\t<string>球迹 W50 接入</string>',1)
(ev/'measurement.patch').write_text(''.join(diff(original[f],(src/f).read_text(),f) for f in files))
for k in ('args.json','build.inc'):shutil.copy2(prior/k,ev/k)
dd=work/'DerivedData'
out=home
exec((ev/'build.inc').read_text(),globals())
