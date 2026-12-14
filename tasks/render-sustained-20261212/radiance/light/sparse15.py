"""Offline, sparse joint position-direction series. Run with -B from repo root."""
import surface15 as src
import sys
from surface15 import C,np, json, nx,nz,nt,nf,ext,kron,chebvander,fourier

# Exponents in mat(), indexed by the coefficient of the complete cubic.
powers=np.array([[0,0,0],[1,0,0],[0,1,0],[0,0,1],[2,0,0],[1,1,0],[1,0,1],[0,2,0],[0,1,1],[0,0,2],
                 [3,0,0],[2,1,0],[2,0,1],[1,2,0],[1,1,1],[1,0,2],[0,3,0],[0,2,1],[0,1,2],[0,0,3]])
def prepare(P,Q,mode):
    c=(P[:,:24]@Q[:,:24].transpose(1,0,2).reshape(24,-1)).reshape(nx*nz,nt*nf,20)
    if mode=='log':
        x,z=[v.ravel() for v in np.meshgrid(C(nx),C(nz),indexing='ij')]
        t,f=[v.ravel() for v in np.meshgrid(C(nt),np.arange(nf)*2*np.pi/nf,indexing='ij')]
        B=kron(chebvander(x,nx-1),chebvander(z,nz-1))
        E=kron(chebvander(t,nt-1),fourier(f))
        F=E@(B@c.reshape(nx*nz,-1)).reshape(c.shape)
        F[:,:,1:]/=F[:,:,:1]
        F[:,:,0]=np.log(F[:,:,0])
        c=np.linalg.solve(B,(np.linalg.inv(E)@F).reshape(nx*nz,-1)).reshape(c.shape)
    # Simultaneous reflection of position, normal, and view along X and Z.
    i,j=np.indices([nx,nz]).reshape(2,-1,1,1)
    _,h=np.indices([nt,nf]).reshape(2,1,-1,1)
    sine=(h>=nf//2)&(h<nf-1)
    k=np.where(sine,h-nf//2+1,np.where(h==nf-1,nf//2,h))
    a,b,r=powers.T
    good=((i+k+sine+a)%2==0)&((j+sine+b)%2==0)
    # Conservative monomial magnitudes on the joint material domain.
    d=a+b
    t=np.minimum(1.,(1-.985**2)*r/(.0197*np.maximum(1,r+d)))
    q=(1-.985**2-.0197*t)/(.17**2*np.maximum(1,d))
    scale=np.sqrt((a*q)**a*(b*q)**b*t**r)
    test=src.material(np.random.default_rng(7815),2000,True)
    assert np.allclose(src.mat(test),np.prod((test[:,None,:]/[.17,.17,.05])**powers,axis=-1))
    assert (abs(src.mat(test))<=scale+1e-14).all()
    w=abs(c)*scale
    order=np.argsort(-np.where(good,w,-1.).ravel(),kind='stable')
    return c,w,order,dict(allowed=int(good.sum()),forbiddenPeak=float(w[~good].max()),sup=scale.tolist())

def projected(c,mode):
    # Exact mirror average on the positive X,Z quadrant. All directions retained.
    x,z=[v.ravel() for v in np.meshgrid(C(nx)[:nx//2],C(nz)[:nz//2],indexing='ij')]
    t,f=[v.ravel() for v in np.meshgrid(C(nt),np.arange(nf)*2*np.pi/nf,indexing='ij')]
    B=kron(chebvander(x,nx-1),chebvander(z,nz-1))
    E=kron(chebvander(t,nt-1),fourier(f))
    ref=(B@c.reshape(len(c),-1)).reshape(len(B),len(E),20)
    ref=(E@ref).reshape(-1,20)
    w=np.exp(-ref[:,0]) if mode=="log" else 1/ref[:,0]**2
    return B,E,ref,w
def packet(c,bound,order,budget,training=None):
    # Workload estimate for a compressed sparse matrix with one row per (material, position).
    i,j,k=np.unravel_index(order[:budget],c.shape)
    a=np.zeros_like(c)
    a[i,j,k]=c[i,j,k].astype('f4')
    if training is not None:
        B,E,ref,weight=training
        for h in range(20):
            l,m=i[k==h],j[k==h]
            W=(B[:,None,l]*E[None,:,m]).reshape(len(weight),len(l))*weight[:,None]
            coef=np.linalg.solve(W.T@W,W.T@(weight*ref[:,h]))
            a[l,m,h]=coef.astype('f4')
    rows=len(np.unique(k*(nx*nz)+i))
    data=dict(positionPairs=len(np.unique(i)),directionPairs=len(np.unique(j)),
              nonemptyRows=rows,scalarFMA=budget+rows,
              packedBytes=6*budget+4*rows+2*21,
              weightedTailL1=float((abs(a-c)*bound).sum()))
    return a.transpose(0,2,1).reshape(nx*nz*20,-1).T.copy(),data

def sparse(p,v,coef,unused):
    B=kron(chebvander(p[:,0]/ext[0],nx-1),chebvander(p[:,2]/ext[1],nz-1))
    t=np.arccos(v[:,1])*4/np.pi-1
    E=kron(chebvander(t,nt-1),fourier(np.arctan2(v[:,2],v[:,0])))
    # Zero-padded dense multiply in the CPU reference only.
    F=((E@coef).reshape(len(p),nx*nz,20)*B[:,:,None]).sum(1)
    if mode=='log':
        F[:,0]=np.exp(F[:,0])
        F[:,1:]*=F[:,:1]
    return F

if __name__=='__main__':
    mode=sys.argv[1]
    sizes={'raw':[1024,2048,4096,8192,16384],'weighted':[3072,4096,6144,8192],'log':[2048,4096,6144,8192,9216]}
    c,w,order,info=prepare(*src.offline(),mode)
    bound=np.asarray(info['sup'])
    out=dict(shader=src.sha,numpy=np.__version__,symmetry=info,tests={})
    models={}
    good=np.zeros_like(c)
    ix=np.unravel_index(order[:info['allowed']],c.shape)
    good[ix]=c[ix]
    training=projected(good,mode) if mode!="raw" else None
    for n in sizes[mode]:
        models[n],cost=packet(c,bound,order,n,training)
        out['tests'][n]=dict(cost=cost,groups={})
    src.candidate=sparse
    for label,key,eye,x in src.inputs():
        ref=src.truth(x,src.L8)
        for n,model in models.items():
            y=src.estimate(eye,x,model,None,False)
            e=abs(y-ref)
            row=out['tests'][n]['groups'].setdefault(label,dict(n=0,over=0,peak=0,failures={}))
            count=int((e>1e-4).sum())
            row['n']+=len(e);row['over']+=count
            if count:row['failures'][key]=count
            i=e.argmax()
            if e[i]>row['peak']:
                row.update(peak=float(e[i]),name=key,eye=eye.tolist(),input=x[i].tolist(),truth=ref[i],estimate=y[i])
    print(json.dumps(out,indent=1,allow_nan=False))
