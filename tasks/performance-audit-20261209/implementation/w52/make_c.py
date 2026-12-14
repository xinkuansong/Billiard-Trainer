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
for f in (Path(__file__),base/'route.py',base/'handoff.py',base/'equal.py',base.parent/'w51/Follow.swift.in'):shutil.copy2(f,ev/f.name)
for k in ('args.json','build.inc','clean.json','integration.patch','before.json'):
    assert q.digest(prior/k)==json.loads((prior.parent/'run.json').read_text())['evidence_sha256'][k]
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
subprocess.run(['/usr/bin/patch','-p1','-f','-i',str(prior/'integration.patch')],cwd=src,check=True)
assert q.working_files(src,q.ROOTS)=={**before,**json.loads((prior/'clean.json').read_bytes())}
proj='CuePhys.xcodeproj/project.pbxproj'
plist='CuePhys/Resources/Info.plist'
files=[view,page,proj,plist]
original={k:(src/k).read_text() for k in files}
from route import route,counting
m=(src/vm).read_text()
r=route(m)
(ev/'route.patch').write_text(''.join(diff(m,r,vm)))
from handoff import handoff
v0=original[view]
original[view],r1=handoff(v0,r)
(ev/'handoff.patch').write_text(''.join(diff(v0,original[view],view))+''.join(diff(r,r1,vm)))
from equal import equal,measures
r=equal(r1)
(ev/'equal.patch').write_text(''.join(diff(r1,r,vm)))
original[vm]=r
files.append(vm)
(src/vm).write_text(measures(counting(r)))
probe=(ev/'Follow.swift.in').read_text()
probe=sub(probe,'let before=reading(model)','let counts52=model.counts52;let before=reading(model)')
probe=sub(probe,'"solved":valid','"routedAfter":model.counts52,"routedBefore":counts52,"solved":valid')
v=original[view]
key='        context.coordinator.scnView = scnView'
v=sub(v,key,key+'\n        if isDailyViewport { Follow51.shared.bridge = context.coordinator }')
for label,phase in [('willRenderScene','will'),('didRenderScene','did')]:
    key='    func renderer(_ renderer: SCNSceneRenderer, '+label+' scene: SCNScene, atTime time: TimeInterval) {'
    v=sub(v,key,key+'\n        FollowFrames51.shared.observe(renderer,"'+phase+'")')
key='private final class LayoutAwareSceneView: SCNView {'
v=sub(v,key,key+'\n    override class var layerClass:AnyClass {FollowLayer51.self}')
v=sub(v,'override class var layerClass:AnyClass { CAMetalLayer.self }','override class var layerClass:AnyClass { FollowLayer51.self }')
v=sub(v,'''        guard token.current else { return }
        if let wake {''','''        let trial = Handoff51.shared.onEncoded(cmd,d)
        guard token.current else {
            if trial=="encoded" {Handoff51.shared.stamp("discarded")}
            return
        }
        if let wake {''')
v=sub(v,'        cmd.present(d)\n        cmd.commit()','''        cmd.present(d)
        cmd.commit()
        if trial=="submitted" {Handoff51.shared.stamp("submitted")}''')
prefix=(base.parent/'w47/Replay.swift').read_text().split('@MainActor final class DailyReplay47')[0]
v+='\n'+prefix+probe+'\n#endif\n'
(src/view).write_text(v)
p=original[page]
key='            applyPagePreferences()\n            if isShotSimulation'
p=sub(p,key,'''            if isDailyClearance && !Follow51.shared.started {
                Follow51.shared.started = true
                Task { @MainActor in await Follow51.shared.run(vm) { toggleDailyCamera() } }
            }
'''+key)
(src/page).write_text(p)
def edit(k,a,b,n):
    f=src/k
    f.write_text(sub(f.read_text(),a,b,n))
edit(proj,'PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys','PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.w52cchecks',8)
edit(proj,'CODE_SIGN_ENTITLEMENTS = "$(CUEPHYS_ENTITLEMENTS)";','CODE_SIGN_ENTITLEMENTS = "";',2)
edit(plist,'$(WECHAT_APP_ID)','w52cchecks',2)
edit(plist,'<key>CFBundleDisplayName</key>\n\t<string>CuePhys</string>','<key>CFBundleDisplayName</key>\n\t<string>球迹 W52C 通知</string>',1)
(ev/'measurement.patch').write_text(''.join(diff(original[f],(src/f).read_text(),f) for f in files))
shutil.copy2(prior/'args.json',ev/'args.json')
(ev/'build.inc').write_text((prior/'build.inc').read_text().replace('w50checks','w52cchecks'))
dd=work/'DerivedData'
out=home
exec((ev/'build.inc').read_text(),globals())
