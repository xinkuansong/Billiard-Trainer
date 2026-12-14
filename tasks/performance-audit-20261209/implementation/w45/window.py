"""Time each snapshot write and associate it with the synchronous notification, not a nearby sample."""
from pathlib import Path
import sys,json,collections,statistics,hashlib
h=Path(__file__).resolve().parent
base=Path(sys.argv[1]);role=sys.argv[2]
assert role in ('control','isolated')
ev=base if role=='control' else base/'isolated/evidence'
out=h/role
read=lambda f:json.loads(f.read_bytes())
digest=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
motion=ev/'T1/motion.json'
raw=read(motion)['events']
def of(k):return [x for x in raw if x['k']==k]
z=of('pan41')[0]['t']
end=of('release')[0]['t']
ms=lambda t:round(1000*(t-z),6)
spans=[s for s in of('span')if s['main'] and z<=s['t']<end]
ui=sorted((r for r in of('ui44') if z<=r['t']<end),key=lambda r:r['t'])
pub=[v for v in ui if v['name']=='publish']
writes=sorted((r for r in of('write45') if z<=r['t']<end),key=lambda r:r['t'])
pages=[v for v in ui if v['name']=='page']
state=[v for v in of('state45')if v['where']=='page' and z<=v['t']<end]
assert len(state)==len(pages) and all(p['t']<=s['t'] for p,s in zip(pages,state))
assert all(v['stored'] for v in of('write45'))
assert all(a['end']<=b['t']for a,b in zip(writes,writes[1:]))
labels=[]
for v in writes:
    notify=[r for r in pub if v['t']<=r['t']<=v['end']]
    container=min((r for r in spans if r['t']<=v['t']<=v['end']<=r['end']),key=lambda r:r['end']-r['t'],default={'name':'outside'})
    labels.append(dict(at=ms(v['t']),stop=ms(v['end']),published=len(notify),changed=v['changed'],off=v['off'],
                       valid=v['present'],points=v['path'],span=container['name']))
assert all(r['published']==(0 if role=='isolated' and r['off'] else 1) for r in labels)
def region(stop):
    u=[r for r in ui if r['t']<stop]
    w=[r for r in labels if r['at']<ms(stop)]
    s=[v for v in state if v['t']<stop]
    o=[x for x in of('hud45')if z<=x['t']<stop]
    n=collections.Counter(r['name'] for r in u)
    refresh=[r for r in spans if r['name']=='refreshFreeAimPrediction'and r['t']<stop]
    callbacks=[r for r in spans if r['name']=='loupe'and r['t']<stop]
    return dict(ui=n,inputs=sum(z<=r['t']<stop for r in of('input')),writes=len(w),changed=sum(x['changed'] for x in w),
      same=len(w)-sum(x['changed']for x in w),published=sum(x['published']for x in w),sampledPages=len(s),
      off=sum(r['off']for r in w),snapshotsAtPage=sum(r['present']for r in s),
      statesEnabled=sum(r['enabled']for r in s),observers=sum(r['observers']for r in s),
      hudEvaluations=len(o),visible=sum(v['visible']for v in o),enabled=sum(v['enabled'] for v in o),hudPresent=sum(v['present']for v in o),
      projections=n['project'],placements=n['placement'],canvas=n['loupeCanvas'],callbacks=len(callbacks),
      predictionComputations=len(refresh),predictionCpuMs=round(sum(s['cpu']for s in refresh),6),
      otherNotifications=n['publish']-sum(x['published']for x in w))
def before(a,b,values,k):return [x for x in values if a<=x[k]<b]
segments=[]
left=0
for i,p in enumerate(pages):
    t=ms(p['t'])
    w=before(left,t,labels,'at')
    n=collections.Counter(r['name'] for r in ui if left<=ms(r['t'])<t)
    segments.append(dict(t=t,writes=len(w),published=sum(v['published']for v in w),changed=sum(v['changed']for v in w),
                         total=n['publish'],aim=n['aim'],busy=n['busy'],valid=n['valid'],ready=n['ready'],
                         hasSnapshot=state[i]['present'],observers=state[i]['observers']))
    left=t
def summarize(seq):
    return dict(allPages=len(seq),onlySnapshot=sum(r['total']==r['published']>0 for r in seq),
        withAim=sum(bool(r['aim'])for r in seq),noObservedPublish=sum(not r['total']for r in seq))
result=dict(arm=role,run=base.parent.name,pid=read(ev/'T1/done.json')['pid'],motion=digest(motion),duration=ms(end),early=region(z+.09),
    full=region(end),pageGroups=summarize(segments),firstPages=[p for p in segments if p['t']<90],
    firstSnapshots=[v for v in labels if v['at']<90],
    settings=[dict(**{k:v for k,v in s.items()if k!='t'},t=ms(s['t']))for s in of('state45') if s['where']!='page'],
    pages=segments,writes=labels)
out.mkdir(exist_ok=True)
(out/'window.json').write_text(json.dumps(result,indent=1)+'\n')
for k in ['early','full','pageGroups','firstPages','settings']:print(k,result[k])
