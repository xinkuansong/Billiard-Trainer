"""Can the cubic residual of inverse outgoing light use fewer texture layers?"""
from outgoing14 import np, json, camera, ext, basis, material, nodes, emit, stress, truth, L8
from pathlib import Path

scale=np.array([.17,.17,.05])
def points(eye):
    w=np.clip((1.18-eye[1])/.23,0,1)
    w=w*w*(3-2*w)
    center=eye[[0,2]]
    def warp(d):return d/(1+w*abs(d))
    lo,hi=warp(-ext-center),warp(ext-center)
    i,j=np.indices((33,65)).reshape(2,-1)
    uv=lo+(hi-lo)*np.c_[j/64,i/32]
    px,pz=(center+uv/(1-w*abs(uv))).T
    def loc(x):return (warp(x[:,[0,2]]-center)-lo)/(hi-lo)*[64,32]
    return np.c_[px,np.full(len(px),.8),pz],w,loc

def train():
    z=nodes()
    inv=np.linalg.inv(basis(z/scale))
    training=[]
    for eye in camera().values():
        p,_,_=points(eye)
        response=1/(64*emit(p,eye,z))
        # Relative cubic contributions; avoid overweighting high reciprocal values.
        c=response@inv.T
        training.append(c[:,10:]/c[:,0:1])
    _,s,v=np.linalg.svd(np.vstack(training),full_matrices=False)
    return s,v

def design(v,k):
    def features(z):
        t=basis(z/scale)
        return np.c_[t[:,:10],t[:,10:]@v[:k-10].T]
    rng=np.random.default_rng(31014)
    pool=np.vstack([material(rng,4096,True),material(rng,4096,False),np.zeros(3)])
    a=features(pool)
    # Select k interpolation sites without using test cases.
    y=np.linalg.qr(a,mode='reduced')[0];idx=[]
    for _ in range(k):
        i=np.argmax((y*y).sum(1));idx.append(i)
        d=y[i]/np.linalg.norm(y[i]);y-=(y@d)[:,None]*d
    z=pool[idx]*.93
    return features,z,np.linalg.inv(features(z))

def error(eye,x,ref,model):
    features,z,inv=model
    p,w,loc=points(eye)
    f=(1/(64*emit(p,eye,z)))@inv.T
    f/=1-w+w*((eye-p)**2).sum(1,keepdims=True)
    f=f.reshape(33,65,-1)
    corrected=f.copy()
    for axis in (0,1):
        d=np.diff(f,n=2,axis=axis)
        corrected-=np.take(d,np.arange(-1,f.shape[axis]-1).clip(0,d.shape[axis]-1),axis=axis)/16
    f=corrected.astype('f2').astype(float)
    assert np.isfinite(f).all()
    st=loc(x)
    j,i=np.minimum(st.astype(int),[63,31]).T
    a,b=(st-np.c_[j,i]).T
    u=(1-b[:,None])*((1-a[:,None])*f[i,j]+a[:,None]*f[i,j+1])+b[:,None]*((1-a[:,None])*f[i+1,j]+a[:,None]*f[i+1,j+1])
    t=features(np.c_[x[:,3],x[:,5],x[:,9]-.8])
    r=(t*u).sum(1)*(1-w+w*((eye-x[:,:3])**2).sum(1))
    assert (r>0).all()
    err=abs(1/(64*r)-ref)
    i=err.argmax()
    return dict(over=int((err>1e-4).sum()),peak=float(err[i]),p99=float(np.quantile(err,.99)),witness=x[i].tolist())

if __name__=='__main__':
    s,v=train()
    models={k:design(v,k) for k in (12,16)}
    out=dict(squaredMass=(np.cumsum(s*s)/(s@s)).tolist(),holdout={})
    rng=np.random.default_rng(141260)
    for i,eye in enumerate([np.array([-1.76,.885,-.559]),*rng.uniform([-1.9,.86,-.97],[1.9,1.15,.97],(10,3))]):
        x=stress(eye,20261214 if i==0 else 81400+i)
        ref=truth(x,L8)
        out['holdout'][i]=dict(n=len(x),eye=eye.tolist(),tests={k:error(eye,x,ref,m) for k,m in models.items()})
    print(json.dumps(out,indent=1,allow_nan=False))
