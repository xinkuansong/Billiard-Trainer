"""Read-only cost math, using per-block baselines to account for local drift."""
import numpy as np, json
from pathlib import Path
from itertools import permutations
def read(path):return json.loads(path.read_bytes())
def kernel(key,ev,reducer=np.mean):
    order=read(ev/'orders.json')
    trace=read(ev/(key+'-time.json'))
    rows=trace['rows']
    assert len(rows)==sum(map(len,order)) and len(order)==8
    assert all(order[i]==order[i+1][::-1] for i in range(0,8,2))
    anchors=[];rel={};raw={};noise=[]
    for rnd,arms in enumerate(order):
        group=[r for r in rows if r['round']==rnd]
        assert [r['arm'] for r in group]==arms
        for slot,r in enumerate(group):
            assert r['thermal']<2 and r['index']==slot and len(r['gpu'])==10 and min(r['gpu'])>0
            raw.setdefault(r['arm'],[]).extend(r['gpu'])
        ids=[i for i,v in enumerate(arms) if v=='f15']
        values=np.array([reducer(r["gpu"]) for r in group])
        left,right=ids[:2] if rnd%2==0 else ids[-2:]
        assert right-left==1
        noise.append(abs(1-values[right]/values[left]))
        anchors.append(float(np.median(values[ids])))
        for a,b in zip(ids,ids[1:]):
            for j in range(a+1,b):
                local=np.interp(j,[a,b],values[[a,b]])
                rel.setdefault(arms[j],[]).append(1-values[j]/local)
    base=float(np.median(anchors))
    rel['f15']=[0.]*8
    limit=max(.05,float(2*np.median(noise)))
    result=dict(base=base,anchors=anchors,noise=noise,threshold=limit,arms={})
    costs={}
    for arm,d in rel.items():
        assert len(d)==8
        side=[float(np.median(d[j::2])) for j in range(2)]
        middle=float(np.median(d))
        costs[arm]=base*(1-middle)
        result['arms'][arm]=dict(raw50_95=np.percentile(raw[arm],[50,95]).tolist(),adjusted=costs[arm],fraction=middle,ms=base*middle,
            sides=side,signal=bool(abs(middle)>limit and min(middle*s for s in side)>0),pairs=d)
    second='z7' in costs
    assert len(costs)==(15 if second else 29)
    assert all(len(arms)==(18 if second else 34) and arms[0]==arms[-1]=='f15' for arms in order)
    dims,prefix=(3,'z') if second else (4,'f')
    def allocation(v):
        contributions=[]
        for path in permutations(range(dims)):
            contributions.append(np.zeros(dims))
            old=0
            for bit in path:
                new=old|(1<<bit)
                contributions[-1][bit]=v[prefix+str(new)]-v[prefix+str(old)]
                old=new
        added=np.mean(contributions,axis=0)
        if second:return [v['z0'],*added,v['f15']-v['z7']]
        return [v['empty'],v['plain']-v['empty'],v['f0']-v['plain'],*added]
    allocated=allocation(costs)
    assert abs(sum(allocated)-base)<1.e-8
    labels=['pass','mesh','baseMaterial','detail','diffuse','spec','shadow']
    if second:labels=['classified','far','clearNear','testedNear','unlabel']
    result['share']=dict(zip(labels,allocated))
    perRound=np.array([allocation({k:base*(1-d[i]) for k,d in rel.items()}) for i in range(8)])
    result['shareQuartiles']=dict(zip(labels,np.percentile(perRound,[25,75],axis=0).T.tolist()))
    # Sensitivity only. Retain the original eight rounds as the primary estimator.
    omit=allocation({k:float(np.median(anchors[2:])*(1-np.median(d[2:]))) for k,d in rel.items()})
    result['withoutFirstPair']=dict(zip(labels,omit))
    if second:return result
    result['jointLight']=costs['f15']-costs['f1']
    result['jointSpecShadow']=costs['f15']-costs['f3']
    result['coupling']=result['jointSpecShadow']-(2*base-costs['f11']-costs['f7'])
    return result
def zones(ev,k):
    z=np.load(ev/(k+'-zones.npz'))['counts'].astype(int)
    assert z.shape==(1640,2360,3) and ((0<=z)&(z<=4)).all()
    a,n,v=z.transpose(2,0,1)
    assert np.all((a>=n)&(n>=v))
    out=dict(samples=z.sum((0,1)).tolist(),near=float(n.sum()/a.sum()),tested=float(v.sum()/a.sum()),both=int(((n>0)&(a>n)).sum()))
    assert out['samples']==read(ev/'images.json')[k]['samples']
    for w,h in [(8,4),(4,8)]:
        def blocks(m):return m.reshape(1640//h,h,2360//w,w).sum((1,3))
        # Explicit 32-lane model. Count near and far pixel calls separately at mixed edges.
        near,far=blocks(n>0),blocks(a>n)
        clear=blocks(n-v)
        pure=clear==4*w*h
        mixed=(near>0)&(far>0)
        work=np.where(near>0,64,8*(far>0))
        pack=np.ceil((64*near+8*far)/32)
        out[str(w)+'x'+str(h)]=dict(groups=int((work>0).sum()),mixed=int(mixed.sum()),rounds=int(work.sum()),
            clearGroups=int(pure.sum()),clearFraction=float(clear[pure].sum()/clear.sum()),
            clearOfAll=float(clear[pure].sum()/a.sum()),
            onlyMixed=float(1-np.where(mixed,np.minimum(work,pack),work).sum()/work.sum()),
            allGroups=float(1-np.minimum(work,pack).sum()/work.sum()))
    return out
if __name__=='__main__':
    import sys
    ev=Path(sys.argv[1])
    for key in ['base','turn','low','high','rack']:
        if not (ev/(key+'-time.json')).is_file():continue
        r=kernel(key,ev)
        print(key,'base',r['base'],'noise/threshold',np.round([*r['noise'],r['threshold']],3))
        print('share',np.round(list(r['share'].values()),4))
        print('marginals',[(k,round(r['arms'][k]['ms'],3)) for k in ['f14','f13','f11','f7','noNear','noFar','noRough','noNormal','noWidth','scalar','isotropic','discard']])
