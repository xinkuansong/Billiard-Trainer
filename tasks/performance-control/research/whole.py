"""Build an isolated queue snapshot with a single test, no live checkout edits."""
import json,sys,os,hashlib,pathlib,subprocess,shutil
from pathlib import Path
if not __debug__:raise RuntimeError('assertions required')
sys.path.insert(0,'scripts')
import mac_mini_queue as q
here=Path(__file__).resolve().parent
det='CuePhys/Core/Physics/CollisionDetector.swift'
test='CuePhysTests/PhysicsPerformanceTests.swift'
selector='CuePhysTests/WholeRailTests/testWholeSolveForHeldAim'
def read(p):return json.loads(p.read_bytes())
def write(p,v):p.write_text(json.dumps(v,sort_keys=True,indent=1)+'\n')
def detector(s):
    start=s.index('    static func ballLinearCushionTime(\n        p: SIMD3<Double>')
    end=s.index('    // MARK: - Ball-Circular Cushion Collision',start)
    old=s[start:end]
    prefix=old[:old.index(' -> Float? {')+len(' -> Float? {')]
    branch=old[:old.index('        var candidates: [Double] = []')]+'        '+(here/'rail.swift.in').read_text().lstrip()+'\n'
    call='(p:p,v:v,a:a,lineNormal:lineNormal,lineOffset:lineOffset,R:R,maxTime:maxTime,positionUncertainty:positionUncertainty)'
    return (s[:start]+'    static var railTrial = false\n    static var railCalls = 0\n'+prefix+
        '\n        railCalls += 1\n        if railTrial { return directRail'+call+' }\n        return stockRail'+call+'\n    }\n'+
        old.replace('func ballLinearCushionTime','func stockRail')+
        branch.replace('func ballLinearCushionTime','func directRail')+s[end:])
def fixture():
    old=Path('output/performance-daily-wave35-20261212/solve/test.txt')
    path=Path('output/performance-daily-wave71-20261214/device/B1/state.json')
    assert q.digest(old)=='5edbd18f1fdd8eb0414afaaaadac5162aa4a3c3babde0055cdf84446087aa7d8'
    assert q.digest(path)=='7299f8c4b3250a06482a6346bf4f9c97998fb9626ec78b9890ba570377f309e1'
    tx=old.read_text().replace('ContinuousAimWorker35Tests','WholeRailTests')
    s=read(path)
    board=s['samples'][1]['board']
    assert len(board)==16 and s['samples'][1]['velocity']==2 and s['samples'][1]['phase']=='preInput'
    assert all(m['board']==board for m in s['samples'])
    poses=[v['free']for v in s['results71']if v['g']<85]
    assert len(set(map(tuple,poses)))==len(poses)==25 and poses[-1]==s['results71'][-1]['free']
    payload=(here/'whole.swift.in').read_text().replace('ARCHIVE_MAP','['+json.dumps(board,sort_keys=True)[1:-1]+']').replace('ARCHIVE_FREE',json.dumps(poses))
    return tx[:tx.index('        let fixture = fixtures[0]')]+'        '+payload.lstrip()+'\n'+tx[tx.index('    private func w12Optional'):]
def source():
    assert q.digest(Path(det))=='3cc684c24121c775dc93bbb12b3402f96c9535b1658e777bcc3abc82fc5876aa'
    return {det:detector(Path(det).read_text()),test:Path(test).read_text()+'\n'+fixture()}
def prepare():
    code=source()
    for text in code.values():
        subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG','-'],input=text,text=True,check=True)
    return code
def bundle(code,work,evidence,make_source=None,method=selector):
    src=work/'isolated'
    assert not src.exists()
    before=q.working_files(Path.cwd(),q.ROOTS)
    for k,r in before.items():
        t=src/k
        t.parent.mkdir(exist_ok=True,parents=True)
        q.copy_file(Path(k),t)
        t.chmod(0o755 if r['executable'] else 0o644)
    assert q.working_files(src,q.ROOTS)==before==q.working_files(Path.cwd(),q.ROOTS)
    assert code==(make_source or source)()
    write(evidence/'before.json',before)
    for key,txt in code.items():
        (src/key).write_text(txt)
        (evidence/Path(key).name).write_text(txt)
    after=q.working_files(src,q.ROOTS)
    assert set(k for k in after if before[k]!=after[k])==set(code)
    # Only the private copy is quiescent. No writes to it after this point.
    bundle=work/'queue'
    q.snapshot(src,bundle,dirty=True,quiescent=True)
    manifest=q.verify(bundle)
    assert manifest['files']==after
    write(evidence/'manifest.json',manifest)
    print(manifest['snapshot_id'],method,flush=True)
    return bundle
if __name__=='__main__':
    changes=prepare()
    if sys.argv[1:]==['check']:
        print('Swift parse OK',list(changes))
    elif len(sys.argv)==4 and sys.argv[1]=='submit':
        work,ev=[Path(os.environ['QIUJI_TEST_'+k]).resolve()for k in ('WORK','EVIDENCE')]
        assert work.parent==ev.parent and shutil.disk_usage(work).free>6.5*2**30
        for f in ('whole.py','whole.swift.in','rail.swift.in'):
            shutil.copyfile(here/f,ev/f)
        frozen=bundle(changes,work,ev)
        cmd=[sys.executable,'-B','scripts/mac_mini_queue.py','submit','--bundle',str(frozen),'--task','whole-rail','--job-id',sys.argv[2],
             '--test',selector,'--ssh-option','ControlPath='+sys.argv[3],'--ssh-option','BatchMode=yes']
        write(ev/'argv.json',cmd)
        with (ev/'submit.log').open('w') as out:
            subprocess.run(cmd,stdout=out,stderr=subprocess.STDOUT,check=True)
    else:raise RuntimeError('use check or submit JOB SOCKET')
