"""Screen residual-band rejection independent of the line-quadratic trial."""
from whole import det,test,q,here,fixture,write
from whole_retry import ui,partial
import positive,whole,sys,os,subprocess,shutil
from pathlib import Path
if not __debug__:raise RuntimeError('assertions required')
selector='CuePhysTests/WholePairTests/testWholeSolveForHeldAim'
def instrument(s):
    begin=s.index('    static func ballBallCollisionTime(\n        p1: SIMD3<Double>')
    end=s.index('    // MARK: - Ball-Linear Cushion Collision',begin)
    old=s[begin:end]
    head=old[:old.index(' -> Float? {')+len(' -> Float? {')]
    branch=positive.delta(old)
    assert old.strip() in positive.target() and branch.strip() in positive.target()
    call='(p1:p1,p2:p2,v1:v1,v2:v2,a1:a1,a2:a2,R:R,maxTime:maxTime)'
    extra='    static var pairTrial = false\n    static var pairCalls = 0\n'+head
    extra+='\n        pairCalls += 1\n        if pairTrial { return trialPair'+call+' }\n        return originalPair'+call+'\n    }\n'
    extra+=old.replace('func ballBallCollisionTime','func originalPair')+branch.replace('func ballBallCollisionTime','func trialPair')
    extra+='    '+(here/'positive.swift.in').read_text()+'\n'
    return s[:begin]+extra+s[end:]
def generate():
    tape=fixture().replace('WholeRailTests','WholePairTests').replace('railTrial','pairTrial').replace('railCalls','pairCalls').replace('whole-rail','whole-pair')
    assertion='XCTAssertGreaterThan(CollisionDetector.pairCalls,0)'
    assert tape.count(assertion)==1
    tape=tape.replace(assertion,'if layout.onTable.count==1 { XCTAssertEqual(CollisionDetector.pairCalls,0) } else { '+assertion+' }')
    assert tape.count('func test')==1 and tape.count('pairCalls')>=2
    return {det:instrument(Path(det).read_text()),test:Path(test).read_text()+'\n'+tape,ui:partial()}
def main():
    changes=generate()
    for k,s in changes.items():
        subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG','-'],input=s,text=True,check=True)
    if sys.argv[1:]==['check']:print('Swift parse OK',selector);return
    assert len(sys.argv)==4 and sys.argv[1]=='submit'
    work,ev=[Path(os.environ['QIUJI_TEST_'+k]).resolve()for k in ('WORK','EVIDENCE')]
    assert work.parent==ev.parent and shutil.disk_usage(work).free>6.5*2**30
    for f in ('whole.py','whole.swift.in','whole_retry.py','arc.py','positive.py','positive.swift.in','positivebench.swift.in','pair_whole.py','whole_score.py','rail.py'):
        shutil.copyfile(here/f,ev/f)
    frozen=whole.bundle(changes,work,ev,generate,selector)
    cmd=[sys.executable,'-B','scripts/mac_mini_queue.py','submit','--bundle',str(frozen),'--task','whole-pair','--job-id',sys.argv[2],
         '--test',selector,'--ssh-option','ControlPath='+sys.argv[3],'--ssh-option','BatchMode=yes']
    write(ev/'argv.json',cmd)
    with (ev/'submit.log').open('w') as log:
        subprocess.run(cmd,stdout=log,stderr=subprocess.STDOUT,check=True)
if __name__=='__main__':main()
