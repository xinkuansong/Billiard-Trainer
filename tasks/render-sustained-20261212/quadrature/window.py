"""Intersect fixed-camera playback positions with a conservative 8x8 interior model."""
from pathlib import Path
import json,sys,hashlib,itertools
import numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'cost'))
import static
def mask():
    # Reuse the previously checked W27 transforms. Replace only projection and viewport.
    s=(here.parent/'cost/static.py').read_text()
    s=s[s.index('def study(ev):'):s.index('    out=dict(interior=')]
    s=s[:s.index('    clip=')]+'''    xy=w[:,[0,2]]*(540/.86)+[960,540]
'''+s[s.index('    inside='):]
    s=s.replace('205,295','135,240').replace('295,205','240,135')
    scope=vars(static).copy()
    exec(s+'    return np.nonzero(inside&~blocked)',scope)
    y,x=scope['study'](None)
    return (8*x+4-960)*(.86/540),(8*y+4-540)*(.86/540)
def study():
    root=Path('output/local-test-runs/3eac4caa039a47db86734cf27e343c26')
    sha=json.loads((root/'run.json').read_text())['evidence_sha256']
    x,z=mask()
    def radius(c):
        h=c[...,1]-.8+.028575
        return .028575+h/(2.2-h)*(np.hypot(c[...,0],c[...,2])+3.0931346330254206)
    def hit(c):
        dx,dz=[np.maximum(0,abs(q-c[i])-5*.86/540) for q,i in [(x,0),(z,2)]]
        return dx*dx+dz*dz<=(radius(c)+.00005)**2
    def segment(c,moving):
        ids=hit(c)&~np.logical_or.reduce([hit(j) for j in moving])
        offset=(np.arange(8)-3.5)*.86/540
        xx=x[ids,None,None]+offset[None,None,:];zz=z[ids,None,None]+offset[None,:,None]
        near=((xx-c[0])**2+(zz-c[2])**2<=radius(c)**2).sum()
        return [int(ids.sum()),int(near),int(8*64*ids.sum()+56*near)]
    num=den=both=0;result={}
    for name in ['M-B','N-B','R60-A','R60-B']:
        key=name+'/capture.json'
        data=(root/'evidence'/key).read_bytes()
        assert hashlib.sha256(data).hexdigest()==sha[key]
        frames=json.loads(data)['frames']
        pts=np.array([[f['cue'],f['object']] for f in frames])
        on=(abs(pts[:,:,1]-.828575)<1e-6).all(1)
        flag=(pts[:-1]!=pts[1:]).any(2)@[1,2]
        flag[~(on[:-1]&on[1:])]=0
        den+=int((flag>0).sum());both+=int((flag==3).sum())
        result[name]=[]
        for f,g in itertools.groupby(range(len(flag)),lambda i:flag[i]):
            if f not in [1,2]:continue
            indices=list(g);i,j=indices[0],indices[-1]+1
            assert all(frames[h+1]['frame']==frames[h]['frame']+1 for h in indices)
            group=pts[i:j+1]
            a=segment(group[0,2-f],group[:,f-1])
            num+=a[-1]*(j-i);result[name].append([i,j,j-i,*a])
    plane=int((abs((np.arange(1920)+.5-960)*.86/540)<=1.27).sum()*(abs((np.arange(1080)+.5-540)*.86/540)<=.635).sum())
    return dict(interior=len(x),segments=result,steps=den,both=both,flat=plane,directions=num,fraction=num/(den*plane*8))
if __name__=='__main__':print(study())
