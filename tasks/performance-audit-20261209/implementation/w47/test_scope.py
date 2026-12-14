"""Only new W47 routing cases. Real Combine. No iOS simulator, no SwiftUI rendering assertion."""
from pathlib import Path
import subprocess,sys,json,hashlib
from candidate import candidate,files,prev
base=Path(__file__).resolve().parent
out=Path(sys.argv[1])
page,v=[Path(f).read_text() for f in files]
if 'private final class FreePlayPageUpdates' not in page:
    page,v=candidate(page,v)
owner=page[page.index('private final class FreePlayPageUpdates'):page.index('// Only the gain')]
scope=v[v.index('    // MARK: - Daily table observation'):v.index('    // MARK: - Aim mode')]
fields=[]
for name in prev['fields']:
    i=v.index('    @Published private(set) var '+name)
    fields.append(v[i:v.index('\n    }',i)+6])
s=(base.parent/'w46/route.swift.in').read_text().split('@main struct Test')[0].replace('/*owner*/',owner).replace('/*scope*/',scope).replace('/*fields*/','\n'.join(fields))
s=s.replace('struct Scene {','''enum View { case firstPerson, thirdPerson }
struct Rig {
    var playerView=View.firstPerson
    var p01AnchoredTransitions=true
    var observesCloth=false
    var overviewControlSelected=false
    var p01RollingShot:Int?
}
struct Scene {
    var cameraRig: Rig? = Rig()''')
s+='''
@main struct Tests47 {
    @MainActor static func main() {
        typealias VM=PositionPlayViewModel
        let changes:[(VM)->Void] = [
            {$0.scene.cameraRig=nil}, {$0.scene.cameraRig?.playerView = .thirdPerson},
            {$0.scene.cameraRig?.p01AnchoredTransitions=false}, {$0.scene.cameraRig?.observesCloth=true},
            {$0.scene.cameraRig?.overviewControlSelected=true}, {$0.scene.cameraRig?.p01RollingShot=1}
        ]
        for mutate in changes {
            let vm=VM()
            let page=FreePlayPageUpdates(vm,daily:true)
            vm.isAimTableDragging=true
            mutate(vm)
            var seen=0
            let token=page.objectWillChange.sink { seen += 1 }
            withExtendedLifetime((page,token)) {
                vm.aim()
                precondition(seen==3)
            }
        }
        weak var released:VM?
        do {
            let vm=VM()
            released=vm
            let direct=FreePlayPageUpdates(vm)
            precondition(direct.objectWillChange === vm.objectWillChange && direct.model === vm)
            let daily=FreePlayPageUpdates(vm,daily:true)
            vm.isAimTableDragging=true
            var page=0, original=0
            let a=daily.objectWillChange.sink { page += 1 }
            let b=vm.objectWillChange.sink { original += 1 }
            let c=vm.$freeAimDir.dropFirst().sink { [weak vm] _ in vm?.other=42 }
            withExtendedLifetime((a,b,c,daily,direct)) {
                vm.probe()
                precondition(original==2 && page==1 && vm.other==42)
                vm.isAimTableDragging=false
                vm.probe()
                precondition(original==5 && page==4)
            }
        }
        precondition(released==nil)
        print("new camera exclusions 6/6; direct publisher identity, nested change, end, model release passed")
    }
}
'''
if '--verify-source' in sys.argv:
    assert hashlib.sha256(s.encode()).hexdigest()==json.loads((base/'scope.json').read_text())['program']
    print('production routing matches the verified Swift 6 test')
    sys.exit(0)
out.mkdir(parents=True,exist_ok=True)
(out/'scope.swift').write_text(s)
subprocess.run(['swiftc','-swift-version','6','-O','-DDEBUG','-parse-as-library',str(out/'scope.swift'),'-o',str(out/'scope')],check=True)
actual=subprocess.check_output([str(out/'scope')],text=True)
print(actual)
(base/'scope.json').write_text(json.dumps(dict(program=hashlib.sha256(s.encode()).hexdigest(),result=actual.strip()),indent=2)+'\n')
