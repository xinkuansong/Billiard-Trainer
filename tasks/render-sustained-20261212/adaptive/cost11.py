"""Explain unseen groups using the frozen flat column model, never train or replay a shader."""
from report11 import base,read,save,np
import sys
sys.path.insert(0,str(base.parent/'angular'))
from block import columns
from model import clear
from projection10 import density
def grid(xz,i,low,step):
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
def summarize():
    out={}
    for case in ['first','second','continuous','edge','straight-time']:
        measured=read(base/(case+'.json'))
        balls=read(base/(measured['stream']+'.json'))['balls']
        for j,key in enumerate(['first','second']):
            ids=range(j*12,j*12+12)
            pts=[np.array(balls[i]) for i in ids]
            low=case in ('continuous','edge','straight-time') or (case=='first')==(j==0)
            v=out[case+'-'+key]=dict(low=low)
            for step in (.006,.003):
                samples=[grid(b[b[:,3]>0,:2],i,low,step) for i,b in enumerate(pts)]
                stats={k:np.mean([d[k] for d in samples]) for k in samples[0]}
                stats['slotReduction']=stats['allSlots']-stats['slotColumns']
                v[str(step)]=stats
            t=measured['metrics'][key]['tests']
            v['gain']=t['R-W']['gain']
            v['pressure']=np.mean([measured['pressure'][i]['T'] for i in ids])
            print(case,key,*[round(x,3) for x in [v['pressure'],100*stats['area'],100*stats['multi'],100*v['0.006']['slotReduction'],100*stats['slotReduction'],100*v['gain']]])
    save('cost11',out)
if __name__=='__main__':summarize()
