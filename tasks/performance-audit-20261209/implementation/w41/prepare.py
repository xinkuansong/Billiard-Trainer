"""Stage unchanged E1/F1 with one native pan; do not edit the original project or evidence."""
import difflib,json,hashlib,sys,shutil
from pathlib import Path
home=Path(__file__).resolve().parent
ev,dst=map(Path,sys.argv[1:])
dst.mkdir(exist_ok=True)
prior=json.loads((home.parent/'w39/T1.json').read_text())
assert ev.parent.name==prior['run']
identity=json.loads((ev.parent/'run.json').read_text())['evidence_sha256']
def read(f):
    raw=(ev/f).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==identity[f]
    return raw.decode()
def once(s,a,b):
    assert s.count(a)==1,(a,s.count(a))
    return s.replace(a,b)
for f in ('args.json','projection.swift','Surface.swift'):
    (dst/f).write_text(read(f))
for f in ('gesture.swift','gesture.py','records.swift','device.py'):
    shutil.copyfile(home/f,dst/f)
shutil.copyfile(__file__,dst/'setup.py')
s=read('LampMotion.swift')
s=s[:s.index('        let offset = CACurrentMediaTime()+0.08')]+'''        model41=vm
        log(["k":"armed41","t":CACurrentMediaTime()])
    }
'''+(home/'records.swift').read_text()+s[s.index('    static let shared = LampMotion()'):]
s=s[:s.index('    @MainActor private func step(')]+s[s.index('    @MainActor private func save('):]
assert 'self.step(' not in s and read('Surface.swift').strip() in s
(dst/'LampMotion.swift').write_text(s)
(dst/'probe.py').write_text(read('probe.py')+'\n'+(home/'gesture.py').read_text())
s=read('run.py')
s=once(s,'pristine={',"""ui='CuePhysUITests/V52DailyClearanceUITests.swift'
(src/ui).write_text((src/ui).read_text()+(base/'gesture.swift').read_text())
pristine={""")
s=once(s,'{proj,plist,page,scene,view,ref,rig,vm,close}','{proj,plist,page,scene,view,ref,rig,vm,close,ui}')
s=once(s,"'probe.py','setup.py'","'probe.py','gesture.swift','records.swift','gesture.py','setup.py'")
s=once(s,"'TEST_DESTINATION=generic/platform=iOS','TEST_CODE_COVERAGE=NO','TEST_ACTION=build',","'TEST_DESTINATION=platform=iOS,id='+uid,'ONLY_TESTING=CuePhysUITests/V52DailyClearanceUITests/testWave41Onset','TEST_CODE_COVERAGE=NO','TEST_ACTION=build-for-testing',")
s=once(s,"'SCHEME=CuePhys'","'SCHEME=CuePhysUITour'")
s=once(s,'for i in range(4):','for i in range(2):')
s=once(s,'for _ in range(300):\n        if (ev/', 'for _ in range(180):\n        if (ev/')
s=once(s,"if not code:\n", "if not code:\n        (ev/'buildcmd.json').write_text(json.dumps(cmd))\n")
(dst/'run.py').write_text(s)
patch=''
for f in ['LampMotion.swift','probe.py','run.py','device.py']:
    patch+=''.join(difflib.unified_diff(read(f).splitlines(True),(dst/f).read_text().splitlines(True),fromfile='T1/'+f,tofile='native/'+f))
(home/'native.patch').write_text(patch)
