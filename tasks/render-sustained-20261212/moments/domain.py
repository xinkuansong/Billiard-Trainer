from check import *
def solve(lamp,ny,dr,vy):
    rng=np.random.default_rng(128736)
    lo=np.array([-1.27,-.635,ny,-np.pi,vy,-np.pi,.8-dr]);hi=np.array([1.27,.635,1,np.pi,1,np.pi,.8+dr])
    a=rng.uniform(lo,hi,(1024,7))
    for i in range(12):
        p,q,h,ang,t,phi,k=a.T
        z=np.c_[p,p*0+.8,q,vec(h,ang),vec(t,phi),k]
        e=abs(direct(z,lamp)[1:]-truth(z,lamp))
        elite=a[np.argsort(e,axis=1)[:,-8:]].reshape(-1,7)
        a=np.vstack([elite,(elite+rng.standard_normal((63,16,7))*(hi-lo)*.1*.7**i).reshape(-1,7).clip(lo,hi)])
    return e.max(1).tolist()
print(json.dumps({str((len(l),n,r,v)):solve(l,n,r,v) for n,r,v in [(.998,.02,.25),(.998,.015,.25),(.999,.015,.25),(.999,.02,.3),(.999,.012,.25)] for l in [L8,L]},indent=1))
