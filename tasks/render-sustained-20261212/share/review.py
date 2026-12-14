"""Independent offline denominator and classification checks, not a GPU benchmark."""
from pathlib import Path
import io, sys, json, hashlib
import numpy as np
if not __debug__: raise RuntimeError('requires checks')
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'products'))
from footprint import envelopes
audit=json.loads((here.parent/'products/audit.json').read_bytes())
def read(p):
    b=Path(p).read_bytes()
    assert hashlib.sha256(b).hexdigest()==audit['inputs'][str(p)]
    return b
def rows(p,w):return np.frombuffer(read(p),'<f4').reshape(-1,w).astype(float)
X,Z=2.5399999618530273,.6349999904632568
lights=np.array([[X*((i+.5)/4-1),3.,Z*(s+(j+.5)/2-1)] for s in (-1,1) for i in range(8) for j in range(4)])
K=np.sqrt(6.45159980621338/(32*3.14159265))
R=.028575
def edges(p,n):
    count=np.zeros(len(p),int)
    reuse=np.zeros_like(count)
    for z in (-Z,Z):
        corners=np.array([[x,3.,w+z] for x,w in [(-X,-Z),(-X,Z),(X,Z),(X,-Z)]])
        dots=np.einsum('nj,kj->nk',n,corners)-(p*n).sum(1)[:,None]
        front=(dots>=0).sum(1)
        count+=np.where(front==4,4,np.where(front==0,0,front+2))
        eligible=dots>1.e-5
        reuse+=(eligible&np.roll(eligible,1,axis=1)).sum(1)
    # Two quadrilaterals may also be produced by clipping. Test actual corner signs.
    fallback=((3-p[:,1])*n[:,1]-p[:,0]*n[:,0]-p[:,2]*n[:,2] < X*abs(n[:,0])+2*Z*abs(n[:,2]))
    return dict(outside=len(p),edges=count.sum(),eligible=reuse.sum(),
                fallback=fallback.sum(),fallbackEdges=count[fallback].sum(),
                eligibleFallback=reuse[fallback].sum(),guarded=reuse[fallback&(p[:,1]<=.8005)].sum())
def classify(p,idx,balls,mask):
    group=(idx//600//4)*75+(idx%600//8)
    _,gid,size=np.unique(group,return_inverse=True,return_counts=True)
    groups=len(size)
    lo,hi=envelopes(balls,lights,K)
    corner=np.array([1.27,.635])
    tile=lambda q:np.floor((q+corner)*125).astype(int)
    xz=tile(p[:,[0,2]])
    candidate=np.zeros((len(p),64),bool)
    visible=np.ones(candidate.shape)
    for j,slot in enumerate(np.flatnonzero(balls[:,3]>0)):
        x,z,h,w=balls[slot]
        sel=np.flatnonzero(mask&(1<<int(slot)))
        if not len(sel):continue
        local=xz[sel,None,:]
        candidate[sel]|=((local>=tile(lo[j]))&(local<=tile(hi[j]))).all(2)
        v=lights-p[sel,None,:]
        delta=np.array([x,.8+h,z])-p[sel]
        r2=np.einsum('ijk,ijk->ij',v,v)
        t=np.einsum('ijk,ik->ij',v,delta)/np.sqrt(r2)
        d=np.sqrt(np.maximum(0,(delta*delta).sum(1)[:,None]-t*t))
        f=np.maximum(1e-6,K*t/np.sqrt(r2))
        u=np.clip((d-R+f)/(2*f),0,1)
        visible[sel]*=1-np.minimum(1,w/.85)*(1-u*u*(3-2*u))*((t>0)&(t*t<r2))
    assert not ((visible<1)&~candidate).any()
    union=np.zeros((groups,64),bool)
    dark=np.ones_like(union)
    np.logical_or.at(union,gid,candidate)
    np.logical_and.at(dark,gid,visible==0)
    bound=np.zeros_like(union)
    tests=0
    for g in range(groups):
        q=p[gid==g]
        c=(q.min(0)+q.max(0))/2
        rho=np.linalg.norm(q-c,axis=1).max()+1.e-5
        light=lights[union[g]]
        if not len(light):continue
        rays=light-c
        r=np.linalg.norm(rays,axis=1)
        assert min(r)>rho
        slots=mask[gid==g]
        tests+=len(light)*int(np.bitwise_or.reduce(slots)).bit_count()
        common=int(np.bitwise_and.reduce(slots))
        for slot,(x,z,h,w) in enumerate(balls):
            if not (common&(1<<slot) and w>=.85):continue
            center=np.array([x,.8+h,z])
            a=(rays@(center-c))/(r*r)
            err=rho*np.linalg.norm(light-center,axis=1)/(r-rho)**2
            d=np.linalg.norm(center-c-np.clip(a,0,1)[:,None]*rays,axis=1)
            bound[g,union[g]]|=(a>err)&(a+err<1)&(d+rho<=R-np.maximum(1e-6,K*(a+err)))
    assert not (bound&~dark).any()
    return dict(near=len(p),groups=groups,candidates=union.sum(),tests=tests,
                darkUpper=(size@dark.sum(1)),darkBound=(size@bound.sum(1)))
def main():
    result={}
    for key in audit['inputs']:
        if not key.endswith('/samples.bin'): continue
        root=Path(key).parent
        a=rows(key,12)
        p,n=a[:,:3],a[:,4:7].copy()
        n/=np.linalg.norm(n,axis=1)[:,None]
        bed=(abs(p[:,1]-.8)<.00002)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)&(n[:,1]>=.97)
        y=rows(next(f for f in audit['inputs'] if f.endswith(root.name+'/aa/reference-diagnostic.bin')),16)
        indices=np.load(io.BytesIO(read(root/'pixel-indices.npy')),allow_pickle=False).astype(int)
        near=bed&(y[:,3]==1)
        row=dict(samples=len(a),**edges(p[~bed],n[~bed]),**classify(p[near],indices[near],rows(root/'balls.bin',4),y[near,7].astype(int)))
        result[root.name]={k:int(v) for k,v in row.items()}
    assert len(result)==5
    total={k:sum(v[k] for v in result.values()) for k in row}
    total['allEdges']=8*(total['samples']-total['outside'])+total['edges']
    total['bedDirections']=64*total['near']+8*(total['samples']-total['outside']-total['near'])
    print(total)
    (here/'review.json').write_text(json.dumps(dict(total=total,scenes=result),indent=2)+'\n')
if __name__=='__main__':main()
