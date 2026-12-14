"""Count observed objectWillChange events by innermost measured function. Do not guess property names."""
from pathlib import Path
import sys,json,collections,hashlib
home=Path(__file__).resolve().parent
base=Path(sys.argv[1])
result={}
for role,ev in [('control',base),('isolated',base/'isolated/evidence')]:
    motion=ev/'T1/motion.json'
    data=json.loads(motion.read_bytes())['events']
    m=json.loads((home/role/'metrics.json').read_bytes())
    assert hashlib.sha256(motion.read_bytes()).hexdigest()==m['motion']
    begin=next(r['t']for r in data if r['k']=='pan41')
    end=next(r['t']for r in data if r['k']=='release')
    def group(k):return [r for r in data if r['k']==k and begin<=r['t']<end]
    spans=[r for r in group('span')if r['main']]
    records=[r for r in group('ui44')if r['name']=='publish']
    assert len(records)==m['ui']['publish'] and all(r['main']for r in records)
    hits=collections.Counter()
    byCall=collections.Counter()
    for r in records:
        inner=min((i for i,s in enumerate(spans) if s['t']<=r['t']<s['end']),key=lambda i:spans[i]['end']-spans[i]['t'],default=None)
        hits[spans[inner]['name']if inner!=None else 'other']+=1
        if inner!=None:byCall[inner]+=1
    dist={k:dict(collections.Counter(byCall[i]for i,x in enumerate(spans)if x['name']==k))for k in hits if k!='other'}
    result[role]=dict(sha=m['motion'],total=len(records),innermost=hits,eventsPerCall=dist)
    print(role,hits,dist['refreshFreeAimPrediction'],dist['refreshFreeAimOverlay'])
(home/'publications.json').write_text(json.dumps(result,indent=2)+'\n')
