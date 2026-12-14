"""Build a targeted follow-up inside the held W47 workspace, keeping prior evidence intact."""
from pathlib import Path
import json,sys,subprocess,hashlib,shutil,os
sys.path.insert(0,'scripts')
import mac_mini_queue as q
base=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
ev=Path((home/'run.txt').read_text().strip())/'evidence'
r=json.loads((ev.parent/'run.json').read_text())
assert r['task']=='daily-w47-native' and r['state']!='running' and r['hold']
work=ev.parent/'work'
src=work/'source'
dd=work/'DerivedData'
out=home/sys.argv[3]
out.mkdir(exist_ok=True)
assert not (out/"build.log").exists()
page='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
view='CuePhys/Core/Scene/AngleSceneView.swift'
before=json.loads((ev/'before.json').read_bytes())
def patch(rel,old,new,n=1):
    path=src/rel
    s=path.read_text()
    assert s.count(old)==n
    path.write_text(s.replace(old,new))
if sys.argv[3]=='native':
    orig=json.loads((ev/'delta.json').read_bytes())
    files=q.working_files(src,q.ROOTS)
    from candidate import candidate,diff
    assert q.digest(Path(page))==before[page]['sha256'] and q.digest(Path(vm))==before[vm]['sha256']
    assert diff(Path.cwd())==(base/'candidate.patch').read_text()
    fixed=candidate(Path(page).read_text(),Path(vm).read_text())[0]
    old=fixed.replace('private final class FreePlayPageUpdates','@MainActor\nprivate final class FreePlayPageUpdates').replace('    @MainActor init(_ model: PositionPlayViewModel, daily:', '    init(_ model: PositionPlayViewModel, daily:')
    import difflib
    assert ''.join(difflib.unified_diff(Path(page).read_text().splitlines(True),old.splitlines(True),'a/'+page,'b/'+page))==(ev/'candidate.patch').read_text().split('--- a/'+vm)[0]
    if files=={**before,**orig}:
        patch(page,'@MainActor\nprivate final class FreePlayPageUpdates','private final class FreePlayPageUpdates')
        patch(page,'    init(_ model: PositionPlayViewModel, daily:', '    @MainActor init(_ model: PositionPlayViewModel, daily:')
    reverted=(src/page).read_text().replace('private final class FreePlayPageUpdates','@MainActor\nprivate final class FreePlayPageUpdates').replace('    @MainActor init(_ model: PositionPlayViewModel, daily:', '    init(_ model: PositionPlayViewModel, daily:')
    assert hashlib.sha256(reverted.encode()).hexdigest()==orig[page]['sha256']
    assert {**files,page:orig[page]}=={**before,**orig}
    shutil.copy2(base/'candidate.patch',out/'candidate.patch')
elif sys.argv[3]=='combined':
    scene='CuePhys/Core/Scene/AngleTrainingScene.swift'
    close='CuePhys/Core/Geometry/AimCloseupCoords.swift'
    o=Path(sys.argv[4])
    def take(f):return (o/f).read_text()
    code=take('probe.py')
    exec(code[code.index('for path in (scene,close):'):code.index('# Patch only the copy in the managed workspace.')],globals())
    preview=Path(sys.argv[5]).read_text()
    exec(preview[preview.index("s=take('LampMotion.swift')"):preview.index("key='            applyPagePreferences()")],globals())
elif sys.argv[3]=='visual':
    import struct
    scene='CuePhys/Core/Scene/AngleTrainingScene.swift'
    close='CuePhys/Core/Geometry/AimCloseupCoords.swift'
    # Restore the exact previously measured native source in the held test copy.
    for rel in (scene,close,vm,view):
        assert q.digest(Path(rel))==before[rel]['sha256']
        (src/rel).write_bytes(Path(rel).read_bytes())
    from candidate import candidate
    (src/vm).write_text(candidate(Path(page).read_text(),Path(vm).read_text())[1])
    patch(vm,'    private func requestLiveTrajectoryPreview(preservingObservation: Bool) {','    private func requestLiveTrajectoryPreview(preservingObservation: Bool) {\n        DailyReplay47.shared.intents += 1')
    patch(view,'        context.coordinator.scnView = scnView','        context.coordinator.scnView = scnView\n        DailyReplay47.shared.bridge = context.coordinator')
    patch(view,'    func updateUIView(_ uiView: SCNView, context: Context) {','    func updateUIView(_ uiView: SCNView, context: Context) {\n        DailyReplay47.shared.draws += 1')
    driver=(ev/'Replay.swift').read_text().replace('INPUT47',str(json.loads((ev/'input.json').read_text())))
    with (src/view).open('a') as f:f.write('\n'+driver)
    assert q.working_files(src,q.ROOTS)=={**before,**json.loads((home/'native/delta.json').read_text())}
    patch(view,driver[driver.index('            final["before"]='):driver.index('        } catch {save(')],(base/'Visual.swift.in').read_text())
else: raise ValueError('unknown candidate')
aft=q.working_files(src,q.ROOTS)
(out/'delta.json').write_text(json.dumps({k:v for k,v in aft.items() if v!=before[k]},sort_keys=True))
cmd=['make','-f',str(Path('scripts/Makefile').resolve()),'build','PROJECT_FLAG=-project '+str(src/'CuePhys.xcodeproj')+' -jobs 7','SCHEME=CuePhys','BUILD_DIR='+str(work/'build'),'DERIVED_DATA='+str(dd),'TEST_DESTINATION=platform=iOS,id='+uid]
with (out/'build.log').open('w') as log:subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT,check=True)
app=dd/'Build/Products/Debug-iphoneos/CuePhys.app'
subprocess.run(['codesign','--verify','--deep','--strict',app],check=True)
label='com.youbilliards.w47checks'
import plistlib
e=plistlib.loads(subprocess.check_output(['codesign','-d','--entitlements',':-',app]))
assert e['application-identifier'].endswith('.'+label) and not e.get('com.apple.security.application-groups')
assert all(k==e['application-identifier'] for k in e.get('keychain-access-groups',[]))
assert plistlib.loads((app/'Info.plist').read_bytes())['CFBundleIdentifier']==label
meta={'CFBundleIdentifier':label,'digest':q.digest(app/'CuePhys')}
(out/'summary.json').write_text(json.dumps(meta))
print(meta)
