"""Verify the live detector against the isolated test arm; run only the added boundary tests locally."""
from pathlib import Path
import re,os,subprocess,sys,json,hashlib
if not __debug__:raise RuntimeError('assertions required')
base='c9a35029451b7648a63532272dfed29173fceeea'
det=Path('CuePhys/Core/Physics/CollisionDetector.swift')
test=Path('CuePhysTests/PhysicsEngineTests.swift')
def oldfile():return subprocess.check_output(['git','show',base+':'+str(det)]).decode()
def sha(b):return hashlib.sha256(b).hexdigest()
def between(s,a,b):return s[s.index(a):s.index(b,s.index(a))]
def semantic(s):
    return '\n'.join(v.rstrip()for v in s.splitlines() if v.strip() and not v.lstrip().startswith('//'))
def source():
    live=det.read_text()
    origin=oldfile()
    assert sha(origin.encode())=='3cc684c24121c775dc93bbb12b3402f96c9535b1658e777bcc3abc82fc5876aa'
    a='    static func ballLinearCushionTime(\n        p: SIMD3<Double>'
    b='    // MARK: - Ball-Circular Cushion Collision'
    line=between(live,a,b)
    harness=Path('output/local-test-runs/2fe2253704af41af9f142edffde0e3e7/evidence/CollisionDetector.swift').read_text()
    measured=between(harness,'    static func directRail(',b).replace('func directRail','func ballLinearCushionTime')
    assert semantic(line)==semantic(measured)
    reduced=origin.replace(between(origin,a,b),line)
    marker='    static func ballCircularCushionTime('
    end='    // MARK: - Helper Methods'
    arc=between(live,marker,end)
    target=Path('output/local-test-runs/bb27733755b248c8a449a2cffbe8e3cd/evidence/CollisionDetector.swift').read_text()
    measured=between(target,'    static func trialArc(',end).replace('func trialArc','func ballCircularCushionTime')
    assert semantic(arc)==semantic(measured)
    reduced=reduced.replace(between(origin,marker,end),arc)
    count=2
    if 'outsideResidualBand' in live:
        count=3
        marker='    static func ballBallCollisionTime(\n        p1: SIMD3<Double>'
        end='    // MARK: - Ball-Linear Cushion Collision'
        pair=between(live,marker,end)
        other=Path('output/local-test-runs/0670743271f4420797accc9c42842c19/evidence/CollisionDetector.swift').read_text()
        measured=between(other,'    static func trialPair(',end).replace('func trialPair','func ballBallCollisionTime')
        assert re.sub(r'\s','',semantic(pair))==re.sub(r'\s','',semantic(measured))
        reduced=reduced.replace(between(origin,marker,end),pair)
        assert sha((det.parent/'QuarticSolver.swift').read_bytes())=='f2adc4bf3e6e98f7f2532076b877b2ce4230bdba3a329affcfe9ed7820d81cf2'
    assert reduced==live
    from arc import target as geometry
    prefix=geometry().split('enum Stock {')[0]
    prefix+=Path('CuePhys/Core/Scene/BTSceneConstants.swift').read_text()
    # Float layout and constants as in the iOS test. Use XCTest from the host SDK.
    method='testLinearCushionBothSidesAndTimeBoundaries'
    cases=between(test.read_text(),'    func '+method+'(', '    func test_circularCushionReachBoundMatchesOriginalRoots')
    assert cases.count('    func test')==count
    return ('import XCTest\n'+prefix+'\n'+live.replace('import SceneKit','')+
            '\nfinal class PhysicsEngineTests: XCTestCase {\n    private let R = TablePhysics.diameter / 2\n'+cases+
            '}\nlet suite = XCTestSuite(forTestCaseClass: PhysicsEngineTests.self)\nsuite.run()\n'
            'guard let run=suite.testRun, run.executionCount == '+str(count)+', run.hasSucceeded else { exit(1) }\n'
            'print("XCTest",run.executionCount,run.failureCount)\n')
def run():
    work,ev=[Path(os.environ['QIUJI_TEST_'+k])for k in ('WORK','EVIDENCE')]
    job=ev/'main.swift';job.write_text(source())
    hashes={str(k):sha(k.read_bytes()) for k in (det,test,job)}
    (ev/'input.json').write_text(json.dumps(hashes,indent=2)+'\n')
    developer=Path(subprocess.check_output(['xcrun','--sdk','macosx','--show-sdk-platform-path'],text=True).strip())/'Developer'
    flags=['-F',str(developer/'Library/Frameworks'),'-I',str(developer/'usr/lib'),'-L',str(developer/'usr/lib')]
    for path in ('Library/Frameworks','usr/lib','Library/PrivateFrameworks'):
        flags.extend(['-Xlinker','-rpath','-Xlinker',str(developer/path)])
    subprocess.run(['xcrun','--sdk','macosx','swiftc','-O',*flags,'-module-cache-path',str(work/'cache'),str(job),'-o',str(work/'check')],check=True)
    subprocess.run([str(work/'check')],check=True)
if __name__=='__main__':run()
