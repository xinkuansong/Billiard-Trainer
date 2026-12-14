"""Construct rays grazing a soft-shadow boundary. Independent of rendered frames."""
import sys,json,numpy as np
from pathlib import Path
home=Path(__file__).resolve().parent
sys.path.insert(0,str(home.parent/'share'))
from review import lights,K,R
def possible(p,c):
    H=3-p[:,1];V=H*H-.253329**2;r=.028675
    d=c-p;h=d[:,1];T=h*H+r*.253329
    a=np.abs(d[:,[0,2]])
    u=np.array([2.222501,1.111251],p.dtype)-np.sign(d[:,[0,2]])*p[:,[0,2]]
    q=a[:,0]*u[:,1]-a[:,1]*u[:,0]
    active=a*V[:,None]+u[:,::-1]*np.minimum(0,np.c_[q,-q])>u*T[:,None]
    a*=active;u*=active
    return (h*h-r*r+(a*a).sum(1))*(V+(u*u).sum(1))<=(T+(a*u).sum(1))**2+1e-7
rng=np.random.default_rng(971318)
m=262144
p=rng.uniform([-1.27,.79998,-.635],[1.27,.80002,.635],(m,3))
u=lights[rng.integers(64,size=m)]-p
e=rng.normal(size=(m,3))
e-=u*((e*u).sum(1)/(u*u).sum(1))[:,None]
e/=np.linalg.norm(e,axis=1)[:,None]
res={}
for height in [R,R+.06,.24,.72]:
    r=R-1e-9
    s=(.8+height-p[:,1]-r*e[:,1])/(u[:,1]+K*e[:,1])
    c=p+u*s[:,None]+e*(r+K*s)[:,None]
    ok=(abs(c[:,0])<1.27-R)&(abs(c[:,2])<.635-R)&(s>1e-6/K)&(s<1)
    res[str(height)]=dict(count=int(ok.sum()),miss={dtype:int((~possible(p[ok].astype(dtype),c[ok].astype(dtype))).sum()) for dtype in ['float32','float64']})
print(json.dumps(res,indent=2))
