"""Full W53 capture check stays failed. Independently require complete assignment through release."""
from pathlib import Path
import sys,json,hashlib,collections,statistics as st
h=Path(__file__).resolve().parent
sys.path.insert(0,str(h.parent/'w51'))
from events import match
d=Path(sys.argv[1]);p=d/'direct.json'
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
r=json.loads(p.read_bytes())
assert sha(h.parent/'w51/events.py')==json.loads((h.parent/'w53/identity.json').read_bytes())['w51Match']
pans,x,rec,frames,start,seen,on,intervals=match(r)
kind=lambda k:sorted([z for z in r['frames']if z['event']==k],key=lambda z:z['id'])
g,w,y,c=map(kind,('get','will','did','gpu53'))
strict=len(g)==len(w)==len(y)==len(rec)==len({v['drawable']for v in g})
assert set(rec)=={v['id']for v in g}
gpu={v['drawable']:v for v in c}
assert len(gpu)==len(c)
live=[v for v in g if v['start']<=r['release']]
t0=w[0]['time']
delta=lambda a,b:round(1000*(a-b),5)
record=dict(allCaptureCountPass=strict,counts=collections.Counter(v['event']for v in r['frames']),
            unpairedTail=[dict(index=i+1,get=z,shown=rec[z['id']],afterReleaseMs=delta(z['time'],r['release']))for i,z in enumerate(g)if i>=len(w)])
# Keep the request straddling release and check its completion too.
completed=[z for z in live if z['time']<=r['release']]
assert len(completed)==len([v for v in w if v['time']<=r['release']])==len([v for v in y if v['time']<=r['release']])
assert len(live)<=len(w) and len(live)<=len(y)
record['spansRelease']=[dict(index=i+1,startMs=delta(v['start'],r['release']),endMs=delta(v['time'],r['release']))for i,v in enumerate(live)if v['time']>r['release']]
assert all(z['afterReleaseMs']>0 and z['shown']>r['release']for z in record['unpairedTail'])
raw=json.loads((d/'display.json').read_bytes())['frames']
rows=[]
pairs={a['frame']:i for i,a in seen.items()}
for i,z in enumerate(live):
    t=rec[z['id']]
    a=w[i];b=y[i];cmd=gpu[z['drawable']]
    assert (z['width'],z['height'])==(2360,1640)
    assert cmd['ok'] and cmd['issued']<=cmd['entered']<=z['start']<=z['time']<=cmd['encode']<=a['time']<=b['time']<=cmd['submit']<=cmd['gpuStart']<=cmd['gpuEnd']<=cmd['callback']
    assert i==0 or y[i-1]['time']<=z['start']
    assert raw[i]['drawable']==z['drawable'] and raw[i]['possible']==1
    if t:assert raw[i]['confirmed'] and t>=cmd['gpuEnd']
    row=dict(k=i+1,end=delta(cmd['gpuEnd'],t0),sample=delta(a['time'],t0),age=delta(t,a['time'])if t else None,
             input=pairs.get(i+1),active=start<=t<r['release'])
    if row['input']:row['inputToPresent']=delta(t,x[row['input']-1]['t'])
    rows.append(row)
assert sum(z['active']for z in rows)==len(on)
assert len(seen)==sum(bool(z['input'])for z in rows)
exec((h.parent/'w53/pan.py').read_text().split('refs=read')[0])
summ=lambda col:stats([dict(x=v)for v in col],'x')
late=[z for z in rows if z['active']and z['sample']>=300]
rpt=dict(sha=sha(p),pid=r['pid'],env=r['environment'],end=r['end'],accepted=len(x),during=len(on),directions=len(seen),rows=rows,fullCheck=record,
    long=[b['frame']for a,b in zip(frames,frames[1:])if start<=a['at']<b['at']<=r['release']and delta(b['at'],a['at'])>25],
    lateAge=stats(late,'age'),lateInput=stats(late,'inputToPresent'),firstMs=delta(next(iter(seen.values()))['at'],start),
    groups=dict(matched=dict(metrics=dict(inputToPresent=stats(rows,'inputToPresent')))),latest=seen.get(len(x)),
    lastKept=r['after']['aim']==x[-1]['aim'],idle=r['rest'],solved=r['current'],released=not r['after']['drag'],
    directionGaps=summ([delta(b['at'],a['at'])for a,b in zip(list(seen.values()),list(seen.values())[1:])]),
    zero=[i+1 for i,z in enumerate(g)if not rec[z['id']]],missing=[i+1 for i,z in enumerate(g)if z['drawable']not in gpu])
(d/'pan.json').write_text(json.dumps(rpt,indent=1))
print(len(live),len(on),len(seen),record['counts'],rpt['lateInput'])
