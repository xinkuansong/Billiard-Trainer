"""Isolate the pending closeup publication before the table drag flag changes. No reordering."""
import device57 as p
from device57 import src,ev,here,t,shutil,subprocess,edit,difflib,q,read
p.bid=p.d.bid='com.youbilliards.w57gate'
original=p.changes
def changes():
    files=original()
    assert q.digest(ev/'onset.patch')==q.digest(here/'onset.patch')
    v='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
    m='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
    s='CuePhys/Core/Scene/AngleSceneView.swift'
    page,vm,scene=[(src/k).read_text() for k in [v,m,s]]
    # Both arms now use the W57 press routing, only the pending snapshot differs.
    page=edit(page,'        let diagnostic = Follow51.shared\n        let scoped = active && diagnostic.route57 && Follow51.routeD',
                   '        let scoped = active && Follow51.routeD')
    page=edit(page,'            if self.model.consumeLocalPress57() {','''            if self.model.consumeEarlySnapshot57() {
                Follow51.shared.early57 += 1
                if Follow51.shared.route57 && self.model.canRoutePress57 {
                    Follow51.shared.skipped57 += 1
                    return
                }
            }
            if self.model.consumeLocalPress57() {''')
    page=edit(page,'            self.objectWillChange.send()','''            if self.model.inGate57 { Follow51.shared.passed57 += 1 }
            self.objectWillChange.send()''')
    vm=edit(vm,'    @Published private(set) var closeupSnapshot: AimCloseupSnapshot? {\n        willSet { dailyAimUpdatePending = true }\n        didSet { dailyAimUpdatePending = false }','''    private(set) var inGate57 = false
    private var earlySnapshot57 = false
    func consumeEarlySnapshot57() -> Bool {
        defer { earlySnapshot57 = false }
        return earlySnapshot57
    }
    @Published private(set) var closeupSnapshot: AimCloseupSnapshot? {
        willSet {
            dailyAimUpdatePending = true
            earlySnapshot57 = inGate57 && !isAimTableDragging
        }
        didSet {
            earlySnapshot57 = false
            dailyAimUpdatePending = false
        }''')
    vm=edit(vm,'        closeupGate.setDragging(active, source: .table)','''        inGate57 = active && local
        closeupGate.setDragging(active, source: .table)
        inGate57 = false''')
    # Read only the closeup snapshot's own marker. Preserve W47 consuming its
    # ordinary publication flag synchronously on this path too.
    vm=edit(vm,'        defer { earlySnapshot57 = false }\n        return earlySnapshot57','''        if earlySnapshot57 { dailyAimUpdatePending = false }
        defer { earlySnapshot57 = false }
        return earlySnapshot57''')
    scene=edit(scene,'    var routed57 = 0','''    var early57 = 0
    var skipped57 = 0
    var passed57 = 0
    var routed57 = 0''')
    scene=edit(scene,'["pages":page55,"routed":routed57','["early":early57,"skipped":skipped57,"passed":passed57,"pages":page55,"routed":routed57')
    scene=edit(scene,'        row["echo"]=forwarded55.count','''        row["echo"]=forwarded55.count
        row["early"]=early57
        row["passed"]=passed57
        row["skipped"]=skipped57''')
    patch=''
    for k,new in ((v,page),(m,vm),(s,scene)):
        path=src/k
        patch+=''.join(difflib.unified_diff(path.read_text().splitlines(True),new.splitlines(True),'a/'+k,'b/'+k))
        path.write_text(new)
    (ev/'gate.patch').write_text(patch)
    subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',*[str(src/k)for k in (v,m,s)]],check=True)
    return files
if __name__=='__main__':
    assert t.name=='gate' and t.parent.name=='performance-daily-wave57-20261214' and not (t/'run.txt').exists()
    (t/'run.txt').write_text(str(ev.parent)+'\n')
    for f in (p.Path(__file__),p.Path(p.__file__),here/'Onset.swift.in',here/'Press.swift.in',p.Path(p.d.__file__),t/'changes.json'):
        shutil.copy2(f,ev/f.name)
    p.changes=changes
    p.build()
    p.run()
