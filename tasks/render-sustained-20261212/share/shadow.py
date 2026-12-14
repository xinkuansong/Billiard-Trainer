"""Check A on every near point and count operations. This does not certify fast math."""
from review import *
def terms(p,center):
    ray=lights-p[:,None,:]
    v=center-p
    r2=np.einsum('ijk,ijk->ij',ray,ray)
    s=np.einsum('ijk,ik->ij',ray,v)/r2
    rho=np.sqrt(np.maximum(0,(v*v).sum(1)[:,None]-s*s*r2))
    f=np.maximum(1.e-6,K*s)
    return s,rho,f
def transmission(p,center,w):
    s,d,f=terms(p,center)
    u=np.clip((d-R+f)/(2*f),0,1)
    return np.where((s>0)&(s<1),1-min(1,w/.85)*(1-u*u*(3-2*u)),1)
def analyze(p,n,mask,stored,balls,step):
    lo,hi=envelopes(balls,lights,K)
    corner=np.array([1.27,.635])
    tile=lambda x:np.floor((x+corner)/step)
    xz=tile(p[:,[0,2]])
    axis=0
    dark=np.zeros((len(p),64),bool)
    hits=np.zeros_like(dark,int)
    uncertain=np.zeros_like(hits)
    exact=np.ones_like(hits,float)
    lookup=exact.copy()
    for j,slot in enumerate(np.flatnonzero(balls[:,3]>0)):
        x,z,h,w=balls[slot]
        c=np.array([x,.8+h,z])
        sel=np.flatnonzero(mask&(1<<int(slot)))
        if not len(sel):continue
        pos=p[sel]
        truth=transmission(pos,c,w)
        axis+=int(((xz[sel,None,:]>=tile(lo[j]))&(xz[sel,None,:]<=tile(hi[j]))).all(2).sum())
        exact[sel]*=truth
        hits[sel]+=truth<1
        # Bilinear point samples, without texture quantization.
        cell=(pos[:,[0,2]]-[x,z])/step
        base=np.floor(cell)
        uv=cell-base
        interp=np.zeros_like(truth)
        for u,v in [(0,0),(0,1),(1,0),(1,1)]:
            pt=pos.copy()
            pt[:,1]=.8
            pt[:,[0,2]]=[x,z]+step*(base+[u,v])
            factor=np.prod(np.where([u,v],uv,1-uv),1)
            interp+=factor[:,None]*transmission(pt,c,w)
        lookup[sel]*=interp
        # Classify the entire cell, never interpolate an unknown bit.
        pt=pos.copy()
        pt[:,1]=.8
        pt[:,[0,2]]=[x,z]+step*(base+.5)
        s,d,f=terms(pt,c)
        eps=np.hypot(step/np.sqrt(2),.00002)
        ds=eps*np.linalg.norm(c-lights,axis=1)/(2.2-.00002)**2
        clear=(s+ds<=-.0001)|(s-ds>=1.0001)|(d-eps>R+f+K*ds+.0001)
        black=(s-ds>.0001)&(s+ds<.9999)&(d+eps<R-f-K*ds-.0001)&(w>=.85)
        assert not ((clear&(truth!=1))|(black&(truth!=0))).any()
        uncertain[sel]+=~(clear|black)
        dark[sel]|=black
    ray=lights-p[:,None,:]
    r2=np.einsum('ijk,ijk->ij',ray,ray)
    weights=np.maximum(0,np.einsum('ijk,ik->ij',ray,n))*ray[:,:,1]/(r2*r2)
    reduce=lambda value:(value*weights).sum(1)/weights.sum(1)
    ratio=reduce(exact)
    assert np.max(abs(stored-ratio))<1e-6
    affected=(exact<1).any(1)
    errors=abs(ratio-reduce(lookup))[affected]
    return dict(axis=axis,unknown=int(uncertain[~dark].sum()),rays=int((hits>0).sum()),
                overlap=int((hits>1).sum()),partialOverlap=int(((hits>1)&(exact>0)).sum()),
                shadowed=int(affected.sum())),errors
def main():
    result={}
    for step in (.004,.008,.001):
        scenes={}
        errors=[]
        for name in audit['inputs']:
            if not name.endswith('/samples.bin'):continue
            root=Path(name).parent
            a=rows(name,12)
            p,n=a[:,:3],a[:,4:7].copy()
            n/=np.linalg.norm(n,axis=1)[:,None]
            y=rows(next(f for f in audit['inputs'] if f.endswith(root.name+'/aa/reference-diagnostic.bin')),16)
            bed=(abs(p[:,1]-.8)<.00002)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)&(n[:,1]>=.97)
            ids=np.flatnonzero(bed&(y[:,3]==1))
            counts={}
            for start in range(0,len(ids),1024):
                ix=ids[start:start+1024]
                values,err=analyze(p[ix],n[ix],y[ix,7].astype(int),y[ix,4]/y[ix,0],rows(root/'balls.bin',4),step)
                errors.append(err)
                for k,v in values.items():counts[k]=counts.get(k,0)+v
            scenes[root.name]=counts
        total={k:sum(v[k] for v in scenes.values()) for k in counts}
        total['p99'],total['peak']=np.percentile(np.concatenate(errors),[99,100]).tolist()
        print(step,total,flush=True)
        result[str(step)]=dict(total=total,scenes=scenes)
    (here/'shadow.json').write_text(json.dumps(result,indent=2,allow_nan=False)+'\n')
if __name__=='__main__':main()
