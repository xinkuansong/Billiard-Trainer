"""Offline separable outgoing GGX fit. Invoke with -B from the project root."""
import json, sys
from pathlib import Path
import numpy as np
base=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(base/'shading'))
from outgoing14 import sha,truth,unit,L8,scenes,stress,dot,basis,material,ext
from subspace14 import points
from numpy.polynomial.chebyshev import chebvander
nx,nz,nt,nf=12,8,12,32
C=lambda n:np.cos(np.pi*(np.arange(n)+.5)/n)
def fourier(t):
    a=t[:,None]*np.arange(1,nf//2)
    return np.c_[t*0+1,np.cos(a),np.sin(a),np.cos(t*nf/2)]
def kron(a,b):return (a[:,:,None]*b[:,None,:]).reshape(len(a),-1)
def mat(z):
    return basis(z/[.17,.17,.05])
def offline():
    rng=np.random.default_rng(12715)
    z=np.vstack([material(rng,64,True),material(rng,32,False),np.zeros(3)])
    proj=np.linalg.pinv(mat(z)).T
    x,y,t,f=[a.ravel() for a in np.meshgrid(C(nx),C(nz),C(nt),np.arange(nf)*2*np.pi/nf,indexing='ij')]
    B=kron(chebvander(x[::nt*nf],nx-1),chebvander(y[::nt*nf],nz-1))
    E=kron(chebvander(t[:nt*nf],nt-1),fourier(f[:nt*nf]))
    p=np.c_[x*ext[0],x*0+.8,y*ext[1]]
    t=(t+1)*np.pi/4
    v=np.c_[np.sin(t)*np.cos(f),np.cos(t),np.sin(t)*np.sin(f)]
    x,y,r=z.T;n=np.c_[x,np.sqrt(1-x*x-y*y),y]
    A=(r+.8)**4
    result=[]
    for group in np.array_split(np.arange(len(p)),144):
        u=L8-p[group,None];l=unit(u);b=v[group];h=unit(l+b[:,None])
        M=l@n.T;N=(b@n.T)[:,None,:];H=h@n.T
        w=(12.96944123374527*6.45159980621338/4/3.14159265**2)*l[:,:,1:2]/dot(u,u)*(.012+.988*(1-dot(b[:,None],h))**5)
        s=(w*M*A/((1+(A-1)*H*H)**2*(M+np.sqrt(A+(1-A)*M*M))*(N+np.sqrt(A+(1-A)*N*N)))).sum(1)
        result.append((1/(64*s))@proj)
    F=np.vstack(result).reshape(nx*nz,nt*nf,20)
    # Compress only the location dimension. No projection of the cubic material terms.
    U,d,V=np.linalg.svd(F.reshape(nx*nz,-1),full_matrices=False)
    P=np.linalg.solve(B,U)
    Q=np.linalg.solve(E,(d[:,None]*V).reshape(nx*nz,nt*nf,20).transpose(1,0,2).reshape(nt*nf,-1))
    return P,Q.reshape(nt*nf,nx*nz,20)
def candidate(p,v,model,rank):
    P,Q=model
    b=kron(chebvander(p[:,0]/ext[0],nx-1),chebvander(p[:,2]/ext[1],nz-1))@P[:,:rank]
    t=np.arccos(v[:,1])*4/np.pi-1
    e=kron(chebvander(t,nt-1),fourier(np.arctan2(v[:,2],v[:,0])))
    return (b[:,:,None]*((e@Q[:,:rank].reshape(nt*nf,-1)).reshape(len(p),rank,-1))).sum(1)
def radial(z):
    t=mat(z)
    return np.c_[t[:,:10],t[:,10]+t[:,13],t[:,11]+t[:,16],t[:,[12,14,17,19]]]
def estimate(eye,x,model,rank,compact):
    p,w,loc=points(eye)
    c=candidate(p,unit(eye-p),model,rank)
    c/=1-w+w*((eye-p)**2).sum(1,keepdims=True)
    f=c.reshape(33,65,-1)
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
    t=(radial if compact else mat)(np.c_[x[:,3],x[:,5],x[:,9]-.8])
    r=(t*u).sum(1)*(1-w+w*((eye-x[:,:3])**2).sum(1))
    assert (r>0).all()
    return 1/(64*r)
def inputs():
    old=json.loads((base/'shading/outgoing14.json').read_bytes())
    for name,raw,k,bed,balls,y in scenes():
        p,n,v,r=raw[:,:3],unit(raw[:,4:7]),unit(raw[:,8:11]),raw[:,11]
        rec=old['archive'][name]
        if not rec['samples']:continue
        eye=np.array(rec['eye'])
        ok=bed&(abs(p[:,1]-.8)<2e-5)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)&(n[:,1]>=.985)&(abs(r-.8)<=.05)
        ok&=(1-n[:,1]+4*(r-.8)**2<=.015)&(v[:,1]>=.05)&(dot(n,v)[:,0]>.001)&(np.linalg.norm(eye-p,axis=1)>=.5)&(y[:,3]==0)
        assert not y[ok,7].any() and ok.sum()==rec['samples']
        yield 'archive',name,eye,np.c_[p,n,v,r][ok]
    for label in ('boundary','holdout','additional'):
        runs=old[label] if label!='additional' else json.loads((base/'shading/subspace14.json').read_bytes())['holdout']
        for key,rec in runs.items():
            if label=='additional' and key=='0':continue
            eye=np.array(rec['eye'])
            x=stress(eye,20261214 if label=='boundary' else int(key)+(73314 if label=='holdout' else 81400))
            assert len(x)==rec.get('samples',rec.get('n'))
            yield label,key,eye,x
    rng=np.random.default_rng(79215)
    for i,eye in enumerate(rng.uniform([-1.9,.86,-.97],[1.9,1.15,.97],(10,3))):
        yield 'new',str(i),eye,stress(eye,115000+i)
def main():
    model=offline()
    rng=np.random.default_rng(12715)
    z=np.vstack([material(rng,64,True),material(rng,32,False),np.zeros(3)])
    reduced=(model[0],model[1]@(np.linalg.pinv(radial(z))@mat(z)).T)
    out=dict(shader=sha,numpy=np.__version__,shape=[nx,nz,nt,nf],summary={})
    for label,key,eye,x in inputs():
        assert abs(unit(eye-x[:,:3])-x[:,6:9]).max()<.0001
        ref=truth(x,L8)
        for rank,compact in [(12,False),(24,False),(36,False),(24,True)]:
            y=estimate(eye,x,reduced if compact else model,rank,compact)
            e=abs(y-ref)
            row=out['summary'].setdefault(str(rank)+("_radial" if compact else ""),{}).setdefault(label,dict(n=0,over=0,peak=0,failures={}))
            count=int((e>1e-4).sum())
            row['n']+=len(e);row['over']+=count
            if count:row['failures'][key]=count
            i=e.argmax()
            if e[i]>row['peak']:
                row.update(peak=float(e[i]),name=key,eye=eye.tolist(),input=x[i].tolist(),truth=ref[i],estimate=y[i])
    print(json.dumps(out,indent=1,allow_nan=False))
if __name__=='__main__':main()
