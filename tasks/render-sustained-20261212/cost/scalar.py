"""FP32 algebra stress test, without partial transmission or hardware-specific rounding."""
from pathlib import Path
import sys,numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent.parent/'deep'))
from inputs import scenes
def dot(x,y):return (x*y).sum(-1)
def unit(x):return x/np.sqrt(dot(x,x))[...,None]
def lights(nx,nz):
    return np.array([[2.54*((2*i+1)/nx-1),3.,.635*(s+(2*j+1)/nz-1)] for s in (-1,1) for i in range(nx) for j in range(nz)],'f')
def estimate(p,n,v,r,nx,nz):
    a2=np.maximum(.01,r*r)**2
    delta=lights(nx,nz)-p;r2=dot(delta,delta);l=unit(delta);h=unit(v+l)
    b=dot(n,l);a=dot(n,v);nv=np.maximum(.001,a);nl=np.maximum(.001,b)
    w=np.float32(12.96944123374527/3.14159265)*np.maximum(0,b)*l[:,:,1]/r2*np.float32(6.45159980621338/(nx*nz))
    g=2*nv/(nv+np.sqrt(a2+(1-a2)*nv*nv))*2*nl/(nl+np.sqrt(a2+(1-a2)*nl*nl))
    def S(nh,vh):
        den=nh*nh*(a2-1)+1
        return w*(a2/(np.float32(3.14159265)*den*den))*g*(.012+.988*(1-vh)**5)/(4*nv*nl)
    ref=S(np.maximum(0,dot(n,h)),np.maximum(0,dot(v,h)))
    q=1+dot(v,l);k=1/np.sqrt(q*2)
    def err(total):return np.abs(ref.astype(float)-S(np.maximum(0,total)*k,np.minimum(1,q*k))).sum(1)
    return np.array([q.min(1),err(a+b),err(nv+nl)])
def study():
    chunks=[]
    for name,raw,_,_,_,y in scenes():
        for near,nx,nz in [(0,2,2),(1,8,4)]:
            q=raw[y[:,3]==near,None,:].astype('f')
            for i in range(0,len(q),4096):
                x=q[i:i+4096]
                chunks.append(estimate(x[:,:,:3],unit(x[:,:,4:7]),unit(x[:,:,8:11]),x[:,:,11],nx,nz))
    q,a,b=np.concatenate(chunks,axis=1)
    def stats(e):return [float(np.percentile(e,99)),float(e.max()),int((e>.0001).sum())]
    p=np.random.default_rng(20261213).uniform([-1.4,.74,-.75],[1.4,.85,.75],(4096,1,3)).astype('f')
    v=unit(lights(2,2)[0]-p)
    return dict(n=len(q),minQ=float(q.min()),raw=stats(a),clamped=stats(b),
                stress={str(r):stats(estimate(p,v,v,np.full((4096,1),r,'f'),2,2)[1]) for r in [.1,.2,.72]})
if __name__=='__main__':print(study())
