"""Conditional delivery for the core Daily HUD only. No change to existing publishers or solver."""
from pathlib import Path
from candidate import edit
import difflib,hashlib
def changes(v,p,*,probe):
    # Different values can be withheld only where the actual core header does not read them.
    marker='    private var dailyAimUpdatePending = false'
    v=edit(v,marker,marker+'''
    private var dailyLegacyResultPending = false''')
    v=edit(v,'''    func consumeDailyAimUpdate() -> Bool {
        guard dailyAimUpdatePending else { return false }
        dailyAimUpdatePending = false''','''    func consumeDailyAimUpdate(coreTemplate: Bool = false) -> Bool {
        let legacyOnly = dailyLegacyResultPending
        dailyLegacyResultPending = false
        guard dailyAimUpdatePending || (coreTemplate && legacyOnly) else { return false }
        dailyAimUpdatePending = false''')
    for i,expression in {5:'cutAngleDeg?.bitPattern == newValue?.bitPattern',6:'cuePocketed == newValue',7:'objectPocketed == newValue',8:'statusText.utf8.elementsEqual(newValue.utf8)'}.items():
        tag='; flip52 = '+str(i) if probe else ''
        reset='; flip52 = 0' if probe else ''
        s='        willSet { dailyAimUpdatePending = isAimTableDragging && '+expression+tag+' }\n        didSet { dailyAimUpdatePending = false'+reset+' }'
        y='''        willSet {
            dailyAimUpdatePending = isAimTableDragging && '''+expression+'''
            dailyLegacyResultPending = isAimTableDragging && !dailyAimUpdatePending'''+tag+'''
        }
        didSet { dailyAimUpdatePending = false; dailyLegacyResultPending = false'''+reset+' }'
        v=edit(v,s,y)
    p=edit(p,'    private var usesCoreTemplate: Bool { true }','''    fileprivate static var coreTemplateEnabled: Bool { true }
    private var usesCoreTemplate: Bool { Self.coreTemplateEnabled }''')
    p=edit(p,'self.model.consumeDailyAimUpdate()','self.model.consumeDailyAimUpdate(coreTemplate: FreePlayView.coreTemplateEnabled)')
    return v,p
def apply(src,out,expected):
    view='CuePhys/Core/Scene/AngleSceneView.swift'
    vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
    page='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
    for k in expected:assert hashlib.sha256((src/k).read_bytes()).hexdigest()==expected[k],k
    before=out.parent.parent/'feedback/gesture'
    v0=(before/'PositionPlayViewModel.swift.base').read_text()
    p0=(before/'FreePlayView.swift.base').read_text()
    v,p=changes(v0,p0,probe=True)
    def patch(a,b,f):return ''.join(difflib.unified_diff(a.splitlines(True),b.splitlines(True),'a/'+f,'b/'+f))
    (out/'change.patch').write_text(patch(v0,v,vm)+patch(p0,p,page))
    v=edit(v,'    private var flip52 = 0','''    private var flip52 = 0
    var observations54 = [[Double]]()
    func note54(_ kind: Int) {
        if isAimTableDragging { observations54.append([CACurrentMediaTime(),Double(kind),Double(flip52)]) }
    }''')
    v=edit(v,'        counts52[flip52] += 1','''        if legacyOnly { note54(1) }
        counts52[flip52] += 1''')
    p=edit(p,'            self.objectWillChange.send()','''            self.model.note54(2)
            self.objectWillChange.send()''')
    p=edit(p,'    var body: some View {\n        Group {\n            if isMultiBall {','''    var body: some View {
        let _ = vm.note54(3)
        Group {
            if isMultiBall {''')
    (src/vm).write_text(v)
    (src/page).write_text(p)
    assert 'meta["observations54"]'in (src/view).read_text()
