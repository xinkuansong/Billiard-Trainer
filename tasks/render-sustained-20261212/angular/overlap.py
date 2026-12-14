"""Post-hoc flat receiver model, no depth, normals, MSAA or GPU prediction."""
from projection10 import density,stream,here,json,np
from block import columns
from model import clear

def measure(v,i,step):
    xz=stream(v,i)
    low=True
    lo=xz.min(0)-.15
    hi=xz.max(0)+.15
    X,Z=np.mgrid[lo[0]:hi[0]:step,lo[1]:hi[1]:step]
    a=np.c_[X.ravel(),Z.ravel()]
    a=a[(abs(a)<[1.27,.635]).all(1)]
    wt=density(low,a,i)*step**2
    ok=wt>0
    a=a[ok];wt=wt[ok]
    p=np.c_[a[:,0],np.full(len(a),.8),a[:,1]]
    masks=np.zeros(len(p),int)
    cones=np.zeros(len(p),int)
    per_ball=np.zeros(len(p))
    union=np.zeros((len(p),8),bool)
    for x,z in xz:
        r=.028575+.05715/(2.2-.05715)*(np.hypot(x,z)+3.093134633)
        use=(a[:,0]-x)**2+(a[:,1]-z)**2<=r*r
        masks[use]+=1
        cones[use]+=~clear(p[use],[[x,z,.028575,.85]])
        cols=columns(p[use],np.array([x,.828575,z]),np.float64)[1]
        union[use]|=cols
        per_ball[use]+=cols.mean(1)
    w=wt*(cones>0)
    saved=1-union.mean(1)
    return dict(slotColumns=float(w@per_ball),add=float(w@cones),area=float(w.sum()),multi=float(w@(masks>1)),
                skipped=float(w@saved),allSlots=float(w@masks),skipSlots=float(w@(saved*masks)))
if __name__=='__main__':
    out={}
    for step in [.006,.003]:
        data=out[str(step)]={}
        for v in ['open','tight','near','far']:
            a=data[v]=[measure(v,i,step) for i in range(12)]
            vals={k:sum(r[k] for r in a)/12 for k in a[0]}
            print(step,v,{k:round(x*100,3) for k,x in vals.items()})
    (here/'overlap.json').write_text(json.dumps(out,indent=1)+'\n')
