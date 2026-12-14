"""Scope changes to the daily whole-page subscriber, without changing any model value or publisher."""
from pathlib import Path
import difflib,hashlib,json,sys
h=Path(__file__).resolve().parent
def edit(s,x,y):
    assert s.count(x)==1,x
    return s.replace(x,y)
def apply(src,out,expected):
    view='CuePhys/Core/Scene/AngleSceneView.swift'
    vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
    page='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
    before={k:(src/k).read_text() for k in (vm,page,view)}
    for k in expected:assert hashlib.sha256((src/k).read_bytes()).hexdigest()==expected[k],k
    v=before[vm]
    # The product delta is exactly these three assignments. Other willSet
    # guards, in particular the one for the visible scratch warning, stay intact.
    fields={5:'cutAngleDeg?.bitPattern == newValue?.bitPattern',7:'objectPocketed == newValue',8:'statusText.utf8.elementsEqual(newValue.utf8)'}
    for i,expression in fields.items():
        v=edit(v,'isAimTableDragging && '+expression+'; flip52 = '+str(i),'isAimTableDragging; flip52 = '+str(i))
    def diff(a,b,p):return ''.join(difflib.unified_diff(a.splitlines(True),b.splitlines(True),'a/'+p,'b/'+p))
    (out/'change.patch').write_text(diff(before[vm],v,vm))
    minimum=v
    v=edit(v,'    private var flip52 = 0','''    private var flip52 = 0
    private var different54 = false
    var observations54 = [[Double]]()
    func note54(_ kind: Int) {
        if isAimTableDragging {observations54.append([CACurrentMediaTime(),Double(kind),Double(flip52)])}
    }''')
    for i,expression in fields.items():
        v=edit(v,'dailyAimUpdatePending = isAimTableDragging; flip52 = '+str(i)+' }','dailyAimUpdatePending = isAimTableDragging; flip52 = '+str(i)+'; different54 = !('+expression+') }')
    v=edit(v,'        counts52[flip52] += 1','''        if different54 && [5,7,8].contains(flip52) { note54(1) }
        counts52[flip52] += 1''')
    p=edit(before[page],'            if self.model.consumeDailyAimUpdate() { return }','''            if self.model.consumeDailyAimUpdate() { return }
            self.model.note54(2)''')
    p=edit(p,'    var body: some View {\n        Group {\n            if isMultiBall {','''    var body: some View {
        let _ = vm.note54(3)
        Group {
            if isMultiBall {''')
    a=edit(before[view],'                meta["events"]=touchLog','''                meta["events"]=touchLog
                meta["observations54"]=model.observations54
                meta["routed54"]=model.counts52''')
    (out/'probe.patch').write_text(diff(minimum,v,vm)+diff(before[page],p,page)+diff(before[view],a,view))
    for k,b in before.items():(out/(Path(k).name+'.base')).write_text(b)
    for k,b in [(vm,v),(page,p),(view,a)]:(src/k).write_text(b)
