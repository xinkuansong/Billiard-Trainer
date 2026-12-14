"""Fixed anchors 33x17 plus reductions; correlate with fixed16.py, keep separate from GPU."""
import sys
from fixed16 import np,src,packed,inputs,anchors,evaluate,interp,json
from sparse15 import powers

def block(a,n,alpha,sizes,fp32):
    p,c=anchors(a,n,alpha)
    c=c.reshape(len(p),384,5,4)
    mask=(a.reshape(96,384,5,4)!=0).any((0,3))
    widths=[]
    for h in range(5):
        w=np.max(abs(c[:,:,h]),axis=(0,2))
        order=np.argsort(-np.where(mask[:,h],w,-1),kind='stable')
        k=min(int(mask[:,h].sum()),sizes[h])
        c[:,order[k:],h]=0
        ids=order[fp32:k]
        c[:,ids,h]=c[:,ids,h].astype('f2')
        widths.append(k)
    # Verify a quarter-table implementation using the simultaneous mirror rule.
    idx=np.arange(len(p)).reshape(n+1,2*n+1)
    f=np.arange(384)%32
    sine=(f>=16)&(f<31)
    freq=np.where(sine,f-15,np.where(f==31,16,f))
    c=c.reshape(len(p),384,20)
    for d,parity in enumerate([freq+sine,sine]):
        signs=1-2*((parity[:,None]+powers[:,d])%2)
        reflected=np.flip(idx,axis=1-d).ravel()
        assert abs(c[reflected]-c*signs).max()<1e-7
    words=sum(widths)*4
    bytesPerAnchor=2*words+8*sum(min(fp32,k) for k in widths)
    FMA=len(p)*words+6*20*(65*(n+1)+65*33)
    return (p,c),dict(n=n,alpha=alpha,widths=widths,float32Prefix=fp32,
                      bytesFull=len(p)*bytesPerAnchor,bytesQuarter=(n+1)*(n//2+1)*bytesPerAnchor,
                      fma=FMA,relative=FMA/(65*33*8666))

def main():
    a=packed()
    full=[384]*5
    spec=dict(base=(16,0,full,384),small=(12,0,full,384),edge=(14,.15,full,384),
              half=(14,.15,full,0),mixed=(14,.15,full,16),
              cut=(14,.15,[200,152,128,104,80],16),more=(14,.15,[160,120,96,80,64],16))
    if 'compact' in sys.argv:
        spec=dict(half33=(16,0,full,0),mixed33=(16,0,full,16),
                  cut33=(16,0,[200,152,128,104,80],16),more33=(16,0,[160,120,96,80,64],16),
                  even33=(16,0,[192]*5,0),reserve33=(16,0,[224,180,152,120,100],0))
    rows={};models={}
    for key,args in spec.items():
        models[key],cost=block(a,*args)
        rows[key]=dict(cost=cost,groups={},n=0,over=0,peak=0)
    src.candidate=lambda p,v,m,r:m
    for g,key,e,x in inputs():
        ref=src.truth(x,src.L8)
        assert np.isfinite(ref).all() and len(ref)>0
        for name,model in models.items():
            n,alpha,*_=spec[name]
            y=evaluate(e,model)
            q=interp(e,model[0],n,y,6,0,alpha)
            ans=src.estimate(e,x,q,None,False)
            err=abs(ref-ans)
            assert np.isfinite(err).all()
            r=rows[name]
            s=r['groups'].setdefault(g,dict(n=0,over=0,peak=0))
            for rec in (s,r):
                rec['n']+=len(x)
                rec['over']+=int((err>1e-4).sum())
                rec['peak']=max(rec['peak'],float(err.max()))
            if r['peak']==err.max():
                i=int(err.argmax())
                r['witness']=dict(group=g,key=key,eye=e.tolist(),input=x[i].tolist(),
                                  truth=float(ref[i]),estimate=float(ans[i]))
    for row in rows.values():
        assert row['n']-row['groups']['extra']['n']==1643478
    print(json.dumps(dict(shader=src.sha,numpy=np.__version__,tests=rows),allow_nan=False,indent=1))
if __name__=='__main__':main()
