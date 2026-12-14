"""Exercise the new observer handoff using the candidate's Combine code and a simulated host."""
from pathlib import Path
import json,sys,hashlib,subprocess,tempfile,shutil
h=Path(__file__).resolve().parent
out=Path(sys.argv[1])
source=Path('output/performance-daily-wave54-20261213/scope/scope.swift')
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
read=lambda p:json.loads(p.read_bytes())
assert sha(source)==read(h.parent.parent/'w54/scope.json')['source']
a=source.read_text().split('    // MARK: - Daily table observation')[0]
a=a.replace('struct Scene {','struct Viewport { var activeDirectTable: Int? }\nstruct Scene {\n    var closeupViewport:Viewport?')
patch=h/'candidate.patch'
assert sha(patch)==read(h/'fixed.json')['clean']
with tempfile.TemporaryDirectory(dir=out)as tmp:
    d=Path(tmp)
    for k,v in read(h/'fixed.json')['base'].items():
        assert sha(Path(k))==v
        (d/k).parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(k,d/k)
    subprocess.run(['git','apply','--no-index',patch],cwd=d,check=True)
    vm=next(d.rglob('PositionPlayViewModel.swift')).read_text()
    view=next(d.rglob('FreePlayView.swift')).read_text()
    assert a[a.index('private final class FreePlayPageUpdates'):a.index('@MainActor final class PositionPlayViewModel')].strip() in view
    a+=vm[vm.index('    // MARK: - Daily table observation'):vm.index('    // MARK: - Aim mode')]
    a+=vm[vm.index('    @Published private(set) var isComputing = false'):vm.index('    /// 录制开关（#11）')]
    a+=vm[vm.index('    @Published private(set) var bankAlternatives:'):vm.index('    /// 翻袋备选 ≥2')]
a+="""
    func assign(_ y: Bool) {
        isComputing = y
        isFeasible = y
        objectPocketed = y
        cuePocketed = y
        cutAngleDeg = y ? 23 : 45
        statusText = y ? "one" : "two"
        bankAlternatives = []
        bankAlternativeIndex = 0
    }
}
typealias BankEngineSolution = Int
@main struct Test {
    @MainActor static func main() {
        let v=PositionPlayViewModel()
        let owner=FreePlayPageUpdates(v,daily:true)
        var page=0, raw=0
        let x=owner.objectWillChange.sink { page+=1 }
        let y=v.objectWillChange.sink { raw+=1 }
        withExtendedLifetime((x,y,owner)) {
            v.isAimTableDragging=true
            func expect(_ n:Int,_ body:()->Void) {
                let p=page,r=raw
                body()
                precondition(page-p==n && raw-r==8)
            }
            // With no host or native mount, only W47 absorbs identical busy flags.
            expect(8){v.assign(true)}
            v.scene.closeupViewport=Viewport(activeDirectTable:nil)
            expect(6){v.assign(true)}
            v.scene.closeupViewport?.activeDirectTable=1
            expect(0){v.assign(false)}
            expect(0){v.assign(false)}
            v.scene.closeupViewport?.activeDirectTable=nil
            expect(8){v.assign(true)}
            v.scene.closeupViewport?.activeDirectTable=2
            expect(0){v.assign(false)}
            FreePlayView.coreTemplateEnabled=false
            expect(8){v.assign(true)}
            FreePlayView.coreTemplateEnabled=true
            v.scene.closeupViewport=nil
            expect(8){v.assign(false)}
            v.scene.closeupViewport=Viewport(activeDirectTable:3)
            let p=page,r=raw
            v.other=17
            v.isAimTableDragging=false
            precondition(page==p+2 && raw==r+2)
            expect(8){v.assign(true)}
            precondition(v.statusText=="one" && v.isFeasible && v.isComputing && v.objectPocketed && v.cuePocketed)
            print("9 transitions, raw",raw,"page",page)
        }
    }
}
"""
f=out/'fallback.swift'
f.write_text(a)
with tempfile.TemporaryDirectory(dir=out)as tmp:
    exe=Path(tmp)/'fallback'
    subprocess.run(['xcrun','swiftc','-D','DEBUG','-parse-as-library',str(f),'-o',str(exe)],check=True)
    msg=subprocess.check_output([exe],text=True).strip()
    print(msg)
    (h/'fallback.json').write_text(json.dumps(dict(source=sha(f),patch=sha(patch),result=msg),indent=1)+'\n')
