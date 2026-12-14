"""Generate, compile and compare the two variants inside a managed tiny Swift job."""
import pathlib as pl, statistics as st, math, os, sys, hashlib, json, subprocess
if not __debug__: raise RuntimeError('assertions required')
here=pl.Path(__file__).resolve().parent
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def original():
    from integrate import oldfile
    s=oldfile()
    assert hashlib.sha256(s.encode()).hexdigest()=='3cc684c24121c775dc93bbb12b3402f96c9535b1658e777bcc3abc82fc5876aa'
    return s
def score(values):
    rows=values['records']
    assert len(rows)==48
    gain,drift,arms=[],[],{'A':[],'B':[]}
    for i in range(12):
        batch=rows[i*4:i*4+4]
        assert ''.join(v['tag'] for v in batch)==('ABNA' if i%2==0 else 'BAAN')
        a,b,n,a2=[e['ms'] for e in (batch if i%2==0 else [batch[1],batch[0],batch[3],batch[2]])]
        gain.append(100*(1-b/a))
        drift.append(100*abs(1-n/a2))
        for arm,x in zip('AB',(a,b)): arms[arm].append(x)
    p95={k:sorted(v)[math.ceil(.95*len(v))-1] for k,v in arms.items()}
    pct=st.median(gain)
    return dict(gain=gain,drift=drift,mediansMS={k:st.median(v) for k,v in arms.items()},
        medianPct=pct,driftPct=st.median(drift),abPct=st.median(gain[::2]),baPct=st.median(gain[1::2]),p95=p95,
        passes=pct>max(5,2*st.median(drift)) and min(st.median(gain[::2]),st.median(gain[1::2]))>0 and p95['B']<=p95['A'])
def run():
    src=original()
    lines=src.splitlines()
    extract=lambda i,j:'\n'.join(lines[i-1:j])+'\n'
    old=extract(166,243)
    assert old.strip().endswith('}') and 'return [(-b - sqrtD)' in old and old.count('static func')==2
    common=extract(361,363)
    new=old.split('        var candidates: [Double] = []')[0]+'        '+(here/'rail.swift.in').read_text().lstrip()+'\n'
    program='import Foundation\n'+''.join('enum '+name+' {\n'+block+common+'}\n'
        for name,block in [('Stock',old),('New',new)])+(here/'railbench.swift.in').read_text()
    work,ev=[pl.Path(os.environ['QIUJI_TEST_'+k]) for k in ('WORK','EVIDENCE')]
    assert work.parent==ev.parent
    job=ev/'main.swift'
    job.write_text(program)
    exe=work/'bench'
    cmd=['xcrun','swiftc','-O','-module-cache-path',str(work/'cache'),str(job),'-o',str(exe)]
    meta=dict(original=hashlib.sha256(src.encode()).hexdigest(),generated=digest(job),command=cmd,swift=subprocess.check_output(['xcrun','swiftc','--version'],text=True))
    (ev/'input.json').write_text(json.dumps(meta,indent=1)+'\n')
    subprocess.run(cmd,check=True)
    raw=json.loads(subprocess.check_output([str(exe)],cwd=work))
    (ev/'raw.json').write_text(json.dumps(raw,indent=1)+'\n')
    summary=score(raw)
    (ev/'score.json').write_text(json.dumps(summary,indent=1)+'\n')
    print(ev,raw['checked'],raw['hits'],{k:v for k,v in summary.items() if k not in ('gain','drift')})
if __name__=='__main__':
    if len(sys.argv)==1:run()
    else:
        ev=pl.Path(sys.argv[1])
        assert score(json.loads((ev/'raw.json').read_bytes()))==json.loads((ev/'score.json').read_bytes())
        assert digest(ev/'main.swift')==json.loads((ev/'input.json').read_bytes())['generated']
        print('verified',ev)
