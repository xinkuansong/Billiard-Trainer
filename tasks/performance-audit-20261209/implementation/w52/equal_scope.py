"""Test exactly the extra routing predicates and the boundaries of their scope."""
import sys,subprocess,hashlib,json
from pathlib import Path
base=Path(__file__).resolve().parent
sys.path.insert(0,str(base.parent/'w50'))
from equal import equal
from patch import vm
out=Path(sys.argv[1])
program=(out/'scope/scope.swift').read_text()
assert hashlib.sha256(program.encode()).hexdigest()==json.loads((base/'scope.json').read_bytes())['source']
v=equal(Path(vm).read_text())
fields=v[v.index('    @Published private(set) var objectPocketed'):v.index('    /// 翻袋备选 ≥2')]
program=program.split('    func aim()')[0]+fields+'''
    func sample(_ val: Int) {
        objectPocketed = val != 0
        cuePocketed = val != 0
        cutAngleDeg = val == 0 ? nil : 0.0
        statusText = val == 0 ? "从下方球库摆球，点选目标球与袋口" : "自由球轨迹已就绪"
        bankAlternatives = val == 0 ? [] : [1]
        bankAlternativeIndex = val
    }
    func checkAngle(_ x: Double) { cutAngleDeg=x }
    func checkText(_ x:String) { statusText=x }
}
typealias BankEngineSolution=Int
@main struct Test {
    @MainActor static func main() {
        for id in 0..<6 {
            let vm=PositionPlayViewModel()
            let owner=FreePlayPageUpdates(vm,daily:id != 0)
            vm.isAimTableDragging = id != 1
            if id==2 { vm.scene.cameraRig?.playerView = .thirdPerson }
            if id==3 { vm.scene.tablePreferences = Pref(active:true) }
            if id==4 { vm.cameraMode = .topDown }
            let local = id==5
            var page=0,raw=0
            let a=vm.objectWillChange.sink {raw+=1}
            let b=owner.objectWillChange.sink {page+=1}
            withExtendedLifetime((a,b,owner)) {
                vm.sample(0)
                precondition(raw==6 && page==(local ? 0:6))
                let before=page
                vm.sample(1)
                precondition(page==before+6)
                vm.sample(1)
                precondition(page==before+(local ? 7:12))
                let next=page
                vm.checkAngle(-0.0)
                vm.checkText("é")
                vm.checkText("e\\u{301}")
                precondition(page==next+3 && raw==21)
                vm.isAimTableDragging=false
                let end=page
                vm.sample(1)
                precondition(page==end+6 && raw==28)
            }
        }
        print("6 contexts passed, including equal and changed values, nonempty list, signed zero, distinct UTF8 and release")
    }
}
'''
f=out/'equal.swift'
f.write_text(program)
binary=out/'equal-test'
subprocess.run(['swiftc','-swift-version','6','-DDEBUG','-O','-parse-as-library',str(f),'-o',str(binary)],check=True)
result=subprocess.check_output([str(binary)],text=True).strip()
print(result)
(base/'equal_scope.json').write_text(json.dumps(dict(program=hashlib.sha256(f.read_bytes()).hexdigest(),result=result),indent=1))
