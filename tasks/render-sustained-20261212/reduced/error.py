"""Independent directional Taylor evaluation, not an emulator of half filtering."""
from pathlib import Path
import sys
base=Path(__file__).resolve().parent
sys.path.insert(0,str(base.parent/'moments'))
from series import *
def corrected(s):
    a=s[0];b,c,d=np.diff(s[:4],axis=0)/a
    return s[3]+a*(d*(1.75*b+1.625*c-.25*b*b)+c*c*(.5-1.25*b)+b*b*(.75*b*b-2.2*c))
def err(x,lamp):
    s=expand(x,lamp)
    return abs(np.vstack([s[3],s[4],corrected(s)])-truth(x,lamp))
def stress(lamp,maxLoss):
    rng=np.random.default_rng(2231827)
    lo=np.array([-1.27,-.635,.985,-np.pi,.05,-np.pi,.75]);hi=np.array([1.27,.635,1,np.pi,1,np.pi,.85])
    a=rng.uniform(lo,hi,(2048,7))
    for i in range(17):
        p,q,h,ang,t,phi,k=a.T
        z=np.c_[p,p*0+.8,q,vec(h,ang),vec(t,phi),k]
        valid=(dot(z[:,3:6],z[:,6:9])[:,0]>.001)&(1-h+4*(k-.8)**2<=maxLoss)
        e=np.zeros((3,len(z)));e[:,valid]=err(z[valid],lamp)
        elite=a[np.argsort(e[2])[-32:]]
        a=np.vstack([elite,(elite+rng.standard_normal((63,32,7))*(hi-lo)*.1*.72**i).reshape(-1,7).clip(lo,hi)])
    return dict(peak=e[2].max(),x=z[e[2].argmax()].tolist(),errors=e[:,e[2].argmax()].tolist())
if __name__=='__main__':
    out={}
    for l in [L8,L]:
        z=randomSet(6512291,32768,.985,.05,.05)
        e=np.hstack([err(x,l) for x in np.array_split(z,24)])
        out[len(l)]=dict(random=[stats(t) for t in e],stress={t:stress(l,t) for t in [.026,.018,.015,.012]})
    print(json.dumps(out,indent=1))
