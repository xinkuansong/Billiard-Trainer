"""Moving camera: four/five nodes for each discrete 8-row column, only if both panels are clear."""
from pathlib import Path
import json,sys,numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'quadrature'))
import model as M
def rule(n,k=8):
    j=np.arange(1,n)
    b=np.sqrt(j*j*(k*k-j*j)/(4*j*j-1))
    nodes,vec=np.linalg.eigh(np.diag(b,1)+np.diag(b,-1))
    weights=k*vec[0]**2
    orig=np.arange(1-k,k,2)
    for m in range(n*2):
        assert np.isclose(((orig/k)**m).sum(),weights@((nodes/k)**m),rtol=0,atol=1e-12)
    return nodes*M.Z/4,weights
def calc(x,n):
    z,w=rule(n)
    lights=np.array([(m,3,t) for m in M.L[::8,0] for t in z])
    return (M.S(x,lights)*np.tile(w,8)).sum(1)
def rows():
    for name,x,_,bed,balls,y in M.scenes():
        p=x[:,:3];nn=M.unit(x[:,4:7]);v=M.unit(x[:,8:11]);r=x[:,11]
        ix=(abs(p[:,0])<=1.4)&(abs(p[:,2])<=.78)&(abs(p[:,1]-.8)<=.1)&(nn[:,1]>=.94)&(r>=.75)&(v[:,1]>=0)&(M.dot(nn,v)[:,0]>.001)&(y[:,3]==1)
        i=np.where(ix)[0]
        if len(i):i=i[M.clear(p[i],balls)]
        if len(i):yield name,np.c_[p[i],nn[i],v[i],r[i]]
    gen=np.random.default_rng(137121)
    N=65536
    u=lambda a,b:gen.uniform(a,b,N)
    for key in ['wide','grazing','focus','hold']:
        x=np.c_[u(-1.4,1.4),u(.7,.9),u(-.78,.78)]
        nn=M.vec(u(.94,1.),u(0,2*np.pi))
        v=M.vec(u(0,1 if key=='wide' else .12),u(0,2*np.pi))
        r=u(.75,.9)
        if key in ['focus','hold']:
            r=u(.75,.756)
            v=M.vec(u(0,.02),u(0,2*np.pi))
            nn=M.vec(u(.94,.945),u(0,2*np.pi))
            x[:,1]=u(.89,.9)
            if key=='hold':x[:,0]=u(-1.4,-1.15)
        yield key,np.c_[x,nn,v,r][M.dot(nn,v)[:,0]>.001]
if __name__=='__main__':
    out={'rules':{n:[z.tolist()for z in rule(n)] for n in [4,5,6]},'cases':{}}
    for k,x in rows():
        res={}
        for g in np.array_split(x,len(x)//2048+1):
            truth=M.S(g,M.L).sum(1)
            for n in (4,5,6):
                err=abs(calc(g,n)-truth)
                res.setdefault(n,[]).append(err)
        stats={}
        for n,u in res.items():
            e=np.concatenate(u)
            stats[n]=dict(n=len(e),peak=float(e.max()),over=int((e>1e-4).sum()),worst=x[e.argmax()].tolist(),p999=float(np.percentile(e,99.9)))
        print(k,len(x),[(n,'%.2g'%s['peak'],s['over']) for n,s in stats.items()],flush=True)
        out['cases'][k]=stats
    (here/'discrete.json').write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
