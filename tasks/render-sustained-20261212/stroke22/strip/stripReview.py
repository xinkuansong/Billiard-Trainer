"""Post-pull audit for integer-row retention. Uses the reviewed full-image and cost checks."""
from pathlib import Path
import sys
import numpy as np
sys.path.append(str(Path(__file__).resolve().parent.parent))
from reduce22 import evaluate,read,sha,zlib,selftest as timingTests
def coverage(a,m):
    x=m.astype('i2')
    delta=abs(x[:,:,:3]-a[:,:,:3]).max(2)
    return (np.minimum(x[:,:,0],x[:,:,2])-x[:,:,1]>64)&(delta>32)
def retain(a,m,u):
    hit=coverage(a,m)
    central=coverage(a,u)
    y,x=np.nonzero(hit)
    out=int(np.count_nonzero((y<832)|(y>=1920)|(x<2)|(x>=1638)))
    return dict(n=len(y),total=int(central.sum()),ratio=float(len(y)/max(1,central.sum())),
                outsideInterior=out,notInControl=int((hit&~central).sum()))
def review(folder,rejected=False):
    root=folder.parent
    report=evaluate(folder,rejected)
    pid=report['pid']
    def get(name):
        obj=read(folder/(name+'.json'))
        assert pid==obj['pid']
        return obj
    def img(key):
        return np.frombuffer(zlib.decompress((folder/(key+'.deflate')).read_bytes(),-15),'u1').reshape(2360,1640,4)
    allocation=get('allocation')
    assert [allocation[k] for k in ('width','height','originY')]==[1640,1216,768]
    assert 0<allocation['persistent']<=16*1024**2
    assert get('setup')['sheetBytes']==allocation['persistent']
    rows=get('resources')['rows']
    assert all(row['strip']==allocation['persistent'] and row['resolve']>0 for row in rows)
    report['resources']=dict(allocation=allocation,measurements=rows,
        persistentPlusResolve=max(row['strip']+row['resolve'] for row in rows),
        diagnosticReadback=((1640*8+255)//256)*256*1216,
        note='Explicit texture pair only; MSAA and depth are memoryless. Device totals include unrelated allocations.')
    if (folder/'marks.json').exists():
        marks=get('marks')
        observed=[]
        for j,n in enumerate(marks['counts']):
            key=str(marks['indices'][j])
            pair=retain(img(key+'-A'),img(key+'-M'),img(key+'-U'))
            assert pair['n']==n and pair['total']==marks['central'][j]
            observed.append(pair)
        report['markers']=observed
    if not rejected:
        assert len(rows)==9 and len(report['markers'])==3
        accepted=all(z['ratio']>=.8 and z['outsideInterior']==0 and z['notInControl']==0
                     for z in report['markers'])
        report['qualified']=accepted
        report['diagnosticOnly']=True
        report['passIncludingCoverage']=bool(accepted and report['cost']['hotScreenOnly'])
    return report
def selftest():
    timingTests()
    a=np.zeros((2360,1640,4),'u1')
    m=a.copy()
    m[832:1920,2:1638,[0,2]]=255
    q=retain(a,m,m)
    assert q['n']==1636*1088 and q['ratio']==1 and not q['outsideInterior']
    m[831,0,[0,2]]=255
    assert retain(a,m,m)['outsideInterior']==1
    print('strip marker and fallback bounds passed')
if __name__=='__main__':
    if sys.argv[1:]==['--selftest']:selftest()
    else:
        folder=Path(sys.argv[1])
        output=review(folder,'--rejected' in sys.argv[2:])
        (folder.parent/'summary22.json').write_text(__import__('json').dumps(output,indent=2,allow_nan=False))
        print('R22-02 qualified:',output['qualified'])
