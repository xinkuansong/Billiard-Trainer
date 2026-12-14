import json,itertools
from pathlib import Path
import numpy as np
def read(f):return json.loads(f.read_bytes())
def measure(ev,name,reducer=np.mean):
    order=read(ev/'orders.json')
    assert len(order)==12 and all(order[i]==order[i+1][::-1] for i in range(0,12,2))
    trace=read(ev/(name+'-time.json'))
    rows=trace['rows']
    assert len(rows)==sum(map(len,order))
    rel={};raw={};ages=[];anchors=[]
    for i,seq in enumerate(order):
        r=[q for q in rows if q['round']==i]
        assert [q['arm'] for q in r]==seq and len(seq)==11
        for j,q in enumerate(r):
            assert q['index']==j and len(q['gpu'])==10 and min(q['gpu'])>0 and q['thermal']<2
            raw.setdefault(q['arm'],[]).extend(q['gpu'])
        ids=np.where(np.array(seq)=='W')[0]
        assert len(ids)==4 and ids[0]==0 and ids[-1]==10
        vals=np.array([reducer(q['gpu']) for q in r])
        anchors.append(np.median(vals[ids]))
        for a,b in zip(ids,ids[1:]):
            if b-a==1:ages.append(abs(1-vals[b]/vals[a]))
            for pos in range(a+1,b):
                rel.setdefault(seq[pos],[]).append(vals[pos]/np.interp(pos,[a,b],vals[[a,b]]))
    assert len(ages)==12 and all(len(d)==12 for d in rel.values())
    rel['W']=[1.]*12
    limit=max(.05,2*np.median(ages))
    out=dict(thermal=sorted(set(q['thermal'] for q in rows)),base=np.median(anchors),anchors=anchors,noise=ages,threshold=limit,
         times={k:np.percentile(v,[50,95]).tolist() for k,v in raw.items()},tests={})
    for alt,ref in [(a,'W') for a in rel if a!='W']+[(a,'P2') for a in rel if a not in ('P2','W')]+([('R','readOnly'),('R','Q')] if 'R' in rel else [('G','C'),('J','F'),('I','G'),('K','J')] if 'G' in rel else ([('C','U'),('D','V'),('E','C'),('F','U')] if 'C' in rel else [('U','L'),('K','U')])):
        gain=1-np.array(rel[alt])/np.array(rel[ref])
        sides=[np.median(gain[i::2]) for i in (0,1)]
        m=np.median(gain)
        out['tests'][alt+'-'+ref]=dict(median=m,sides=sides,faster=int((gain>0).sum()),pairs=gain.tolist(),
          signal=bool(m>limit and min(sides)>0),quartiles=np.percentile(gain,[25,75]).tolist())
    return out
if __name__=='__main__':
    import sys
    ev=Path(sys.argv[1])
    for k in ['base','turn','low','high','rack']:
        if not (ev/(k+'-time.json')).exists():continue
        t=measure(ev,k)
        print(k,t['thermal'],round(t['base'],3),round(np.median(t['noise'])*100,2),[(n,round(v['median']*100,2),'+' if v['signal'] else '') for n,v in sorted(t['tests'].items())])
