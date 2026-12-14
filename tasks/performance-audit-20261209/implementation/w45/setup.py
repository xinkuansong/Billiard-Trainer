"""W45. Build one private binary, two wake paths distinguished only by -w45Hidden."""
from pathlib import Path
import sys,json,difflib,hashlib,shutil,textwrap
h=Path(__file__).resolve().parent
ev,dst=map(Path,sys.argv[1:])
assert ev.parent.name=='e31b14c725de4528b5cbc0610c88a097'
frozen=json.loads((ev.parent/'run.json').read_bytes())['evidence_sha256']
def take(name):
    raw=(ev/name).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==frozen[name]
    return raw.decode()
def once(s,k,v):
    assert s.count(k)==1,(k,s.count(k))
    return s.replace(k,v)
def diff(path,old,new):
    return ''.join(difflib.unified_diff(old.splitlines(True),new.splitlines(True),'a/'+path,'b/'+path))
source=json.loads(take('before.json'))
def read(path):
    raw=Path(path).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==source[path]['sha256']
    return raw.decode()
for name in ('Surface.swift','args.json','projection.swift','probe.py','gesture.swift','records.swift','gesture.py','identity0.json'):
    (dst/name).write_text(take(name))

vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
page='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
overlay='CuePhys/Core/Components/BTAimCloseupHUD.swift'
header='CuePhys/Features/PositionPlay/Views/DailyTemplateHeader.swift'
model=read(vm)
prop='    @Published private(set) var closeupSnapshot: AimCloseupSnapshot?'
cond='scene.tablePreferencePage == .dailyClearance && cameraMode == .perspective3D && scene.tablePreferences?.enabled(.closeup) == false'
candidate='''    // Keep the current snapshot even while the user's daily 3D loupe preference is off.
    private(set) var closeupSnapshot: AimCloseupSnapshot? {
        willSet {
            guard !('''+cond+''') else { return }
            objectWillChange.send()
        }
    }'''
(h/'candidate.patch').write_text(diff(vm,model,once(model,prop,candidate)))
instrumented='''    @Published private var controlSnapshot45: AimCloseupSnapshot?
    private var isolatedSnapshot45: AimCloseupSnapshot? {
        willSet {
            guard !('''+cond+''') else { return }
            objectWillChange.send()
        }
    }
    private(set) var closeupSnapshot: AimCloseupSnapshot? {
        get { Draw45.isolated ? isolatedSnapshot45 : controlSnapshot45 }
        set {
            let marker=Mark36()
            let previous=closeupSnapshot
            let off = '''+cond+'''
            if Draw45.isolated { isolatedSnapshot45 = newValue }
            else { controlSnapshot45 = newValue }
            if marker.started > 0 {
                LampMotion.shared.log(["k":"write45","t":marker.started,"end":CACurrentMediaTime(),
                    "off":off,"stored":closeupSnapshot == newValue,"changed":previous != newValue,
                    "present":newValue != nil,"path":newValue?.cueSolidPath.count ?? -1])
            }
        }
    }'''
v=once(model,prop,instrumented)
q=read(page)
q=once(q,'    var body: some View {\n        Group {\n            if isMultiBall','    var body: some View {\n        let _ = Draw45.note("page")\n        let _ = Draw45.state(vm,"page")\n        Group {\n            if isMultiBall')
q=once(q,'    private var tablePageBody: some View {\n        GeometryReader { geo in','    private var tablePageBody: some View {\n        GeometryReader { geo in\n            let _ = Draw45.note("geometry")')
s=once(read(header),'        let scrollingFallback =','        let _ = Draw45.note("header")\n        let scrollingFallback =')
o=read(overlay)
for needle,extra in [
 ('        let _ = projectionObserver.revision','        let _ = Draw45.overlay(closeupEnabled,isVisible,snapshot != nil)'),
 ('            Canvas { ctx, size in','                Draw45.note("loupeCanvas")'),
 ('        let current = snapshot.applyingSceneGuides(from: scene, includesIdealLine: includesSceneIdealLine)','        Draw45.note("project")'),
 ('        guard let snapshot, let scene, let view = scene.closeupViewport else { return nil }','        Draw45.note("placement")')]:
    o=once(o,needle,needle+'\n'+extra)
o+=(h/'marks.swift').read_text()
motion=take('LampMotion.swift')
motion=once(motion,'        model41=vm','        Draw45.listen(vm)\n        Draw45.state(vm,"ready")\n        model41=vm')
motion=once(motion,'        let s=vm.scene\n        func attached','        Draw45.state(vm,name)\n        let s=vm.scene\n        func attached')
motion=once(motion,'            self.finish("complete")','            self.finish("complete")\n            Draw45.done()')
(dst/'LampMotion.swift').write_text(motion)
files={vm:v,header:s,page:q,overlay:o}
for path,new in files.items():(dst/Path(path).name).write_text(new)
(h/'probe.patch').write_text(''.join(diff(path,read(path),new)for path,new in files.items())+diff('LampMotion.swift',take('LampMotion.swift'),motion))
for f in ('setup.py','marks.swift','candidate.patch','probe.patch'):shutil.copy2(h/f,dst/f)
run=take('run.py')
run=once(run,"key='            applyPagePreferences()",f"extra={list(files)!r}\nfor path in extra:(src/path).write_bytes((base/Path(path).name).read_bytes())\nkey='            applyPagePreferences()")
run=once(run,'close,ui} and after','close,ui,*extra} and after')
run=once(run,'    assert (ev/\'identity0.json\').read_bytes()==(base/\'identity0.json\').read_bytes()\n    print("Same original tree and same ten changed files as W41",flush=True)', '''    control=json.loads((base/'identity0.json').read_bytes())
    assert control['base']==q.digest(ev/'before.json') and control['inputs']==len(before)
    assert {f for f in changed if control['changes'].get(f)!=changed[f]}=={view,*extra}
    for f in ('marks.swift','candidate.patch','probe.patch'):shutil.copy2(base/f,ev/f)
    print("W42 original input identical. Added loupe probes and hidden notification branch.",flush=True)''')
run=run[:run.index('        for _ in range(300):')]+'''        for _ in range(400):
            if (base/'drive.py').exists():break
            time.sleep(1)
        for f in ['drive.py','device.py']:shutil.copyfile(base/f,ev/f)
        raise SystemExit(subprocess.call([sys.executable,'-B',str(ev/'drive.py'),uid,bid]))
    raise SystemExit(code)
'''
(dst/'run.py').write_text(run)
