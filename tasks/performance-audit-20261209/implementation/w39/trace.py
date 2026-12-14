"""One instrumented first-person onset using the isolated F1 bundle."""
import sys, shutil
from pathlib import Path
a,b=map(Path,sys.argv[1:])
b.mkdir()
for f in ['probe.py','args.json','projection.swift','run.py']:
    shutil.copyfile(a/f,b/f)
shutil.copyfile(__file__,b/'setup.py')
for name in ['Surface.swift','LampMotion.swift']:
    s=(a/name).read_text()
    def replace(x,y):
        global s
        assert s.count(x)==1, x
        s=s.replace(x,y)
    replace('import QuartzCore','''import QuartzCore
import os.signpost
private let wakeLog39 = OSLog(subsystem:"com.youbilliards.lampmotion1212",category:.pointsOfInterest)''')
    replace('let id=serial','''let id=serial
        if trace {
            let marker=CACurrentMediaTime()
            os_signpost(.event,log:wakeLog39,name:"WakeFrame","seq %{public}d",Int32(id))
            LampMotion.shared.log(["k":"mark","seq":id,"t":marker,"end":CACurrentMediaTime()])
        }''')
    replace('let pass=MTLRenderPassDescriptor()','''if trace {cmd.label="Wake39-"+String(id)}
        let pass=MTLRenderPassDescriptor()''')
    if name=='LampMotion.swift':
        replace('for i in 0...72','for i in 0...6')
        replace('if i==72 {','if i==6 {')
        replace('"Live-"+String(ProcessInfo.processInfo.processIdentifier)','"WakeTrace39"')
        i=s.index('if n==1 {compare38(v)')
        j=s.index('\n            }\n            return',i)
        s=s[:i]+'self.finish("complete")'+s[j:]
    (b/name).write_text(s)
d=(a/'device.py').read_text().split("try:\n    for key in")[0]
(b/'device.py').write_text(d+'''try:
    import shutil
    unlocked()
    trace=Path(os.environ['QIUJI_TEST_WORK']).resolve()/'first.trace'
    cmd=['xcrun','xctrace','record','--device',uid,'--template','Metal System Trace','--instrument','Points of Interest','--time-limit','22s','--output',str(trace),'--launch','--',bid,*args]
    (ev/'trace-cmd.json').write_text(json.dumps(cmd))
    print("trace once",flush=True)
    try:
        with (ev/'trace.log').open('w') as log:
            res=subprocess.run(cmd,stdout=log,stderr=subprocess.STDOUT,timeout=160)
        print('trace exit',res.returncode,flush=True)
        if trace.exists():shutil.move(str(trace),ev/trace.name)
    finally:
        dest=ev/'T1'
        device('pull.txt','copy from',domain+['--source','Documents/WakeTrace39','--destination',str(dest)],70,False)
    res.check_returncode()
    started=json.loads((dest/'started.json').read_text())
    done=json.loads((dest/'done.json').read_text())
    print(started,done,flush=True)
    assert done['pid']==started['pid'] and not started['legacy'] and done['status']=='complete'
    data=json.loads((dest/'motion.json').read_text())['events']
    print('inputs, markers, drawables, receipts',*[sum(x['k']==k for x in data) for k in ['input','mark','get','on']],flush=True)
    assert sum(x['k']=='input' for x in data)==6
finally:
    device('remove.txt','uninstall app',[bid],40)
    original('after.txt')
''')
