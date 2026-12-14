from pathlib import Path
import difflib,json,sys,hashlib,shutil
from candidate import candidate,once
h=Path(__file__).resolve().parent
prev,dst=map(Path,sys.argv[1:])
assert prev.parent.name=='0ef68fc0fd6549ce905f7796259477e7'
old=json.loads((prev.parent/'run.json').read_bytes())['evidence_sha256']
def take(f):
    raw=(prev/f).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==old[f],f
    return raw.decode()
for f in ['probe.py','Surface.swift','projection.swift','gesture.py','gesture.swift','args.json','device.py','records.swift']:
    (dst/f).write_text(take(f))
def diff(k,a,b):return ''.join(difflib.unified_diff(a.splitlines(True),b.splitlines(True),'a/'+k,'b/'+k))
page='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
overlay='CuePhys/Core/Components/BTAimCloseupHUD.swift'
header='CuePhys/Features/PositionPlay/Views/DailyTemplateHeader.swift'
wheel='CuePhys/Core/Components/BTAimWheel.swift'
base={p:Path(p).read_text() for p in [page,vm,overlay,header,wheel]}
q,v=candidate(base[page],base[vm])
(h/'candidate.patch').write_text(diff(page,base[page],q)+diff(vm,base[vm],v))
q=once(q,'            if daily && self.model.consumeDailyAimUpdate() { return }','''            let eligible = daily && self.model.consumeDailyAimUpdate()
            if eligible { Draw45.note("eligible") }
            if eligible && Draw45.isolated { Draw45.note("local"); return }
            Draw45.note("forward")''')
q=once(q,'        content(gain)','''        let _ = Draw45.gain(model, gain, "wheel")
        content(gain)''')
q=once(q,'    var body: some View {\n        Group {\n            if isMultiBall','    var body: some View {\n        let _ = Draw45.note("page")\n        let _ = Draw45.state(vm,"page")\n        Group {\n            if isMultiBall')
q=once(q,'    private var tablePageBody: some View {\n        GeometryReader { geo in','    private var tablePageBody: some View {\n        GeometryReader { geo in\n            let _ = Draw45.note("geometry")')
s=once(base[header],'        let scrollingFallback =','        let _ = Draw45.note("header")\n        let scrollingFallback =')
g=once(base[wheel],'        Canvas { context, size in\n            let fineStep','        Canvas { context, size in\n            Draw45.note("aimRuler")\n            let fineStep')
o=base[overlay]
for needle,extra in [
 ('        let _ = projectionObserver.revision','        let _ = Draw45.overlay(closeupEnabled,isVisible,snapshot != nil)'),
 ('            Canvas { ctx, size in','                Draw45.note("loupeCanvas")'),
 ('        let current = snapshot.applyingSceneGuides(from: scene, includesIdealLine: includesSceneIdealLine)','        Draw45.note("project")'),
 ('        guard let snapshot, let scene, let view = scene.closeupViewport else { return nil }','        Draw45.note("placement")')]:
    o=once(o,needle,needle+'\n'+extra)
markers=take('marks.swift').replace('-w45Hidden','-w46Page').replace('probe45','probe46')
markers=once(markers,'    static func note(','''    @MainActor static func gain(_ vm:PositionPlayViewModel,_ value:Float,_ source:String) {
        let m=Mark36()
        guard m.started>0 else{return}
        LampMotion.shared.log(["k":"gain46","t":m.started,"where":source,
          "gain":value.bitPattern,"x":vm.freeAimDir?.x.bitPattern ?? 0,"z":vm.freeAimDir?.z.bitPattern ?? 0,
          "table":vm.isAimTableDragging,"busy":vm.shotControlsBusy,"feasible":vm.isFeasible,
          "off":vm.scene.tablePreferences?.enabled(.closeup) == false])
    }
    static func note(''')
o+=markers
(h/'marks.swift').write_text(markers)
motion=once(take('LampMotion.swift'),'        counter41+=1','        Draw45.gain(vm,vm.aimWheelDegreesPerPoint,"input")\n        counter41+=1')
(dst/'LampMotion.swift').write_text(motion)
files={page:q,vm:v,overlay:o,header:s,wheel:g}
for p,f in files.items():(dst/Path(p).name).write_text(f)
(h/'probe.patch').write_text(''.join(diff(p,base[p],f)for p,f in files.items())+diff('LampMotion.swift',take('LampMotion.swift'),motion))
for f in ['setup.py','candidate.py','marks.swift','candidate.patch','probe.patch']:shutil.copy2(h/f,dst/f)
run=take('run.py')
run=run[:run.index('extra=[')]+'extra='+repr(list(files))+'\n'+run[run.index('for path in extra:'):]
run=once(run,"before=q.working_files(Path.cwd(),q.ROOTS)","""before=q.working_files(Path.cwd(),q.ROOTS)
frozen=json.loads((base/'baseline.json').read_bytes())
assert before==frozen,"Current source changed since snapshot"
shutil.copy2(base/'delta.json',ev/'delta.json')
shutil.copy2(base/'candidate.py',ev/'candidate.py')""")
run=run[:run.index("    control=json.loads")] + run[run.index("    for f in ('marks.swift'"):]
run=run.replace('W42 original input identical. Added loupe probes and hidden notification branch.', 'W46 fresh baseline confirmed, same-binary page routing.')
(dst/'run.py').write_text(run)
sys.path.insert(0,'scripts')
import mac_mini_queue as queue
cur=queue.working_files(Path.cwd(),queue.ROOTS)
for k,v in base.items():assert hashlib.sha256(v.encode()).hexdigest()==cur[k]['sha256']
prior=json.loads(take('before.json'))
delta={k:[prior.get(k),cur.get(k)]for k in sorted(cur.keys()|prior.keys())if prior.get(k)!=cur.get(k)}
(dst/'baseline.json').write_text(json.dumps(cur,sort_keys=True))
(dst/'delta.json').write_text(json.dumps(delta,indent=1))
print('changed since W45',list(delta))
