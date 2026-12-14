"""Only change the handoff of the drawable immediately after an early aim frame."""
from pathlib import Path
import sys
a,b=map(Path,sys.argv[1:])
assert not (b/'run.txt').exists()
b.mkdir(parents=True,exist_ok=True)
for n in ['probe.py','args.json','projection.swift','run.py']:(b/n).write_bytes((a/n).read_bytes())
(b/'device.py').write_text((a/'device.py').read_text().replace("'F1'","'F2'"))
(b/'setup.py').write_bytes(Path(__file__).read_bytes())
s=original=(a/'Surface.swift').read_text()
def change(x,y):
 global s
 assert s.count(x)==1,x
 s=s.replace(x,y)
change('private var sinceWake=0','private var sinceWake=0\n    private var firstInterval39:Double?')
change('if isPlaying { sinceWake=0 }','if isPlaying { sinceWake=0;firstInterval39=nil }')
change('        issue38(0)','''        if let rate=window?.screen.maximumFramesPerSecond, rate>0 {
            firstInterval39=1/Double(rate)
        }
        issue38(0)
        if previous==serial {firstInterval39=nil}''')
change('core.issue(metal,id,issued,target,trace,sinceWake)','''let interval = sinceWake==2 ? firstInterval39 : nil
        core.issue(metal,id,issued,target,trace,sinceWake,interval)
        if sinceWake==2 {firstInterval39=nil}''')
for fname in ('issue','draw'):
 change('func '+fname+'(_ layer:CAMetalLayer,_ id:Int,_ issued:Double,_ target:Double,_ trace:Bool,_ index:Int)', 'func '+fname+'(_ layer:CAMetalLayer,_ id:Int,_ issued:Double,_ target:Double,_ trace:Bool,_ index:Int,_ interval:Double?)')
change('draw(layer,id,issued,target,trace,index)','draw(layer,id,issued,target,trace,index,interval)')
change('        cmd.present(d)','''        if let interval {
            if trace {rec.log(["k":"minimum39","seq":id,"interval":interval,"t":CACurrentMediaTime()])}
            cmd.present(d,afterMinimumDuration:interval)
        } else {
            cmd.present(d)
        }''')
(b/'Surface.swift').write_text(s)
m=(a/'LampMotion.swift').read_text()
assert m.count(original)==1
(b/'LampMotion.swift').write_text(m.replace(original,s))
