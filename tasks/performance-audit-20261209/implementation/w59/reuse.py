"""One new diagnostic only, for native cross-launch pixel drift and remount costs. Never issue a second drag."""
import os,sys,json,subprocess,shutil,difflib,hashlib,time,plistlib
from pathlib import Path
sys.path.insert(0,'scripts')
import mac_mini_queue as q
h=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
root=Path((home/'run.txt').read_text().strip())
work=root/'work'
e=root/'evidence'
src=work/'source'
out=home/'reuse'
read=lambda p:json.loads(p.read_bytes())
assert read(root/'run.json')['hold'] and read(root/'run.json')['task']=='w59-native'
assert read(home/'baseline/state.json')['cached']==False and read(home/'cached/state.json')['cached']
assert (home/'cached/after.txt').read_bytes()==(home/'baseline/before.txt').read_bytes()
assert shutil.disk_usage(home).free>3*1024**3
out.mkdir()
s='CuePhys/Core/Scene/AngleSceneView.swift'
v='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
frozen={**read(e/'before.json'),**read(e/'delta.json')}
assert q.working_files(src,q.ROOTS)==frozen
changes=''
for key in [s,v]:
    old=(src/key).read_text()
    if key==s:
        b=old[:old.index('    func run(_ model:PositionPlayViewModel,toggle:')]+(h/'Reuse.swift.in').read_text()+old[old.index('    private weak var liveModel: PositionPlayViewModel?'):]
    else:
        b=old.replace('    @State private var showsPlacementHint = false','    @State private var highlight59 = false\n    @State private var showsPlacementHint = false')
        b=b.replace('cachesHighlight: Follow51.cached &&','cachesHighlight: highlight59 &&')
        b=b.replace('await Follow51.shared.run(vm) { toggleDailyCamera() }','''await Follow51.shared.run(vm,toggle: { toggleDailyCamera() },cache: { highlight59=$0 },select: { key in
                    if let node=vm.scene.allBallNodes[key] { handleTargetTap(node) }
                })''')
        assert b.count('highlight59')==3
    changes+=''.join(difflib.unified_diff(old.splitlines(True),b.splitlines(True),'a/'+key,'b/'+key))
    (src/key).write_text(b)
(out/'diagnostic.patch').write_text(changes)
subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',s,v],cwd=src,check=True)
cmd=read(e/'common.json')+['TEST_ACTION=build-for-testing','TEST_LOG='+str(out/'build.log'),'TEST_JUNIT='+str(out/'build.xml')]
(out/'cmd.json').write_text(json.dumps(cmd))
with (out/'make.log').open('w')as log:subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT,check=True)
print('Native scope built')
