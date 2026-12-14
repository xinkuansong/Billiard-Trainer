"""Predict relative visible shadow work without render readback or past frames."""
from pathlib import Path
import json,sys, numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'factor'))
from analyze9 import source,read
ref=source('c23ee936d47c4752bb433ab0dfe52555')
camera=np.fromfile(ref/'camera.bin','<f4').reshape(-1,4)
five=np.fromfile(ref/'balls.bin','<f4').reshape(-1,4)
def density(low,xz,i):
    angle=(i-5.5)*.033
    c,s=np.cos(angle),np.sin(angle)
    rot=np.array([[c,0,s],[0,1,0],[-s,0,c]])
    if low:
        eye=np.array([-1.72,.909,-.31])
        back=eye-[0,.8,0]
        back/=np.linalg.norm(back)
        right=np.cross([0,1,0],back)
        right/=np.linalg.norm(right)
        basis=np.array([right,np.cross(back,right),back])
    else:eye,basis=camera[3,:3],camera[:3,:3]
    pos=np.c_[xz[:,0],np.full(len(xz),.8),xz[:,1]]
    v=(pos@rot-eye)@basis.T
    z=-v[:,2]
    ok=(z>.5)&(np.linalg.norm(v,axis=1)*.05<=eye[1]-.8)
    ok&=(abs(v[:,0])*camera[4,0]<=z)&(abs(v[:,1])*camera[5,1]<=z)
    # Fraction of screen per square metre, summed over flat contact centres.
    return (eye[1]-.8)*camera[4,0]*camera[5,1]/4*ok/np.maximum(.5,z)**3
def score(low,xz,i):
    return float(density(low,xz,i).sum())
def stream(variant,i):
    if variant=='rail':
        p=five[five[:,3]>0,:2].copy()
        p[0]=(-.30+.028*i,-.605)
        return p
    if variant=='moving':
        j=np.arange(16)
        return np.c_[(j//4)*.6-.9+np.where(j%2==0,.008,-.008)*(i+1),
                     (j%4)*.30-.45+np.where(j%3==0,.004,-.004)*(i+1)]
    j=np.arange(10)
    if variant in ('open','tight'):
        tight=variant=='tight'
        return np.c_[(j//5)*(.06 if tight else .25)+(-.735 if tight else -.83)+.05*i,(j%5-2)*(.06 if tight else .19)]
    return np.c_[(j//5)*.25+(-.98 if variant=='near' else .50)+.009*i,(j%5)*.19-.38+.005*i]
if __name__=='__main__':
    out={}
    for v in ['rail','moving','near','far','open','tight']:
        for low in ([True,False] if v in ('rail','moving') else [True]):
            x=[score(low,stream(v,i),i) for i in range(12)]
            key=('low-' if low else 'normal-')+v
            out[key]=x
            if v in ('near','far','open','tight'):
                assert [a>1 for a in x]==[v=='near' or (v!='far' and j<6) for j in range(12)]
            print(key,np.round(x,2))
    (here/'footprint.json').write_text(json.dumps(out,indent=1)+'\n')
