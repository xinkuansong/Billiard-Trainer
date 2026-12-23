"""Build a side-by-side Release probe from an APFS snapshot of local inputs."""
from pathlib import Path
import hashlib, json, os, shutil, subprocess
here = Path(__file__).resolve().parent
root = here.parents[2]
w,e = (Path(os.environ['QIUJI_TEST_'+key]) for key in ('WORK','EVIDENCE'))
s = w/'source'
s.mkdir()
for name in ('CuePhys','CuePhysLiveActivity','Config','Packages','CuePhys.xcodeproj','project.yml','.gitattributes','scripts'):
    subprocess.run(['cp','-cR',root/name,s/name],check=True)
for name in ('CuePhysTests','CuePhysUITests'):
    subprocess.run(["cp","-cR",root/name,s/name],check=True)
def digest(path): return hashlib.sha256(path.read_bytes()).hexdigest()
inputs={str(p.relative_to(s)):digest(p) for p in (s/'CuePhys').rglob('*.swift')}
(e/'inputs.json').write_text(json.dumps(inputs,indent=1))
for file in ['build.py','probe.swift']: shutil.copy2(here/file,e/file)
def change(path, old, new, n=1):
    p=s/path
    t=p.read_text()
    assert t.count(old)==n,(path,old,t.count(old))
    p.write_text(t.replace(old,new))
change('CuePhys.xcodeproj/project.pbxproj','PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys;', 'PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys.padwarm;',2)
change('CuePhys.xcodeproj/project.pbxproj','com.youbilliards.cuephys.liveactivity;', 'com.youbilliards.cuephys.padwarm.liveactivity;',2)
change('CuePhys/Resources/Info.plist','<key>CFBundleDisplayName</key>\n\t<string>CuePhys</string>', '<key>CFBundleDisplayName</key>\n\t<string>PadWarm</string>')
# No Apple sign-in or universal links in the diagnostic bundle.
import plistlib
for file in ['Config/WeChat.entitlements','CuePhys/CuePhys.entitlements']:
    (s/file).write_bytes(plistlib.dumps({}))
app='CuePhys/App/CuePhysApp.swift'
with (s/app).open('a') as f:f.write((here/'probe.swift').read_text())
change(app,'private let firstRunProfile = FirstRunProfileFlow.prepareForLaunch()', '''private let padBoot: Void = PadWarmProbe.mark("app")
    private let firstRunProfile = FirstRunProfileFlow.prepareForLaunch()''')
change(app,'startupServicesReady = true','PadWarmProbe.mark("services"); startupServicesReady = true')
rv='CuePhys/App/RootView.swift'
change(rv,'try await Task.sleep(for: welcomeDuration(for: destination))','PadWarmProbe.welcome(); try await Task.sleep(for: .milliseconds(PadWarmProbe.duration))')
change(rv,'guard ready, showsWelcome else { return }','guard ready, showsWelcome else { return }; PadWarmProbe.mark("dismiss")')
change(rv,'welcomeDismissalCompleted = true','welcomeDismissalCompleted = true; PadWarmProbe.enter(appRouter)',2)
loader='CuePhys/Core/Scene/TableModelLoader.swift'
# Preserve the original scene-only baseline for this historical study.
change(loader,'let primeSurface = Self.canPrimeRenderer', 'let primeSurface = false')
change(loader,'if parts == nil, let scene, let draw = TableEntryDraw(scene: scene)', 'if false, parts == nil, let scene, let draw = TableEntryDraw(scene: scene)')
# The asset scheduling comparison disables assembled scenes in both arms.
# The entry comparison keeps the faster scheduling in both arms.
study=os.environ.get("PAD_STUDY","warm")
assert study in ("warm","entry")
(e/'study.txt').write_text(study)
enabled="PadWarmProbe.candidate" if study=="entry" else "false"
if study=="warm":
    change(loader,'let elevated = !warmed && activeScenes == 0','let elevated = PadWarmProbe.candidate && !warmed && activeScenes == 0')
change(loader,'if elevated { stageEntry(table: table) }','if '+enabled+' && elevated { stageEntry(table: table) }')
change(loader,'self.entryScene = scene','self.entryScene = scene; PadWarmProbe.mark(scene == nil ? "entryFailed" : "entryPrepared")')
change(loader,'let value = AngleTrainingScene.stageEntry','PadWarmProbe.mark("assembling"); let value = AngleTrainingScene.stageEntry')
change(loader,'entryQueue.async {\n                let value = autoreleasepool', 'entryQueue.async {\n                PadWarmProbe.mark("feltRender")\n                let value = autoreleasepool')
change(loader,'SCNTransaction.flush()', 'SCNTransaction.flush(); PadWarmProbe.mark("assembled")')
angle='CuePhys/Core/Scene/AngleTrainingScene.swift'
change(angle,'scene.preparesRoomReflectionAsynchronously = true','scene.preparesRoomReflectionAsynchronously = '+enabled)
change(angle,'if stagedForEntry, tableNode != nil {','if stagedForEntry, tableNode != nil { PadWarmProbe.mark("staged")')
change(angle,'roomReflectionProbe = probe\n','roomReflectionProbe = probe; PadWarmProbe.mark("reflected")\n')

hud='CuePhys/Core/Components/BTAimCloseupHUD.swift'
change(hud,'let image = await TableFigureRenderer.prepareCloseupFelt(clothColor: cloth, roomStyle: room)','''PadWarmProbe.mark("feltStart")
            let image = '''+enabled+'''
                ? await TableFigureRenderer.prepareCloseupFelt(clothColor: cloth, roomStyle: room)
                : TableFigureRenderer.closeupFelt(clothColor: cloth, roomStyle: room)
            PadWarmProbe.mark(image == nil ? "feltFail" : "feltDone")''')
change(loader,'flags: elevated ? .enforceQoS : []) { [weak self] in','''flags: elevated ? .enforceQoS : []) { [weak self] in
            PadWarmProbe.mark("warm")''')
change(loader,'return !token.isCancelled','PadWarmProbe.mark("warmEnd"); return !token.isCancelled')
change(loader,'cacheLock.lock()\n        defer { cacheLock.unlock() }\n        validateAssetIdentity()\n        if preparedModel == nil', '''PadWarmProbe.step("modelAsk")
        cacheLock.lock()
        PadWarmProbe.step("modelLock")
        defer { cacheLock.unlock(); PadWarmProbe.step("modelEnd") }
        validateAssetIdentity()
        if preparedModel == nil''')
change('CuePhys/Core/Scene/PocketLeatherMesh.swift','layoutLock.lock()\n        defer { layoutLock.unlock() }','''PadWarmProbe.step("meshAsk")
        layoutLock.lock()
        PadWarmProbe.step("meshLock")
        defer { layoutLock.unlock(); PadWarmProbe.step("meshEnd") }''')
for name,anchor,busy in [('PositionPlayViewModel','        scene.setupScene(mobileRendering: mobileRendering)','shotControlsBusy'),('PlanThreeViewModel','    func setupScene() {','isComputing')]:
    code = '''
        PadWarmProbe.bind(scene) { [weak self] in
            guard let self else { return false }
            return !self.'''+busy+''' && !self.isPlaying && !self.cameraTransitionBusy
        }
        defer { PadWarmProbe.mark("configured") }
'''
    change('CuePhys/Features/PositionPlay/ViewModels/'+name+'.swift',anchor,anchor+code if name.startswith('Plan') else code+anchor)
for mode in ['will','did']:
    a='(scene as? AngleTrainingScene)?.frameReceipt.'+mode+'Render()'
    change(str(next((s/'CuePhys').rglob('AngleSceneView.swift')).relative_to(s)),a,a+'\n        PadWarmProbe.frame(scene, renderer, will: '+('true' if mode=='will' else 'false')+')')
cmd=['make','-f','scripts/Makefile','_test','TEST_ACTION=build','TEST_CONFIGURATION=Release','SCHEME=CuePhys',f'BUILD_DIR={w}',f'DERIVED_DATA={w}/DD',f'TEST_LOG={e}/build.log',f'TEST_JUNIT={e}/build.xml','TEST_DESTINATION=generic/platform=iOS','TEST_BUILD_SETTINGS=ARCHS=arm64 -jobs 5 CODE_SIGN_STYLE=Automatic COMPILER_INDEX_STORE_ENABLE=NO CODE_SIGN_ENTITLEMENTS= GCC_GENERATE_DEBUGGING_SYMBOLS=NO DEBUG_INFORMATION_FORMAT=dwarf']
(e/'command.json').write_text(json.dumps(cmd))
with (e/'make.log').open('w') as f:subprocess.run(cmd,cwd=s,stdout=f,stderr=subprocess.STDOUT,check=True)
