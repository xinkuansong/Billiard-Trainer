"""Test only the changed result forwarding, using Combine and extracted guards and publishers."""
from pathlib import Path
import sys,json,subprocess,hashlib,tempfile,shutil,difflib
from core import changes
h=Path(__file__).resolve().parent
n=h.parent/'w52'
home=Path(sys.argv[1]).resolve()
folder=home/'scope';folder.mkdir(exist_ok=True)
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
page='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
patch=n/'candidate-c.patch'
prior=home.parent/'performance-daily-wave52-20261213/scope/scope.swift'
assert sha(prior)==json.loads((n/'scope.json').read_text())['source']
tpl=prior.read_text()
with tempfile.TemporaryDirectory(dir=folder)as tmp:
    src=Path(tmp)
    for k in [z[6:]for z in patch.read_text().splitlines() if z.startswith('+++ b/')]:
        (src/k).parent.mkdir(exist_ok=True,parents=True)
        shutil.copy2(k,src/k)
    subprocess.run(['/usr/bin/patch','-p1','-s','-f','-i',str(patch)],cwd=src,check=True)
    a,b=[(src/k).read_text()for k in (vm,page)]
    v,p=changes(a,b,probe=False)
    def diff(a,b,k):return ''.join(difflib.unified_diff(a.splitlines(True),b.splitlines(True),'a/'+k,'b/'+k))
    (h/'core-on-w52c.patch').write_text(diff(a,v,vm)+diff(b,p,page))
    (src/vm).write_text(v);(src/page).write_text(p)
    subprocess.run(['xcrun','swiftc','-frontend','-parse',vm,page],cwd=src,check=True)
s=tpl.split('private final class FreePlayPageUpdates')[0]+'''
@MainActor enum FreePlayView { static var coreTemplateEnabled = true }
'''+p[p.index('private final class FreePlayPageUpdates'):p.index('// Only the gain')]
s+=tpl[tpl.index('@MainActor final class PositionPlayViewModel'):tpl.index('// MARK: - Daily table observation')]
s+=v[v.index('    // MARK: - Daily table observation'):v.index('    // MARK: - Aim mode')]
s+=v[v.index('    @Published private(set) var objectPocketed'):v.index('    /// 翻袋备选 ≥2')]
s+='''
    func set(_ value:Bool) {
        cuePocketed=value
        objectPocketed=value
        cutAngleDeg=value ? 22.0 : nil
        statusText=value ? "one" : "two"
    }
}
typealias BankEngineSolution=Int
'''+tpl[tpl.index('@main struct Test'):tpl.index('        for id in -2..<changes.count')]
s+='''
        var contexts=0
        for id in -3..<changes.count {
            let vm=VM()
            FreePlayView.coreTemplateEnabled = id != -3
            let owner=FreePlayPageUpdates(vm,daily:id != -2)
            vm.isAimTableDragging=true
            if id>=0 {changes[id](vm)}
            let eligible=id == -1 && CommandLine.arguments.count == 1
            var raw=0,page=0
            let a=vm.objectWillChange.sink {raw+=1}
            let b=owner.objectWillChange.sink {page+=1}
            withExtendedLifetime((owner,a,b)) {
                vm.set(true)
                precondition(vm.cuePocketed && vm.objectPocketed && vm.cutAngleDeg==22 && vm.statusText=="one")
                vm.set(false)
                precondition(!vm.cuePocketed && !vm.objectPocketed && vm.cutAngleDeg==nil && vm.statusText=="two")
                precondition(raw==8 && page==(eligible ? 0:8))
                let old=page
                vm.other=23
                vm.isAimTableDragging=false
                vm.set(true)
                precondition(page==old+6 && raw==14)
            }
            contexts+=1
        }
        print(contexts,"contexts with 8 changed result publishes, unrelated change, end and 4 post-end publishes")
    }
}
'''
f=folder/'scope.swift';f.write_text(s)
subprocess.run(['xcrun','swiftc','-parse-as-library','-D','DEBUG',str(f),'-o',str(folder/'scope')],check=True)
out={'source':sha(f),'parent':sha(patch),'patch':sha(h/'core-on-w52c.patch')}
for kind,args in [('normal',[]),('debug',['-v63.cameraDiagnostics'])]:
    out[kind]=subprocess.check_output([str(folder/'scope'),*args],text=True).strip()
print(out)
(h/'scope.json').write_text(json.dumps(out,indent=1))
