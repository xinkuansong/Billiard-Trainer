"""Verify sealed runs, compare each arm at matched positions within each segment."""
from pathlib import Path
import sys
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'workload'))
from report12 import read,source,np,json,stats,hashlib

first='b4b0306a832f46f3b9936c6bb6767dd4'
def analyze(job,reference,arms,extra):
    p=source(job)
    x=read(p/'sweep-time.json')
    y=read(p/'sweep-validate.json')
    images=read(p/'images.json')
    assert (p/'W.metal').read_bytes()==(p/'L.metal').read_bytes()
    old=source(reference)
    t=read(old/'sweep-time.json')
    assert hashlib.sha256((p/'frames.bin').read_bytes()).hexdigest()==x['balls']
    if job==first:
        assert x['balls']==t['balls'] and (p/'W.metal').read_bytes()==(old/'W.metal').read_bytes()
    else:
        a,b=[np.fromfile(h/'frames.bin','<f4').reshape(24,16,4) for h in (p,old)]
        for u,v in zip(a,b):
            assert np.array_equal(u[u[:,3]>0],v[v[:,3]>0])
        assert np.all(a[12:,15,3]==0) and np.all(a[:12,15,3]>0)
        assert 'slopes' in (p/'W.metal').read_text() and 'widthMap.sample' in (p/'W.metal').read_text()
        assert 'widthMap.sample' not in (p/'P.metal').read_text()
    assert len(images)==24 and len(set(x['views']))==12 and x['views']==t['views']==y['views']
    assert x['picks']==y['picks'] and 'error:' not in (p/'validate.log').read_text().lower()
    assert all(set(r)==set(arms) for r in images.values())
    order=read(p/'orders.json')
    assert all(sorted(row)==sorted('WWWW'+arms) for row in order)
    st=read(p/'stability.json')
    assert len(st['failures'])==len(x['drift'])
    out=dict(job=job,reference=reference,device=x['device'],input=x['balls'],drift=st,
             images=images,metrics={},load=read(p/'cpu.json'),hashes={})
    for k in 'W'+arms:
        out['hashes'][k]=dict(vsPriorW=sum(x['images'][k+str(i)]==t['images']['W'+str(i)] for i in range(24)),
            vsValidation=sum(x['images'][k+str(i)]==y['images'][k+str(i)] for i in range(24)))
        print(k,out['hashes'][k], [max(r[k][v] or 0 for r in images.values()) for v in ['peak','temp','coverage','changed']] if k!='W' else '')
    for key,ids in [('five',np.arange(24)),('three',np.arange(24,48)),('both',np.arange(48))]:
        m=stats(x['rows'],order,ids,extra)
        out['metrics'][key]=m
        print(key,round(m['stress']*100,2),' '.join('%s %.2f%s'%(k,100*v['gain'],'*' if v['strong'] else '+' if v['signal'] else '') for k,v in sorted(m['tests'].items())))
        print('P95',' '.join('%s %.4f'%(k,v[1]) for k,v in sorted(m['gpu'].items())))
    return out

if __name__=='__main__':
    a=analyze('b4b0306a832f46f3b9936c6bb6767dd4','fc4d9e59b9114b3593dfeb3023dd525f','LFSUB',[('B','S'),('B','F'),('S','L')])
    (here/'shading14.json').write_text(json.dumps(a,indent=1,allow_nan=False)+'\n')
    b=analyze('76447eafec5a435aa3bb7ed674dfdea6',first,'LPSBQ',[('B','P'),('B','S'),('Q','B'),('B','L')])
    (here/'packed14.json').write_text(json.dumps(b,indent=1,allow_nan=False)+'\n')
    n=source('39850ecd31624ae0aa32b7971aac8c05')
    normal=read(n/'result.json')
    original=read(here.parent/'third/Cwidth.json')
    for pose,v in normal.items():
        assert v['coverage']==0 and v['common']==original[pose]['common']
        assert all(v[k]==original[pose][k] for k in ('normal-ref','coverage-ref','rough-ref','linear-ref'))
    (here/'normal14.json').write_text(json.dumps(normal,indent=1,allow_nan=False)+'\n')
