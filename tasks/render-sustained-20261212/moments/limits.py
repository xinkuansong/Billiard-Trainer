"""Fresh fixed holdout. Distinguish angular/grazing effects from grid errors."""
from series import *
from rebase import sample
def limits(lamp):
    rng=np.random.default_rng(509417)
    out={}
    for ny,dr in [(.99,.04),(.985,.05)]:
        z=randomSet(518333,24576,ny,dr,.05)
        a=rng.uniform(-np.pi,np.pi,8192);b=a+rng.uniform(-.45,.45,len(a))
        u=rng.choice([-1.,1.],len(a))
        n=vec(np.full(len(a),ny),b+np.pi);v=vec(rng.uniform(.18,.65,len(a)),a)
        x=np.c_[np.sign(np.cos(a))*1.27,u*0+.8,u*.635,n,v,.8-dr+u*0]
        z=np.vstack([z,x])
        def err(p):
            c=expand(p,lamp)
            return abs(c[2:]-truth(p,lamp))
        e=np.hstack([err(p) for p in np.array_split(z,32)])
        for vMin in [.05,.2,.35,.5]:
            m=z[:,7]>=vMin
            out[str((ny,vMin))]=[stats(d[m]) for d in e]
    return out
def a():
    p=np.array([.75,.8,0]);v=np.array([np.sqrt(.96),.2,0])
    z=np.r_[p,[0,1,0],v,.8][None]
    s=[truth(z,l)[0] for l in [L8,L]]
    b=np.array([.75,.828575,.1])-p
    d=L-p;t=unit(d)@b
    clearance=np.sqrt(b@b-t*t)-.028575-np.sqrt(6.45159980621338/(32*np.pi))*t/np.linalg.norm(d,axis=1)
    radius=.028575+.05715/(2.2-.05715)*(np.hypot(.75,.1)+3.0931346330254206)
    assert clearance.min()>0 and radius>.1
    return dict(radius=radius,clearance=clearance.min(),signals=s,minimax=abs(s[1]-s[0])/2)
print(json.dumps(dict(A=a(),holdout={len(l):limits(l) for l in [L8,L]}),indent=1))
