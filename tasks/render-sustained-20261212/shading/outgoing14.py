"""Offline proof of concept for the unshadowed 8-point red specular field. Run from repo root."""
from pathlib import Path
import ast, hashlib, json, sys
import numpy as np

root=Path('tasks/render-sustained-20261212')
sys.path.insert(0,str(root/'moments'))
from check import L8, unit, dot, scenes, truth, stats
shader=Path('output/local-test-runs/fc4d9e59b9114b3593dfeb3023dd525f/evidence/W.metal')
sha=hashlib.sha256(shader.read_bytes()).hexdigest()
assert sha=='e5947bae499bca6724cfff2cd12f8455d0fb4080fa28cc1b9997db29315c16a1'
ext=np.array([1.27,.635])
def camera():
    a=json.loads((root/'response/device.json').read_bytes())
    return {k:np.array(ast.literal_eval(a[k]['cfg']['camera'][14:-1])[-1][:3]) for k in ['first','third']}

def basis(z):
    x,y,r=z.T
    return np.c_[x*0+1,x,y,r,x*x,x*y,x*r,y*y,y*r,r*r,
                 x**3,x*x*y,x*x*r,x*y*y,x*y*r,x*r*r,y**3,y*y*r,y*r*r,r**3]

def material(rng,m,boundary):
    r=rng.uniform(-1,1,m)
    a=rng.uniform(-np.pi,np.pi,m)
    y=.985+.01*r*r
    q=(1-1e-10)*np.sqrt(1-y*y)*(1 if boundary else rng.random(m)**.5)
    return np.c_[q*np.cos(a),q*np.sin(a),.05*r]

def nodes():
    rng=np.random.default_rng(77314)
    z=np.vstack([material(rng,3072,True),material(rng,2048,False),np.zeros((1,3))])
    x=basis(z/[.17,.17,.05])
    # Pivot the feature matrix to select linearly independent interpolation sites.
    ids=[]
    for _ in range(20):
        i=np.argmax((x*x).sum(1));ids.append(i)
        t=x[i]/np.linalg.norm(x[i]);x-=(x@t)[:,None]*t
    return z[ids]*.93

def emit(p,eye,z):
    # Signed N.V continuation in the fit only, for smooth extension across the guard.
    u=L8-p[:,None];l=unit(u);v=unit(eye-p);h=unit(l+v[:,None])
    x,y,r=z.T;n=np.c_[x,np.sqrt(1-x*x-y*y),y]
    A=(r+.8)**4;M=l@n.T;N=(v@n.T)[:,None,:];H=h@n.T
    assert M.min()>.001 and H.min()>0
    w=(12.96944123374527*6.45159980621338/4/3.14159265**2)*l[:,:,1:2]/dot(u,u)*(.012+.988*(1-dot(v[:,None],h))**5)
    return (w*M*A/((1+(A-1)*H*H)**2*(M+np.sqrt(A+(1-A)*M*M))*(N+np.sqrt(A+(1-A)*N*N)))).sum(1)

def sample(eye,x):
    t=np.clip((1.18-eye[1])/.23,0,1);w=t*t*(3-2*t)
    def warp(d):return d/(1+w*abs(d))
    center=eye[[0,2]]
    lo,hi=warp(-ext-center),warp(ext-center)
    i,j=np.indices((33,65)).reshape(2,-1)
    uv=lo+(hi-lo)*np.c_[j/64,i/32]
    px,pz=(center+uv/(1-w*abs(uv))).T
    p=np.c_[px,np.full(len(px),.8),pz]
    z=nodes();B=np.linalg.inv(basis(z))
    vals=emit(p,eye,z)
    s=(warp(x[:,[0,2]]-center)-lo)/(hi-lo)*[64,32]
    jj,ii=np.minimum(s.astype(int),[63,31]).T
    a,b=(s-np.c_[jj,ii]).T
    T=basis(np.c_[x[:,3],x[:,5],x[:,9]-.8])
    for label,g,bias in [('plain',0,0),('scaled',w,0),('balanced',w,1/16)]:
        c=((64*vals)**-1)@B.T
        c/=1-g+g*((eye-p)**2).sum(1,keepdims=True)
        f=c.reshape(33,65,20)
        for axis in [0,1]:
            d=np.diff(c.reshape(33,65,20),n=2,axis=axis)
            f=f-bias*np.take(d,np.arange(-1,f.shape[axis]-1).clip(0,d.shape[axis]-1),axis=axis)
        f=f.astype("f2").astype(float)
        assert np.isfinite(f).all()
        U=((1-a)*(1-b))[:,None]*f[ii,jj]+(a*(1-b))[:,None]*f[ii,jj+1]+((1-a)*b)[:,None]*f[ii+1,jj]+(a*b)[:,None]*f[ii+1,jj+1]
        dp=eye-x[:,:3];dp[:,1]=eye[1]-.8
        r=(T*U).sum(1)*(1-g+g*(dp*dp).sum(1))
        assert (r>0).all()
        yield label,1/(64*r)

def stress(eye,seed):
    rng=np.random.default_rng(seed)
    p=rng.uniform([-1.27,.8,-.635],[1.27,.8,.635],(40000,3))
    z=material(rng,len(p),True)
    n=np.c_[z[:,0],np.sqrt(1-(z[:,:2]**2).sum(1)),z[:,1]]
    v=unit(eye-p)
    return np.c_[p,n,v,z[:,2]+.8][(dot(n,v)[:,0]>.001)&(v[:,1]>=.05)&(np.linalg.norm(eye-p,axis=1)>=.5)]

def evaluate(eye,x,reference=None):
    assert np.max(abs(unit(eye-x[:,:3])-x[:,6:9]))<.0001
    ref=truth(x,L8)
    result=dict(eye=eye.tolist(),samples=len(x))
    if reference is not None:
        result['archiveDelta']=stats(abs(reference-ref))
    for label,y in sample(eye,x):
        error=abs(y-ref); i=error.argmax()
        result[label]={**stats(error),'peakInput':x[i].tolist(),'truth':float(ref[i]),'estimate':float(y[i])}
    return result

if __name__=='__main__':
    out=dict(shaderSHA256=sha,numpy=np.__version__,grid=[65,33],sites=20,directions=8,
             threshold=1e-4,archive={},boundary={})
    eyes={r['id']:np.array(r['eye']) for r in json.loads(Path('output/render-lowdim-20261113/pixel-lowk-r3/pixel-fixtures.json').read_bytes())['records']}
    for name,raw,k,bed,balls,y in scenes():
        p,n,v,r=raw[:,:3],unit(raw[:,4:7]),unit(raw[:,8:11]),raw[:,11]
        eye=eyes[name]
        valid=bed&(abs(p[:,1]-.8)<2e-5)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)&(n[:,1]>=.985)&(abs(r-.8)<=.05)
        valid&=(1-n[:,1]+4*(r-.8)**2<=.015)&(v[:,1]>=.05)&(dot(n,v)[:,0]>.001)&(np.linalg.norm(eye-p,axis=1)>=.5)&(y[:,3]==0)
        assert not y[valid,7].any()
        if valid.any():
            out['archive'][name]=evaluate(eye,np.c_[p,n,v,r][valid],y[valid,12])
        else:out['archive'][name]={'samples':0}
    eyes={**camera(),'near':[-1.76,.885,-.559],'edge':[1.24,.876,.602],'middle':[-.76,1.1,-.359],'high':[0,3,0],'low':[0,.94,0]}
    for name,eye in eyes.items():
        eye=np.array(eye,float)
        out['boundary'][name]=evaluate(eye,stress(eye,20261214))
    # New low-eye positions and independent boundary samples, kept separate.
    out['holdout']={}
    rng=np.random.default_rng(161419)
    for i,eye in enumerate(rng.uniform([-1.9,.86,-.97],[1.9,1.15,.97],(12,3))):
        out['holdout'][str(i)]=evaluate(eye,stress(eye,73314+i))
    print(json.dumps(out,indent=2,allow_nan=False))
