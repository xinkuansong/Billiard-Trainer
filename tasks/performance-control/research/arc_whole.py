"""Screen transverse-distance rejection independent of the line-quadratic trial."""
from whole import det,test,q,here,fixture,write
from whole_retry import ui,partial
import arc,whole,sys,os,subprocess,shutil
from pathlib import Path
if not __debug__:raise RuntimeError('assertions required')
selector='CuePhysTests/WholeArcTests/testWholeSolveForHeldAim'
def instrument(s):
    begin=s.index('    static func ballCircularCushionTime(')
    end=s.index('    // MARK: - Helper Methods',begin)
    old=s[begin:end]
    head=old[:old.index(' -> Float? {')+len(' -> Float? {')]
    branch=arc.delta(old)
    assert old.strip() in arc.target() and branch.strip() in arc.target()
    call='(p:p,v:v,a:a,arc:arc,R:R,maxTime:maxTime,pockets:pockets,useReachBound:useReachBound)'
    extra='    static var arcTrial = false\n    static var arcCalls = 0\n'+head
    extra+='\n        arcCalls += 1\n        if arcTrial { return trialArc'+call+' }\n        return originalArc'+call+'\n    }\n'
    extra+=old.replace('func ballCircularCushionTime','func originalArc')+branch.replace('func ballCircularCushionTime','func trialArc')
    return s[:begin]+extra+s[end:]
def generate():
    tape=fixture().replace('WholeRailTests','WholeArcTests').replace('railTrial','arcTrial').replace('railCalls','arcCalls').replace('whole-rail','whole-arc')
    assert tape.count('func test')==1 and tape.count('arcCalls')>=2
    return {det:instrument(Path(det).read_text()),test:Path(test).read_text()+'\n'+tape,ui:partial()}
def main():
    changes=generate()
    for k,s in changes.items():
        subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG','-'],input=s,text=True,check=True)
    if sys.argv[1:]==['check']:print('Swift parse OK',selector);return
    assert len(sys.argv)==4 and sys.argv[1]=='submit'
    work,ev=[Path(os.environ['QIUJI_TEST_'+k]).resolve()for k in ('WORK','EVIDENCE')]
    assert work.parent==ev.parent and shutil.disk_usage(work).free>6.5*2**30
    for f in ('whole.py','whole.swift.in','whole_retry.py','arc.py','arc.swift.in','arcbench.swift.in','arc_whole.py','whole_score.py','rail.py'):
        shutil.copyfile(here/f,ev/f)
    frozen=whole.bundle(changes,work,ev,generate,selector)
    cmd=[sys.executable,'-B','scripts/mac_mini_queue.py','submit','--bundle',str(frozen),'--task','whole-arc','--job-id',sys.argv[2],
         '--test',selector,'--ssh-option','ControlPath='+sys.argv[3],'--ssh-option','BatchMode=yes']
    write(ev/'argv.json',cmd)
    with (ev/'submit.log').open('w') as log:
        subprocess.run(cmd,stdout=log,stderr=subprocess.STDOUT,check=True)
if __name__=='__main__':main()
