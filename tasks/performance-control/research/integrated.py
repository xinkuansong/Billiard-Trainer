"""Compare the live detector, untouched, to the previous detector in one simulator binary."""
from pathlib import Path
import json,sys,os,subprocess,shutil
import whole,integrate
from whole_retry import ui,partial
from whole import write,det,test,here
if not __debug__:raise RuntimeError('assertions required')
engine='CuePhys/Core/Physics/EventDrivenEngine.swift'
method='CuePhysTests/WholeIntegratedTests/testWholeSolveForHeldAim'
def selectors(pairs):
    tests={
        'PhysicsEngineTests':[
            'testLinearCushionBothSidesAndTimeBoundaries',
            'testCircularCushionTransverseCrossingsAndGrazing',
            'test_circularCushionReachBoundMatchesOriginalRoots',
            'testArcCCDOrdinaryLowSpeedLostRootRegression',
            'testArcCCDTouchingAndSubMicrosecondAcrossAllArcs',
            'test_bankSolve_typicalBoard_findsEnginePottedSolution',
            'test_kickSolve_typicalBoard_findsEngineContactSolution'],
        'TableGeometryProbeTests':['testTouchingRailContactResolvesAtZeroWithoutReflectingSeparatingBall'],
        'AngleDynamicAssistTests':['testCushionSolversGhostAndLoupeUseActualContactAndKeepIdentity']}
    if pairs:
        tests['PhysicsEngineTests']+=['testBallPairQuarticResidualAndTimeBoundaries',
            'test_ballBall_stun_90degreeRule','test_ballBall_headOn_stun_transfersVelocity']
        tests['AnalyticAimParityTests']=['test_scoreFunction_pointwiseParity']
    rows=[method]
    for cls,names in tests.items():
        s=Path('CuePhysTests/'+cls+'.swift').read_text()
        for name in names:
            assert s.count('func '+name+'(')==1,name
            rows.append('CuePhysTests/'+cls+'/'+name)
    return rows
def engineSource():
    s=Path(engine).read_text()
    assert s.count('CollisionDetector.')==3
    stock=integrate.oldfile()
    # Keep the checkout's detector file byte for byte. Only calls in the isolated engine are routed.
    before=stock[stock.index('struct CollisionDetector {'):].replace('struct CollisionDetector {','private struct BeforeDetector {')
    methods=['ballLinearCushionTime','ballCircularCushionTime','ballBallCollisionTime']
    calls=[]
    for k,(method,args) in enumerate(zip(methods,[
        ['p','v','a','lineNormal','lineOffset','R','maxTime'],
        ['p','v','a','arc','R','maxTime','pockets'],
        ['p1','p2','v1','v2','a1','a2','R','maxTime']])):
        start=stock.index('    static func '+method+'(')
        end=stock.index(' -> Float? {',start)+len(' -> Float? {')
        head=stock[start:end]
        assert 'SCNVector3' in head and head in Path(det).read_text()
        call=method+'('+','.join(x+':'+x for x in args)+')'
        if k==1:call=call[:-1]+',useReachBound:useReachBound)'
        calls.append(head+'\n        if let active {\n            active.n'+str(k)+' += 1\n'
                     '            if active.before { return BeforeDetector.'+call+' }\n'
                     '        }\n        return CollisionDetector.'+call+'\n    }\n')
    return (s.replace('CollisionDetector.','DetectorProbe.')+'\n'+before+'''
final class DetectorProbe {
    static var active: DetectorProbe?
    let before: Bool
    var n0=0, n1=0, n2=0
    var counts: [Int] { [n0,n1,n2] }
    init(_ before: Bool) { self.before=before }
'''+''.join(calls)+'}\n')
def trial():
    s=whole.fixture().replace('WholeRailTests','WholeIntegratedTests').replace('whole-rail','whole-integrated')
    s=s.replace('let n:Int; let pred:ShotPrediction','let n:[Int]; let pred:ShotPrediction')
    s=s.replace('CollisionDetector.railTrial = !old\n            CollisionDetector.railCalls = 0',
        'let probe = DetectorProbe(old)\n            DetectorProbe.active = probe\n            defer { DetectorProbe.active = nil }')
    s=s.replace('            XCTAssertGreaterThan(CollisionDetector.railCalls,0)',
        '''            XCTAssertGreaterThan(probe.n0,0)
            XCTAssertGreaterThan(probe.n1,0)
            if layout.onTable.count==1 { XCTAssertEqual(probe.n2,0) } else { XCTAssertGreaterThan(probe.n2,0) }''')
    s=s.replace('CollisionDetector.railCalls','probe.counts').replace('defer { CollisionDetector.railTrial = false }','XCTAssertNil(DetectorProbe.active)')
    s=s.replace('"calls":a.n,','"calls":a.n.reduce(0,+),"byType":a.n,')
    marker='        let report:[String:Any]=['
    assert s.count(marker)==1
    s=s.replace(marker,(here/'order.swift.in').read_text()+'\n'+marker+'"orders":orders,')
    assert 'CollisionDetector.' not in s and 'let n:[Int]' in s and '"byType":a.n' in s
    return s
def generate():
    integrate.source()
    return {engine:engineSource(),test:Path(test).read_text()+'\n'+trial(),ui:partial()}
def main():
    changes=generate()
    pairs='outsideResidualBand' in Path(det).read_text()
    selection=selectors(pairs)
    for body in changes.values():
        subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG','-'],input=body,text=True,check=True)
    if sys.argv[1:]==['check']:
        print('Verified simulator source composition',len(selection),'methods, pairs',pairs);return
    assert len(sys.argv)==4 and sys.argv[1]=='submit'
    work,ev=[Path(os.environ['QIUJI_TEST_'+k]).resolve()for k in ('WORK','EVIDENCE')]
    assert work.parent==ev.parent and shutil.disk_usage(work).free>6.5*2**30
    for f in ('integrated.py','integrate.py','whole.py','whole_retry.py','whole.swift.in','whole_score.py','receipt.py','order.swift.in'):
        shutil.copyfile(here/f,ev/f)
    for key in [det,engine,test,ui,str(integrate.test)]:
        shutil.copyfile(key,ev/('live-'+Path(key).name))
    frozen=whole.bundle(changes,work,ev,generate,method)
    orig=whole.read(ev/'before.json')
    for key in [det,engine,test,ui,str(integrate.test)]:
        assert whole.q.digest(ev/('live-'+Path(key).name))==orig[key]['sha256']
    cmd=[sys.executable,'-B','scripts/mac_mini_queue.py','submit','--bundle',str(frozen),
        '--task','whole-integrated','--job-id',sys.argv[2],'--ssh-option','ControlPath='+sys.argv[3],'--ssh-option','BatchMode=yes']
    for selector in selection:cmd+=['--test',selector]
    write(ev/'argv.json',cmd)
    with (ev/'submit.log').open('w') as out:
        subprocess.run(cmd,stdout=out,stderr=subprocess.STDOUT,check=True)
if __name__=='__main__':main()
