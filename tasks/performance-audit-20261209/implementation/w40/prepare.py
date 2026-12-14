"""Generate a private six-input G1 from T1, without modifying the original evidence or the app."""
from pathlib import Path
import sys,shutil,hashlib,json,difflib
h=Path(__file__).resolve().parent
src,dest=map(Path,sys.argv[1:])
prior=json.loads((h.parent/'w39/T1.json').read_text())
assert src.resolve().parent.name==prior['run']
identity=json.loads((src.parent/'run.json').read_text())['evidence_sha256']
def read(f):
    b=(src/f).read_bytes()
    assert hashlib.sha256(b).hexdigest()==identity[f]
    return b.decode()
dest.mkdir()
for f in ['args.json','run.py','projection.swift','probe.py','device.py']:
    (dest/f).write_text(read(f))
shutil.copyfile(__file__,dest/'setup.py')
for f in ['Surface.swift','LampMotion.swift']:
    orig=s=read(f)
    def patch(a,b):
        global s
        assert s.count(a)==1,a
        s=s.replace(a,b)
    patch('class Host38:UIView, Projection38 {',(h/'Residency40.swift').read_text()+'''
class Host38:UIView, Projection38 {
    var wake40:WakeLease40?
    private var pending40:WakeLease40?''')
    patch('if isPlaying { sinceWake=0 }','''if isPlaying {
                sinceWake=0
                if trace, window != nil, !isHidden, let ticket=wake40 {
                    pending40=ticket
                    wake40=nil
                    ticket.begin()
                }
            } else {
                pending40?.finish("cancel")
                pending40=nil
            }''')
    patch('core.issue(metal,id,issued,target,trace,sinceWake)','''let ticket=pending40
        pending40=nil
        core.issue(metal,id,issued,target,trace,sinceWake,ticket)''')
    for method in ['issue','draw']:
        k='func '+method+'(_ layer:CAMetalLayer,_ id:Int,_ issued:Double,_ target:Double,_ trace:Bool,_ index:Int)'
        patch(k,k[:-1]+',_ ticket:WakeLease40?)')
    patch('draw(layer,id,issued,target,trace,index)','draw(layer,id,issued,target,trace,index,ticket)')
    for reason in ['resources','drawable']:
        k='rec.log(["k":"failed","t":t,"seq":id,"why":"'+reason+'"])'
        patch(k,'ticket?.finish("'+reason+'");'+k)
    patch('cmd.addCompletedHandler { buf in','''cmd.addCompletedHandler { buf in
            ticket?.finish("completed")''')
    if f=='LampMotion.swift':
        patch('        origin=seed\n        arm(vm,0)','''        origin=seed
        v.wake40=WakeLease40.make(v,vm.scene)
        arm(vm,0)''')
        (h/'G1.patch').write_text(''.join(difflib.unified_diff(orig.splitlines(True),s.splitlines(True),fromfile='T1/'+f,tofile='G1/'+f)))
    (dest/f).write_text(s)
