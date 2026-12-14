"""Prefix sums of the measured sixty frames, keeping generation in frame zero."""
from check import job
from make import *
def calculate(route):
    rows=json.loads(sealed(route+'.json',job))['rows']
    output={}
    for i,label in enumerate(['first','third']):
        sums=[]
        for r in range(8):
            t=[x for x in rows if x['view']==i and x['round']==r]
            j=[p['tag'] for p in t].index('D')
            x=np.array([v['gpu']for v in t])
            baseline=.5*(x[j-1]+x[j+1])
            sums.append(1-np.cumsum(x[j])/np.cumsum(baseline))
        sums=np.array(sums)
        net=np.median(sums,axis=0)
        def beyond(x):
            idx=np.where(np.minimum.accumulate(x[::-1])[::-1]>0)[0]
            return int(idx[0]+1) if len(idx) else None
        print(route,label,np.round(100*net[[0,4,9,11,19,29,44,59]],2),beyond(net),beyond(sums.min(0)))
        output[label]=dict(median=net.tolist(),positiveThroughEnd=beyond(net),everyPairThroughEnd=beyond(sums.min(0)),
            wins=(sums>0).sum(0).tolist(),byRound=sums.tolist())
    return output
if __name__=='__main__':
    out={k:calculate(k)for k in ('W30','B3')}
    (here/'prefix.json').write_text(json.dumps(out,allow_nan=False,indent=1)+'\n')
