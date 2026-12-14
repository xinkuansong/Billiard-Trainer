"""Read only managed evidence and W66 events. Never render or contact a device."""
from pathlib import Path
import sys, json, re
import numpy as np
here=Path(__file__).resolve().parent
sys.path[:0]=[str(here.parent/p) for p in ('stroke22','stroke22/strip','clear21')]
from replay22 import replay,host,once,sha,read,native,matrix
from design21 import gate
if not __debug__:raise ValueError("assertions required")
job='73743c5840e24bbc9e8c4c0d258d4d8b'
roll='1efc32fbb17f49d9aac2a8a581c5ab4b'
sealed=host.sealed

def programs():
    w,n,c,m=[sealed('base-check/W30-'+tag+'.surface',job).decode() for tag in 'WNCM']
    assert w==n==json.loads(sealed('ResponseProbe.bin',roll))['shaders']['B']
    assert sha(c.encode())=='896f7ba6348c18b5d8cd0f31737137829f7916bfc607b73dad99bb5c07296cb7'
    for i in range(16):
        assert re.search(r'if\(contactBall%d.w>0.0\) \{[^{}]+shadowMask \|= \(1u<<%d\);'%(i,i),w)
    assert w.count('shadowMask |=')==16
    start=w.index('float t=dot(toCenter,l);',w.index('bool clear21='))
    visibility=w[start:w.index('\n}',start)]
    branch=once(sealed('sun.metal',job).decode(),'// VISIBILITY',visibility)
    assert branch.count('visibility *=')==1 and branch.count('*visibility')==2
    cond=once(gate,'!diagnosticGlobalQuality','diagnosticGlobalQuality && shadowPossible && shadowMask!=0u && (shadowMask&(shadowMask-1u))==0u')
    p=w.index('else {',w.index('bool clear21='+gate))
    assert c==w[:p]+'else if('+cond+') {\n'+branch+'\n}\n'+w[p:]
    assert m==once(c,branch,branch+'\nE=float3(0.f);S=float3(1.f,0.f,1.f);')
    for key in ('base-check','holdout-check','third-check'):
        stats=json.loads(sealed(key+'/changes.json',job))
        assert stats['M']>0 and stats['N']==0 and stats['overGate']==0
        assert sealed(key+'/W30-C.surface',job)==c.encode()
    return dict(A=w,N=n,B=c,M=m)

def fixture():
    x=replay()
    events=read(native/'block.json')['events']
    w,d,g=[sorted((e for e in events if e['event']==k),key=lambda e:e['start']) for k in ('will','did','get')]
    shown={e['id']:e for e in events if e['event']=='shown'}
    assert len(w)==len(g)==len(d)==len(shown)==365 and len(set(e['id'] for e in g))==365
    first=x['frames'][-2]['index']
    idx=[2,14,x['peak'],42]+list(range(first,first+4))
    assert idx==[2,14,29,42,46,47,48,49]
    assert len({tuple(w[i]['poses'][17]) for i in idx[:4]})==4
    assert len({tuple(w[i]['poses'][15][12:15]) for i in idx[4:]})==4
    frames=[]
    f=1180/np.tan(np.deg2rad(x['fov']/2))
    for i in idx:
        e,a,b=w[i],d[i],g[i]
        ack=shown[b['id']]
        assert e['end']<=a['start']<=a['end']<=b['start']<=b['end']<w[i+1]['start']
        assert b['end']<ack['time']<=ack['cb'] and b['width']==1640 and b['height']==2360
        assert e['thread']==a['thread']==b['thread'] and e['p']==a['p']==x['camera']
        assert not e['hidden'] and len(e['poses'])==18 and all(len(v)==16 and np.isfinite(matrix(v)).all() for v in e['poses'])
        slots=[];pixels={}
        for k,bits in zip(x['keys'],e['poses'][:16]):
            u,y,v=matrix(bits)[:3,3]
            assert abs(y-.828575)<1e-6
            slots.append([u,v,max(float(np.float32(.028575)),y-float(np.float32(.8))),float(np.float32(.85))])
            X,Y,Z,_=np.linalg.solve(matrix(x['camera']),matrix(bits)[:,3])
            assert Z<0
            px,py=820-f*X/Z,1180+f*Y/Z
            if 4<px<1636 and 4<py<2356:pixels[k]=[px,py]
        assert len(pixels)>8
        if i<first:assert slots==x['slots']['full']
        frames.append(dict(id=i,camera=e['p'],bits=dict(zip(x['bits'],e['poses'],strict=True)),pixels=pixels,
            values=slots,getID=b['id'],shown=ack['time'],phase='stroke' if i<first else 'roll'))
    x.update(mode='stroke-roll',frames=frames,bits=frames[0]['bits'],pixels=frames[0]['pixels'],shaders=programs())
    return x

if __name__=='__main__':
    x=fixture()
    print([(i['id'],i['getID'],len(i['pixels'])) for i in x['frames']])
    print({k:sha(v.encode()) for k,v in x['shaders'].items()})
