"""Independent math checks on five hash-verified archives and bounded stress inputs."""
import sys,json
from pathlib import Path
import numpy as np
root=Path(__file__).resolve().parent.parent
sys.path.insert(0,str(root/'deep'))
from inputs import scenes
if not __debug__:raise RuntimeError('requires assertions')
src=(root/'independent/B.py').read_text()
exec(src[src.index('def dot'):src.index('def field')].replace('return w[:,:,0].sum(1)*8/len(L)','return w[:,:,0]/8'))
src=(root/'deep/light.py').read_text()
exec(src[src.index('def field'):src.index('    return total')+len('    return total')])
src=(root/'third/B.py').read_text()
exec(src[src.index('def vec'):src.index('def error')])
T=np.arange(-7,8,2)
L=np.array([[X*i/8,3.,Z*j/4] for i in T for j in T])
L32=np.array([[X*i/8,3.,Z*(a+b*np.sqrt(5)/4)] for i in T for a in [-1,1] for b in [-1,1]])
L16=np.array([[X*i/8,3.,Z*j/4] for i in T for j in [-np.sqrt(21),np.sqrt(21)]])
W=np.tile(np.array([0,14,0,6])[(abs(T)-1)//2]/5,8)
for i in range(6):assert abs(W@(L[:,2]**i)-(L[:,2]**i).sum())<1e-11
for i in range(4):assert abs(2*(L32[:,2]**i).sum()-(L[:,2]**i).sum())<1e-11
def clear(p,balls):
    H=3-p[:,1];Q=np.sqrt(6.45159980621338/(32*np.pi));keep=np.ones(len(p),bool)
    for x,z,y,w in balls:
        ax=x-p[:,0];az=z-p[:,2];ay=.8+y-p[:,1]
        rad=.028576+Q*np.clip((ay+.028576)/(H-Q),0,1)+64*2**-23*np.sqrt(9+Z*Z)
        for s in (-1,1):
            mask=np.ones(len(p),bool)
            for a,h0,r in [(ax,-p[:,0],.875*X),(az,s*Z-p[:,2],.75*Z)]:
                lo=h0-r;hi=h0+r
                mask&=((ay*lo-H*a)<=rad*np.hypot(lo,H))&((H*a-ay*hi)<=rad*np.hypot(hi,H))
            keep&=~mask
    return keep
def A(P,N):
    C=P.mean(1);C[:,1]=.8;D=P-C[:,None]
    dx,dy,dz=abs(D).transpose(2,0,1);H=2.19998;gain=12.96944123374527/3.14159265
    lim=gain*((7.62*dx**2+15.24*dz**2)/H**3+(4*dx*dz+5.866*dy)/H**2)
    valid=(lim<9e-5).all(1)
    x,y,z=C.astype('f').T;h=(3-y)[:,None]
    b=np.stack([X+x,2*Z-z,X-x,2*Z+z],1)
    d=np.array([[1,0,0],[0,0,-1],[-1,0,0],[0,0,1]],'f');e=d[[3,0,1,2]];up=np.array([0,1,0],'f')
    m=np.stack([-z,-x,z,x],1);lengths=np.array([2*Z,X,2*Z,X],'f')
    u=m-lengths;v=m+lengths;r2=h*h+b*b;r=np.sqrt(r2)
    K=np.arctan2(2*lengths*r,r2+u*v)/r;a=1/(r2+u*u);t=1/(r2+v*v)
    I=(v*t-u*a+K)/(2*r2);J=(a-t)*.5
    F=.5*((h*K)@d+(b*K).sum(1)[:,None]*up)
    G=h[:,:,None]*((-b[:,:,None]*d+h[:,:,None]*up)*I[:,:,None]+e*J[:,:,None])
    Fx=G[:,0]-G[:,2];Fz=G[:,3]-G[:,1]
    pred=F[:,None]+D[:,:,0:1]*Fx[:,None]+D[:,:,2:3]*Fz[:,None]
    truth=field(P[:,:,0],P[:,:,2],P[:,:,1])
    error=lambda q:gain*abs(((q-truth)*N).sum(2))
    return error(pred),error(F[:,None]),valid
def stats(e):return dict(n=int(e.size),p99=float(np.quantile(e,.99)),peak=float(e.max()),over=int((e>1e-4).sum()))
def archive():
    samples=[];truth=[];a=[];counts={}
    for name,raw,k,bed,b,y in scenes():
        p,n,v,r=raw[:,:3],unit(raw[:,4:7]),unit(raw[:,8:11]),raw[:,11]
        plane=(abs(p[:,1]-.8)<2e-5)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)&(n[:,1]>=.97)
        m=np.full(240000,-1);m[k[plane]]=np.where(plane)[0]
        ids=m.reshape(200,2,300,2).transpose(0,2,1,3).reshape(-1,4)
        ids=ids[ids.min(1)>=0]
        a.append(A(p[ids],n[ids]))
        ok=bed&plane&(y[:,3]==1)&(r>=.72)&(r<=.88)&(dot(n,v)[:,0]>.05)
        ids=np.where(ok)[0];ids=ids[clear(p[ids],b)]
        counts[name]=len(ids)
        samples.append(np.c_[p,n,v,r][ids]);truth.append(y[ids,12:15])
    err,center,valid=map(np.concatenate,zip(*a))
    x=np.vstack(samples);ref=np.vstack(truth);val=S(x,L)
    passed=(x[:,4]>=.99)&(x[:,9]>=.775)&(x[:,7]>=.30)
    def delta(q):return np.max(abs(q[:,None]*[1,.985,.96]-ref),axis=1)
    values=dict(full=val.sum(1),B=val@W,G=S(x,L32).sum(1)*2,small=S(x,L16).sum(1)*4)
    return dict(A=dict(all=stats(err),valid=stats(err[valid]),broadcast=stats(center[valid])),
        B=dict(counts=counts,wide={k:stats(delta(q)) for k,q in values.items()},
        safeDomain={k:stats(delta(q)[passed]) for k,q in values.items()}))
def search(ny,r,vy,method):
    rng=np.random.default_rng(302863);lo=np.array([-1.27,-.635,ny,-np.pi,vy,-np.pi,r]);hi=np.array([1.27,.635,1,np.pi,1,np.pi,.88]);a=rng.uniform(lo,hi,(4096,7))
    for i in range(18):
        p,q,h,ang,t,phi,k=a.T
        z=np.c_[p,np.full(len(p),.8),q,vec(h,ang),vec(t,phi),k]
        err=abs(S(z,L)@(W-1)) if method=='B' else abs(S(z,L32).sum(1)*2-S(z,L).sum(1))
        elite=a[np.argsort(err)[-64:]]
        a=np.vstack([elite,(elite+rng.standard_normal((63,64,7))*(hi-lo)*.1*.7**i).reshape(-1,7).clip(lo,hi)])
    return [float(err.max()),z[err.argmax()].tolist()]
def evaluate():
    out=archive()
    z=randomSet(82134,65536,.97,.08,.05)
    vals=S(z,L)
    out['random']=dict(B=stats(abs(vals@(W-1))),G=stats(abs(S(z,L32).sum(1)*2-vals.sum(1))))
    out['search']={m:[search(.99,r,v,m) for r,v in [(.75,.25),(.775,.30)]] for m in ['B','G']}
    return out
if __name__=='__main__':print(json.dumps(evaluate(),indent=2))
