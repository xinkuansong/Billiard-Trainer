"""Join measured input spans and drawable acquisitions on their monotonic clock."""
import json,hashlib,statistics,sys
from pathlib import Path
root=Path(__file__).resolve().parent
def read(file):return json.loads(file.read_text())
prev=read(root.parent/'w36/summary.json')['results']
cur=read(root/'D1.json')
keys=['sight','cameraCommit','matrix','requestLiveTrajectoryPreview']
result={}
for k in ['B2','C1','D1']:
    rec=prev[k] if k!='D1' else cur['result']
    path=Path(rec['raw'])/'motion.json'
    if not path.exists():path=Path('output/local-test-runs')/path.parents[2].name/'evidence'/k/'motion.json'
    assert hashlib.sha256(path.read_bytes()).hexdigest()==rec['sha256']
    log=read(path)['events']
    gets=sorted([r for r in log if r['k']=='get' and r['custom']==(k=='C1')],key=lambda x:x['t'])
    assert all(x['t']<=x['end']<=y['t'] for x,y in zip(gets,gets[1:]))
    g={'hash':rec['sha256'],'modes':[]}
    for n in (0,1):
        xs=[r for r in log if r['k']=='input' and r['n']==n]
        assert len(xs)==72
        batch={key:[] for key in keys}
        for x in xs:
            for name in keys:
                spans=[r for r in log if r['k']=='span' and r['main'] and r['name']==name and x['start']<=r['t']<=r['end']<=x['end']]
                assert len(spans)==(0 if (n and name=='sight') else 1)
                for r in spans:
                    hit=[v for v in gets if v['t']<=r['t']<v['end']]
                    if not hit:continue
                    v=hit[0]
                    batch[name].append(dict(input=x['i']%72+1,drawable=v['j'],get=1000*(v['end']-v['t']),
                                      left=1000*(v['end']-r['t']),duration=1000*(r['end']-r['t']),
                                      cpu=r['cpu'],returnedAfter=r['end']>=v['end']))
        rows={}
        for key,v in batch.items():
            part=[a for a in v if a['get']>5 and a['left']>1]
            rows[key]=dict(total=len(v),after=sum(a['returnedAfter'] for a in v),
                long=len(part),longAfter=sum(a['returnedAfter'] for a in part),events=v)
            print(k,n,key,[(rows[key][f]) for f in ['after','total','longAfter','long']])
        g['modes'].append(rows)
    result[k]=g
(root/'overlap.json').write_text(json.dumps(result,indent=1))
