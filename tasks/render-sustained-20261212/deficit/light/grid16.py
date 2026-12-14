"""Change only the final coefficient grid dimensions (fixed six-point reconstruction)."""
import inspect,re,sys
from fixed16 import np,src,packed,anchors,evaluate,inputs,weights,ext,json
from sweep16 import cases
def scheme(nx,nz):
    def resize(f):
        code=inspect.getsource(f)
        dims={65:nx+1,33:nz+1,64:nx,32:nz,63:nx-1,31:nz-1}
        return re.sub(r'\b(65|33|64|32|63|31)\b',lambda m:str(dims[int(m[0])]),code)
    namespace=dict(vars(src))
    exec(resize(src.points),namespace)
    # Keep the physical 1/(64*S) parameterization.
    code=inspect.getsource(src.estimate).replace('(33,65,','(%d,%d,'%(nz+1,nx+1)).replace('[63,31]',str([nx-1,nz-1])).replace("corrected.astype('f2')","corrected.astype('f4')")
    exec(code,namespace)
    def estimate(e,x,n,y):
        q,_,loc=namespace['points'](e)
        assert len(q)==(nx+1)*(nz+1)
        assert np.max(abs(loc(q)-np.indices((nz+1,nx+1)).reshape(2,-1)[::-1].T))<1e-8
        X=weights(q[:nx+1,0]/ext[0],2*n+1,6,0)
        Z=weights(q[::nx+1,2]/ext[1],n+1,6,0)
        a=(X@y.reshape(n+1,2*n+1,20)).reshape(n+1,-1)
        a=(Z@a).reshape(len(q),20)
        a[:,0]=np.exp(a[:,0])
        a[:,1:]*=a[:,:1]
        namespace['candidate']=lambda *_:a.astype(float)
        return namespace['estimate'](e,x,None,None,False)
    return estimate

def main():
    a=packed()
    full='all' in sys.argv
    models={n:anchors(a,n,0) for n in [16,20]}
    sizes=[(80,40),(96,48)] if full else [(64,40),(80,32),(80,40),(96,48),(128,64)]
    options={f'{nx+1}x{nz+1}':scheme(nx,nz) for nx,nz in sizes}
    out={}
    stream=inputs() if full else (('focus' if i==0 else 'new',k,e,x) for i,(k,e,x) in enumerate(cases()))
    for g,key,e,x in stream:
        ref=src.truth(x,src.L8)
        for n,model in models.items():
            y=evaluate(e,model)
            for tag,estimate in options.items():
                err=abs(estimate(e,x,n,y)-ref)
                assert np.isfinite(err).all()
                row=out.setdefault(f'{n}-{tag}',{}).setdefault(g,dict(n=0,over=0,peak=0,fail={}))
                m=int((err>1e-4).sum())
                row['n']+=len(x);row['over']+=m
                if m:row['fail'][key]=m
                j=err.argmax()
                if err[j]>row['peak']:row.update(peak=float(err[j]),key=key)
    print(json.dumps(out,allow_nan=False,indent=1))
if __name__=='__main__':main()
