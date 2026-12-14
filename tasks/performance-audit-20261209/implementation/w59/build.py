"""Build an instrumented copy of the current SCNView path. Neither E1 nor experimental presentation is linked."""
from pathlib import Path
import os,sys,difflib,json,subprocess,shutil
sys.path.insert(0,'scripts')
import mac_mini_queue as q
h=Path(__file__).resolve().parent
l=h.parent/'w51'
root=Path.cwd()
dest=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
src=work/'source'
if (dest/'run.txt').exists():assert (dest/'run.txt').read_text().strip()==str(ev.parent)
else:(dest/'run.txt').write_text(str(ev.parent)+'\n')
before=q.working_files(root,q.ROOTS)
if (ev/'before.json').exists():assert before==json.loads((ev/'before.json').read_bytes())
else:(ev/'before.json').write_text(json.dumps(before,sort_keys=True))
s='CuePhys/Core/Scene/AngleSceneView.swift'
v='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
ball='CuePhys/Core/Components/PoolBallFace.swift'
proj='CuePhys.xcodeproj/project.pbxproj'
info='CuePhys/Resources/Info.plist'
ui='CuePhysUITests/V52DailyClearanceUITests.swift'
for rel,row in before.items():
    p=src/rel
    p.parent.mkdir(exist_ok=True,parents=True)
    if not p.exists():q.copy_file(root/rel,p)
    elif rel in (s,v,vm,ball,proj,info,ui):shutil.copyfile(root/rel,p)
    p.chmod(0o755 if row['executable'] else 0o644)
for f in (h/'build.py',h/'Native.swift.in',l/'Touches.swift.in',l/'Follow.swift.in',l/'Gesture.swift.in',h.parent/'w58/native-candidate.patch'):shutil.copy2(f,ev/f.name)
subprocess.run(['patch','-p1','-f','-s','-i',str(ev/'native-candidate.patch')],cwd=src,check=True)
(ev/'candidate.json').write_text(json.dumps({f:q.digest(src/f) for f in (v,ball)},indent=1))
def change(f,a,b,n=1):
    p=src/f
    t=p.read_text()
    assert t.count(a)==n,(f,a,t.count(a))
    p.write_text(t.replace(a,b))
def after(f,a,b):change(f,a,a+'\n'+b)
bid='com.youbilliards.w59checks'
change(proj,'PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys','PRODUCT_BUNDLE_IDENTIFIER = '+bid,8)
change(proj,'CODE_SIGN_ENTITLEMENTS = "$(CUEPHYS_ENTITLEMENTS)";','CODE_SIGN_ENTITLEMENTS = "";',2)
change(info,'<key>CFBundleDisplayName</key>\n\t<string>CuePhys</string>','<key>CFBundleDisplayName</key>\n\t<string>球迹 W59 显示</string>')
change(info,'$(WECHAT_APP_ID)','w59checks',2)
change(v,'cachesHighlight: isDailyClearance && is3D','cachesHighlight: Follow51.cached && isDailyClearance && is3D')
change(v,'            applyPagePreferences()\n            if isShotSimulation','''            if isDailyClearance && !Follow51.shared.started {
                Follow51.shared.enter()
                Task { @MainActor in await Follow51.shared.run(vm) { toggleDailyCamera() } }
            }
            applyPagePreferences()
            if isShotSimulation''')
for creating,a in [(True,'func makeUIViewController(context: Context) -> UIHostingController<PoolBallHighlight> {'),(False,'func updateUIViewController(_ host: UIHostingController<PoolBallHighlight>,context: Context) {')]:
    after(ball,a,'        let start=CACurrentMediaTime()\n        defer { Follow51.shared.observed('+str(creating).lower()+',start,diameter,context.environment.displayScale) }')
after(ball,'private struct CachedBallHighlight: UIViewControllerRepresentable {','    static func dismantleUIViewController(_ host: UIHostingController<PoolBallHighlight>, coordinator: ()) { Follow51.shared.removed += 1 }')
after(s,'        context.coordinator.scnView = scnView','        Follow51.shared.bridge = context.coordinator')
after(s,'private final class LayoutAwareSceneView: SCNView {','    override class var layerClass:AnyClass {FollowLayer51.self}')
for name in ('will','did'):
    after(s,'    func renderer(_ renderer: SCNSceneRenderer, '+name+'RenderScene scene: SCNScene, atTime time: TimeInterval) {','        FollowFrames51.shared.observe(renderer,"'+name+'")')
after(s,'        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {','            Follow51.shared.pan(gesture)')
after(s,'            panTouchOrigin = origin','            Follow51.shared.touched(touch)')
after(vm,'        nudgeFreeAim(byDegrees: delta, tableAimCamera: rig)','        Follow51.shared.accepted(self,delta:delta)')
swift=(l/'Follow.swift.in').read_text().split('    private func move(')[0].replace('w51checks','w59checks')
swift=swift.replace('        meta["frames"]=frames.snapshot()','''        meta["memorySave"]=footprint()
        meta["created"]=creation
        meta["updated"]=updates
        meta["removed"]=removed
        meta["frames"]=frames.snapshot().filter{$0["n"] as? Int == 1}
        meta["prep"]=frames.snapshot().filter{$0["n"] as? Int == 9}''')
swift+=(h/'Native.swift.in').read_text()+(l/'Touches.swift.in').read_text()+'}\n'
with (src/s).open('a')as f:f.write('\n'+swift)
args=json.loads((root/'output/performance-daily-wave54-20261213/core/gesture/args.json').read_bytes())
args.remove('-daily.directRenderingTrial')
assert args[-1]=='-w51Gesture' and {'-v50.inMemoryStore','-v53.authenticatedProfileFixture','-freeLayout.ephemeral'}<=set(args)
(ev/'args.json').write_text(json.dumps(args))
gesture=(l/'Gesture.swift.in').read_text().split('            if mode=="direct" {')[0]
gesture=gesture.replace('w51checks','w59checks').replace('["native","direct"]','["native"]')
gesture=gesture[:gesture.index('            app.launchArguments')] + '''            print("W59 wait traced app")
            guard app.wait(for:.runningForeground,timeout:75) else { XCTFail("App missing"); return }
''' + gesture[gesture.index('            let first='):]
gesture=gesture.replace('sleep(4)\n            let frame','sleep(6)\n            let frame')+'''            app.terminate()
        }
    }
}
'''
with (src/ui).open('a')as f:f.write('\n'+gesture)
current=q.working_files(src,q.ROOTS)
diff=[k for k in sorted(set(before)|set(current)) if current.get(k)!=before.get(k)]
assert set(diff)=={s,v,vm,ball,proj,info,ui},diff
(ev/'diagnostic.patch').write_text(''.join(''.join(difflib.unified_diff((root/k).read_text().splitlines(True),(src/k).read_text().splitlines(True),'a/'+k,'b/'+k))for k in diff))
(ev/'delta.json').write_text(json.dumps({k:current[k]for k in diff},indent=1))
subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',s,v,vm,ball,ui],cwd=src,check=True)
cmd=['make','-f',str(Path('scripts/Makefile').resolve()),'_test','PROJECT_FLAG=-project '+str(src/'CuePhys.xcodeproj'),'SCHEME=CuePhysUITour','BUILD_DIR='+str(work/'build'),'DERIVED_DATA='+str(work/'DerivedData'),'TEST_DESTINATION=platform=iOS,id='+uid,'ONLY_TESTING=CuePhysUITests/V52DailyClearanceUITests/testW51PhysicalPan','TEST_CODE_COVERAGE=NO','TEST_BUILD_SETTINGS=-jobs 7 ARCHS=arm64 CODE_SIGN_STYLE=Automatic']
(ev/'common.json').write_text(json.dumps(cmd))
cmd+=['TEST_ACTION=build-for-testing','TEST_LOG='+str(ev/'build.log'),'TEST_JUNIT='+str(ev/'build.xml')]
with (ev/'make.log').open('w') as log:subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT,check=True)
print('Built gesture method',flush=True)
