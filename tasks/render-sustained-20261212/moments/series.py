"""Independent directional derivative oracle via univariate series along actual material changes."""
from check import *
def expand(x,lamp,N=4):
    p,n,v,r=np.split(x[:,None],[3,6,9],axis=2)
    u=lamp-p;l=unit(u);h=unit(v+l)
    nx,_,nz=np.moveaxis(n,-1,0);dr=r[:,:,0]-.8
    def mul(a,b):return [sum(a[i]*b[k-i] for i in range(k+1)) for k in range(N+1)]
    def normal(a):
        y=a[:,:,1];q=nx**2+nz**2
        return [y,nx*a[:,:,0]+nz*a[:,:,2],-.5*q*y,0,-.125*q*q*y]
    m=normal(l);b=normal(h)
    A=[R,2.048*dr,3.84*dr**2,3.2*dr**3,dr**4]
    B=[1-R]+[-a for a in A[1:]]
    y=[a+c for a,c in zip(A,mul(B,mul(m,m)))]
    s=[np.sqrt(y[0])]
    for k in range(1,N+1):s.append((y[k]-sum(s[i]*s[k-i] for i in range(1,k)))/(2*s[0]))
    d=[-q for q in mul(B,mul(b,b))];d[0]+=1
    den=mul([a+c for a,c in zip(m,s)],mul(d,d));num=mul(m,A)
    t=[]
    for k in range(N+1):t.append((num[k]-sum(den[i]*t[k-i] for i in range(1,k+1)))/den[0])
    nv=dot(n,v);a=r**4
    c=12.96944123374527*6.45159980621338*2/len(lamp)/3.14159265**2*l[:,:,1:2]/dot(u,u)*(.012+.988*(1-dot(v,h))**5)/(nv+np.sqrt(a+(1-a)*nv**2))
    return (np.cumsum(t,axis=0)*c[:,:,0]).sum(2)
def stress(lamp,ny,dr):
    rng=np.random.default_rng(731713)
    lo=np.array([-1.27,-.635,ny,-np.pi,.05,-np.pi,.8-dr]);hi=np.array([1.27,.635,1,np.pi,1,np.pi,.8+dr])
    a=rng.uniform(lo,hi,(2048,7))
    for i in range(15):
        p,q,h,ang,t,phi,k=a.T
        z=np.c_[p,p*0+.8,q,vec(h,ang),vec(t,phi),k]
        valid=dot(z[:,3:6],z[:,6:9])[:,0]>.001
        e=np.zeros((3,len(z)));e[:,valid]=abs(expand(z[valid],lamp)[2:]-truth(z[valid],lamp))
        elite=a[np.argsort(e[1])[-32:]]
        a=np.vstack([elite,(elite+rng.standard_normal((63,32,7))*(hi-lo)*.1*.7**i).reshape(-1,7).clip(lo,hi)])
    return dict(peak=e[1].max(),x=z[e[1].argmax()].tolist(),ordersAtPeak=e[:,e[1].argmax()].tolist())
def verify(lamp):
    x=randomSet(881237,8192,.99,.04,.05)
    ref=truth(x,lamp)
    e=abs(np.hstack([expand(t,lamp) for t in np.array_split(x,8)])-ref)
    return [stats(a) for a in e[2:]]
if __name__=='__main__':
    print(json.dumps(dict(stress={str((len(l),n)):stress(l,n,r) for n,r in [(.99,.04),(.985,.05),(.97,.08)] for l in [L8,L]},random={len(l):verify(l) for l in [L8,L]}),indent=1))
