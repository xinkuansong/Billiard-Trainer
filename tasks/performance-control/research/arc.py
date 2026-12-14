"""Standalone exact X-Z test. SCNVector3 storage is Float, as on iOS."""
from rail import digest,pl,os,score,subprocess,json,sys,here,original
import re
if not __debug__:raise RuntimeError('assertions required')
src=pl.Path('CuePhys/Core/Physics')
def delta(s):
    assert s.count('let reach = hypot(dvx, dvz) * horizon')==1
    guard='if distance > D + reach + roundoff { return nil }'
    assert s.count(guard)==1
    return s.replace('let reach = hypot(dvx, dvz) * horizon','let speed = hypot(dvx, dvz)\n            let reach = speed * horizon').replace(
        guard,guard+'\n            '+(here/'arc.swift.in').read_text().strip())
def read(name,start,end):
    text=original() if name=='CollisionDetector' else (src/(name+'.swift')).read_text()
    return '\n'.join(text.splitlines()[start-1:end])+'\n'
def target():
    for name,h in [('CollisionDetector','3cc684c24121c775dc93bbb12b3402f96c9535b1658e777bcc3abc82fc5876aa'),
                   ('QuarticSolver','f2adc4bf3e6e98f7f2532076b877b2ce4230bdba3a329affcfe9ed7820d81cf2'),
                   ('TableGeometry','a237f75e3cfbd83613b951a2a8c2cf4ac2de2321dbbcf35e9bb3f9674626b3b1')]:
        if name!='CollisionDetector':assert digest(src/(name+'.swift'))==h
    plain=read('CollisionDetector',254,339)
    candidate=delta(plain)
    cg='TableGeometry'
    consts=('innerWidth','sidePocketFilletRadius','sidePocketDiameter','sidePocketRadius','cornerPocketFilletRadius','pocketNoseRestitution','diameter')
    constants='\n'.join(next(line for line in read('BTPhysicsConstants',1,None).splitlines()if 'static let '+k+':' in line)for k in consts)
    prefix=read('QuarticSolver',1,None)+read('CueBallStrike',188,244)+'''
typealias SCNVector3 = SIMD3<Float>
struct Pocket {}
enum TablePhysics {
'''+constants+'\n}\n'+read(cg,145,173)+'}\n'+read(cg,198,353)+'''
func makeArcs(_ y:Float)->[CircularCushionSegment] {
'''+read(cg,373,379)+read(cg,435,467)+'    return circularCushions\n}\n'
    # Count calls in a second copy, never on the measured path.
    program=prefix
    for tag,body in [('Stock',plain),('New',candidate)]:
        program+='enum '+tag+' {\n'+body+'}\n'
        program+='enum Count'+tag+' {\n static var count=0\n'+body.replace('let roots = QuarticSolver.boundedRealRoots(', 'count += 1\n        let roots = QuarticSolver.boundedRealRoots(')+'}\n'
    return program+(here/'arcbench.swift.in').read_text()
def run():
    program=target()
    work,ev=[pl.Path(os.environ['QIUJI_TEST_'+k]) for k in ('WORK','EVIDENCE')]
    assert work.parent==ev.parent
    job=ev/'main.swift';job.write_text(program)
    exe=work/'arc'
    cmd=['xcrun','swiftc','-O','-module-cache-path',str(work/'cache'),str(job),'-o',str(exe)]
    meta=dict(generated=digest(job),command=cmd,swift=subprocess.check_output(['xcrun','swiftc','--version'],text=True))
    (ev/'input.json').write_text(json.dumps(meta,indent=1)+'\n')
    subprocess.run(cmd,check=True)
    raw=json.loads(subprocess.check_output([str(exe)],cwd=work))
    (ev/'raw.json').write_text(json.dumps(raw,indent=1)+'\n')
    summary=score(raw)
    (ev/'score.json').write_text(json.dumps(summary,indent=1)+'\n')
    print(ev,{k:v for k,v in raw.items()if k!='records'},{k:v for k,v in summary.items() if k not in ('gain','drift')})
if __name__=='__main__':
    if sys.argv[1:]==['check']:
        subprocess.run(['xcrun','swiftc','-typecheck','-'],input=target(),text=True,check=True)
    elif len(sys.argv)==1:run()
    else:
        ev=pl.Path(sys.argv[1])
        assert score(json.loads((ev/'raw.json').read_bytes()))==json.loads((ev/'score.json').read_bytes())
        assert (ev/'main.swift').read_text()==target()
        assert digest(ev/'main.swift')==json.loads((ev/'input.json').read_bytes())['generated']
        print('verified',ev)
