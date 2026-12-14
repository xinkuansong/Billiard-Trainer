"""Count model events, deliveries and view evaluations on the gesture's own clock."""
from pathlib import Path
from collections import Counter
import sys,json,hashlib,math
h=Path(__file__).resolve().parent
base=Path(sys.argv[1])
role=sys.argv[2]
assert role in ('control','isolated')
out=h/role
out.mkdir(exist_ok=True)
ev=base if role=='control'else base/'isolated/evidence'
source=(ev/'T1/motion.json').read_bytes()
d=json.loads(source)['events']
def rows(k):return [r for r in d if r['k']==k]
z=rows('pan41')[0]['t']
end=rows('release')[0]['t']
ms=lambda t:round((t-z)*1e3,6)
active=lambda k:sorted([r for r in rows(k)if z<=r['t']<end],key=lambda s:s['t'])
signals=active('ui44')
inputs=active('input')
wheel=[s for s in active('gain46') if s['where']=='wheel']
target=[s for s in active('gain46')if s['where']=='input']
assert len(inputs)==len(target) and len(wheel)>0
def direction(s):return [s['x'],s['z']]
assert all(direction(t)==[i['aim'][0],i['aim'][2]] and i['t']<=t['t']for i,t in zip(inputs,target))
assert all(x['off'] and x['table'] and x['busy'] and not x['feasible'] for x in target)
# Match each wheel evaluation against the latest input whose synchronous handler has already run.
checks=[]
for s in wheel:
    available=[(i,v)for i,v in enumerate(target,1) if v['t']<=s['t']]
    if not available:continue
    i,v=available[-1]
    checks.append(dict(at=ms(s['t']),input=i,direction=direction(s),expectedDirection=direction(v),
                       observed=s['gain'],expected=v['gain'],match=direction(s)==direction(v) and s['gain']==v['gain']))
groups=[]
prev=z
for s in [r for r in signals if r['name']=='page']:
    ct=Counter(r['name']for r in signals if prev<=r['t']<s['t'])
    groups.append(dict(t=ms(s['t']),calls=ct))
    prev=s['t']
def region(stop):
    ui=Counter(r['name']for r in signals if r['t']<stop)
    state=[r for r in active('state45') if r['where']=='page'and r['t']<stop]
    hud=[r for r in active('hud45')if r['t']<stop]
    gain=[r for r in wheel if r['t']<stop]
    spans=[s for s in active('span') if s['main'] and s['t']<stop]
    assert len(state)==ui['page'] and all(x['daily'] and x['view3D'] and x['configured'] and not x['enabled']for x in state)
    return dict(ui=ui,inputs=sum(s['t']<stop for s in inputs),sampledPages=len(state),wheel=len(gain),
        visible=sum(s['visible']for s in hud),hudEvaluations=len(hud),canvas=ui['loupeCanvas'],
        projections=ui['project'],placements=ui['placement'],callbacks=sum(r['name']=='loupe'for r in spans),
        updateUIView=sum(s['name']=='updateUIView'for s in spans),
        camera=sum(s['name']=='cameraCommit'for s in spans),preview=sum(s['name']=='requestLiveTrajectoryPreview'for s in spans))
full=region(end)
ui=full['ui']
assert ui['forward']+ui['local']==ui['publish'] and ui['aim']==len(inputs)
assert ui['local']==(ui['eligible']if role=='isolated' else 0)
assert not any(full[k]for k in ('visible','canvas','projections','placements','callbacks'))
observed=set(s['input']for s in checks)
stats=dict(observed=len(checks),noMatch=sum(not s['match']for s in checks),uniqueDirectionsSampled=len(observed),
    distinctGain=len(set(v['gain']for v in target)),last=len(inputs)in observed,inputsNotSampled=[i for i in range(1,len(inputs)+1)if i not in observed])
result=dict(arm=role,pid=json.loads((ev/'T1/done.json').read_bytes())['pid'],motion=hashlib.sha256(source).hexdigest(),
    full=full,early=region(z+.09),firstPages=[r for r in groups if r['t']<90],pages=groups,gain=stats,checks=checks,
    sourceGains=[dict(at=ms(x['t']),direction=direction(x),gain=x['gain'])for x in target])
(out/'window.json').write_text(json.dumps(result,indent=1)+'\n')
for k in ['full','early','gain']:print(k,result[k])
assert checks and not stats['noMatch']
