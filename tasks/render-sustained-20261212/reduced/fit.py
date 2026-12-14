"""Reconstruct the two least-squares fits used to choose a single rounded correction."""
from error import *
def fit():
    rng=np.random.default_rng(7743);m=12288;j=m//2;pi=np.pi
    z=randomSet(7744,m,.985,.05,.05)
    a,b=rng.uniform(-pi,pi,(2,m));c=rng.choice([-1.,1.],(3,m));t=rng.uniform(.05,.65,m)
    t[:j]=rng.choice([.05,.2,.4,.6],j)
    a[:j]=b[:j]+rng.choice([0.,pi],j)+rng.uniform(-.4,.4,j)
    u=np.c_[1.27*c[0],np.full(m,.8),.635*c[1],vec(np.full(m,.985),a),vec(t,b),.8+.05*c[2]]
    z=np.vstack([z,u[dot(u[:,3:6],u[:,6:9])[:,0]>.001]])
    out={'samples':len(z),'shared':[1.75,.5,-2.2,.75,1.625,-.25,-1.25]}
    for lamp in [L8,L]:
        s=np.hstack([expand(p,lamp)[:4] for p in np.array_split(z,24)])
        A=s[0];b,c,d=np.diff(s,axis=0)/A
        X=A[:,None]*np.c_[b*d,c*c,b*b*c,b**4,c*d,b*b*d,b*c*c]
        ref=np.concatenate([truth(p,lamp) for p in np.array_split(z,24)])
        out[len(lamp)]=np.linalg.lstsq(X,ref-s[3],rcond=None)[0].tolist()
        assert np.max(abs(s[3]+X@out['shared']-corrected(s)))<1e-15
    return out
if __name__=='__main__':print(json.dumps(fit(),indent=1))
