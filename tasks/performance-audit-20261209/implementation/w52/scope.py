"""Exercise the changed transitions with real Combine and the W47 camera/preference stubs."""
from pathlib import Path
import sys,subprocess,json,hashlib
base=Path(__file__).resolve().parent
sys.path.insert(0,str(base.parent/'w50'))
from patch import vm,page
from route import route
out=Path(sys.argv[1]);out.mkdir(exist_ok=True)
p=Path(page).read_text()
v=route(Path(vm).read_text())
owner=p[p.index('private final class FreePlayPageUpdates'):p.index('// Only the gain')]
scope=v[v.index('    // MARK: - Daily table observation'):v.index('    // MARK: - Aim mode')]
busy=v[v.index('    var isAdjustingShot:'):v.index('    @Published private(set) var isComputing')]
fields=[]
for name in ('freeAimDir','freeAimContact','closeupSnapshot','isComputing','isFeasible'):
    i=v.index('    @Published private(set) var '+name)
    fields.append(v[i:v.index('\n    }',i)+6])
tpl=(base.parent/'w46/route.swift.in').read_text()
s=tpl.split('@main struct Test')[0].replace('/*owner*/',owner).replace('/*scope*/',scope).replace('/*fields*/',busy+'\n'.join(fields))
s=s.replace('struct Scene {','''enum View { case firstPerson, thirdPerson }
struct Rig {
    var playerView=View.firstPerson
    var p01AnchoredTransitions=true, observesCloth=false, overviewControlSelected=false
    var p01RollingShot:Int?
}
struct Scene {
    var cameraRig: Rig? = Rig()''')
s+=tpl[tpl.index('@main struct Test'):tpl.index('        ]\n        var cases')]+''',
            {$0.scene.cameraRig=nil}, {$0.scene.cameraRig?.playerView = .thirdPerson},
            {$0.scene.cameraRig?.p01AnchoredTransitions=false}, {$0.scene.cameraRig?.observesCloth=true},
            {$0.scene.cameraRig?.overviewControlSelected=true}, {$0.scene.cameraRig?.p01RollingShot=1}
        ]
        for id in -2..<changes.count {
            let vm=VM()
            let owner=FreePlayPageUpdates(vm,daily:id != -2)
            var raw=0,page=0
            let a=vm.objectWillChange.sink {raw+=1}
            let b=owner.objectWillChange.sink {page+=1}
            withExtendedLifetime((a,b,owner)) {
                vm.flags(false)
                vm.isAimTableDragging=true
                if id>=0 {changes[id](vm)}
                let p=page,r=raw
                let local=id == -1 && CommandLine.arguments.count==1
                for i in 0..<10 {
                    vm.flags(i%2==0)
                    precondition(vm.isComputing == (i%2==0) && vm.isFeasible == (i%2 != 0))
                    if local {
                        precondition(vm.shotControlsBusy && !vm.showsShotComputationStatus)
                    }
                }
                precondition(raw-r==20 && page-p==(local ? 0:20))
                let k=page
                vm.other=42
                vm.isAimTableDragging=false
                let adjusting=vm.isPowerDragging || vm.isAimWheelDragging
                precondition(vm.shotControlsBusy==adjusting && !vm.showsShotComputationStatus && vm.isFeasible)
                vm.flags(true)
                precondition(vm.shotControlsBusy && vm.showsShotComputationStatus == (!adjusting) && !vm.isFeasible)
                vm.flags(false)
                precondition(page-k==6 && vm.shotControlsBusy==adjusting && vm.isFeasible)
            }
        }
        print("22 switch contexts, 20 changed publishes each, release and post-release passed")
    }
}
'''
f=out/'scope.swift'
f.write_text(s.replace('Pref(active:true) }\n,','Pref(active:true) },'))
binary=out/'scope'
subprocess.run(['swiftc','-swift-version','6','-DDEBUG','-O','-parse-as-library',str(f),'-o',str(binary)],check=True)
data={'source':hashlib.sha256(f.read_bytes()).hexdigest(),'results':{}}
for mode in ('','-dailyLayout.probe','-v63.cameraDiagnostics'):
    data['results'][mode or 'normal']=subprocess.check_output([str(binary)]+([mode] if mode else []),text=True).strip()
(base/'scope.json').write_text(json.dumps(data,indent=1)+'\n')
print(data)
