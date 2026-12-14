"""Build only from a private, hashed copy. Use inside scripts/local_test_lifecycle.py."""
from pathlib import Path
import json, os, sys, subprocess, time, shutil

sys.path.insert(0,'scripts')
import mac_mini_queue as q

base=Path(__file__).resolve().parent
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
src=work/'source'
uid=sys.argv[1]
bid='com.youbilliards.lampmotion1212'
print(ev,flush=True)
(base/'run.txt').write_text(str(ev.parent)+'\n')
before=q.working_files(Path.cwd(),q.ROOTS)
for rel,row in before.items():
    target=src/rel
    target.parent.mkdir(parents=True,exist_ok=True)
    q.copy_file(Path(rel),target)
    target.chmod(0o755 if row['executable'] else 0o644)
assert q.working_files(src,q.ROOTS)==before
(ev/'before.json').write_text(json.dumps(before,sort_keys=True))
def patch(rel,needle,new,n=1):
    path=src/rel
    original=path.read_text()
    assert original.count(needle)==n,(rel,needle,original.count(needle))
    path.write_text(original.replace(needle,new))
proj='CuePhys.xcodeproj/project.pbxproj'
patch(proj,'PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys','PRODUCT_BUNDLE_IDENTIFIER = '+bid,8)
patch(proj,'CODE_SIGN_ENTITLEMENTS = "$(CUEPHYS_ENTITLEMENTS)";','CODE_SIGN_ENTITLEMENTS = "";',2)
plist='CuePhys/Resources/Info.plist'
patch(plist,'$(WECHAT_APP_ID)','lampmotion1212',2)
patch(plist,'<key>CFBundleDisplayName</key>\n\t<string>CuePhys</string>','<key>CFBundleDisplayName</key>\n\t<string>球迹输入诊断</string>')
scene='CuePhys/Core/Scene/AngleTrainingScene.swift'
ref='CuePhys/Core/Scene/MobileReferenceLighting.swift'
switch='ProcessInfo.processInfo.arguments.contains("-oldRig")'
patch(scene,'} else if !(mobileRendering && MobileReferenceLighting.requested) {','} else if '+switch+' || !(mobileRendering && MobileReferenceLighting.requested) {')
patch(ref,'        scene.removeRecipeLights()', '''        if '''+switch+''' {
            scene.rootNode.enumerateChildNodes { node,_ in
                if node.light != nil { node.light?.intensity=0 }
            }
        } else {scene.removeRecipeLights()}''')
patch(ref,'if scene.recipeLightNodes.count == panels.count,','if '+switch+' && scene.rootNode.childNode(withName: "S267AreaPanel", recursively:false) != nil {return}\n        if scene.recipeLightNodes.count == panels.count,')
page='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
key='            applyPagePreferences()\n            if isShotSimulation'
patch(page,key,'''            if isDailyClearance {
                DispatchQueue.main.asyncAfter(deadline:.now()+3.5) {
                    if !is3D {toggleDailyCamera()}
                    LampMotion.shared.enter(vm)
                }
            }
'''+key)
view='CuePhys/Core/Scene/AngleSceneView.swift'
key='        let scnView = LayoutAwareSceneView()'
patch(view,key,key+'\n        scnView.wakeCoordinator=context.coordinator')
key='private final class LayoutAwareSceneView: SCNView {'
patch(view,key,key+'\n    weak var wakeCoordinator: AngleSceneView.Coordinator?')
key='        private func updateFramePacing() {'
patch(view,key,'        var paused33:Bool {displayLink?.isPaused ?? false}\n'+key)
key='        (scene as? AngleTrainingScene)?.frameReceipt.willRender()'
patch(view,key,key+'\n        LampMotion.shared.will(renderer, scene)')
vm="CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift"
rig="CuePhys/Core/Scene/CameraRig.swift"
close="CuePhys/Core/Geometry/AimCloseupCoords.swift"
pristine={f:(src/f).read_text() for f in (view,vm,rig,scene,close)}
def probe():
    for rel,s in pristine.items():(src/rel).write_text(s)
    exec(compile((base/'probe.py').read_text(),'probe.py','exec'),globals())
    (src/view).write_text((src/view).read_text()+(base/'LampMotion.swift').read_text())

for i in range(4):
    probe()
    after=q.working_files(src,q.ROOTS)
    changed={k:v for k,v in after.items() if before[k]!=v}
    assert set(changed)=={proj,plist,page,scene,view,ref,rig,vm,close} and after.keys()==before.keys()
    (ev/f'identity{i}.json').write_text(json.dumps(dict(base=q.digest(ev/'before.json'),changes=changed,inputs=len(before)),indent=2))
    for f in ['LampMotion.swift','run.py','args.json','probe.py','setup.py','Surface.swift','projection.swift']:
        shutil.copyfile(base/f,ev/f)
    cmd=['make','-f',str(Path('scripts/Makefile').resolve()),'_test','PROJECT_FLAG=-project '+str(src/'CuePhys.xcodeproj'),'SCHEME=CuePhys','BUILD_DIR='+str(work/'build'),'DERIVED_DATA='+str(work/'DerivedData'),'TEST_DESTINATION=generic/platform=iOS','TEST_CODE_COVERAGE=NO','TEST_ACTION=build','TEST_BUILD_SETTINGS=-jobs 7 ARCHS=arm64 CODE_SIGN_STYLE=Automatic','TEST_LOG='+str(ev/f'build{i}.log'),'TEST_JUNIT='+str(ev/f'build{i}.xml')]
    (ev/f'cmd{i}.json').write_text(json.dumps(cmd))
    parse=subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',*[str(src/k) for k in pristine]])
    print('build',i,flush=True)
    with (ev/f'make{i}.log').open('w') as log:
        code=parse.returncode or subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT).returncode
    print('build result',code,flush=True)
    if not code:
        for _ in range(300):
            if (base/'device.py').exists():break
            time.sleep(1)
        shutil.copyfile(base/'device.py',ev/'device.py')
        raise SystemExit(subprocess.call([sys.executable,str(ev/'device.py'),uid,bid]))
    for _ in range(300):
        if (ev/'rebuild').exists():
            (ev/'rebuild').unlink()
            break
        time.sleep(1)
    else:break
raise SystemExit(1)
