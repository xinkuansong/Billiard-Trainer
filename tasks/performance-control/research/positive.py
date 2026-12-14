"""Conservative upper-envelope gate against a complete Swift quartic, no scene dependencies."""
from rail import digest,pl,os,score,subprocess,json,sys,here
from arc import read,src
if not __debug__:raise RuntimeError('assertions required')
def delta(plain):
    assert plain.count('let roots = QuarticSolver.solveQuartic(')==1
    guard='if outsideResidualBand(a,b,c,d,e,maxTime) { return nil }'
    return plain.replace('let roots = QuarticSolver.solveQuartic(',guard+'\n        let roots = QuarticSolver.solveQuartic(')
def target():
    assert digest(src/'QuarticSolver.swift')=='f2adc4bf3e6e98f7f2532076b877b2ce4230bdba3a329affcfe9ed7820d81cf2'
    stock=read('CollisionDetector',68,114)
    candidate=delta(stock)+'\n    '+(here/'positive.swift.in').read_text()
    counted='    static var count=0\n'+candidate.replace('if outsideResidualBand(a,b,c,d,e,maxTime) { return nil }','if outsideResidualBand(a,b,c,d,e,maxTime) { count += 1; return nil }')
    common=read('CollisionDetector',348,363)
    return read('QuarticSolver',1,None)+''.join('enum '+name+' {\n'+code+common+'}\n'
        for name,code in [('Stock',stock),('New',candidate),('CountNew',counted)])+(here/'positivebench.swift.in').read_text()
def run():
    program=target()
    work,ev=[pl.Path(os.environ['QIUJI_TEST_'+k]) for k in ('WORK','EVIDENCE')]
    assert work.parent==ev.parent
    job=ev/'main.swift';job.write_text(program)
    exe=work/'pairs'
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
