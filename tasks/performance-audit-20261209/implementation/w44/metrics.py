"""Read application and CPU events in common units. Never infer screen swaps from a request."""
import sys,json,hashlib,statistics,collections
from pathlib import Path
home=Path(__file__).resolve().parent
base=Path(sys.argv[1])
arm=sys.argv[2]
assert arm in ('control','isolated')
ev=base if arm=='control' else base/'isolated/evidence'
dst=home/arm
load=lambda f:json.loads(f.read_bytes())
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
rows=load(ev/'T1/motion.json')['events']
order=load(dst/'order.json')
frames=load(dst/'T1.json')
assert order['sha']==sha(ev/'T1/motion.json')==frames['sha256']['T1/motion.json']
assert (ev/'identity0.json').read_bytes()==(base/'identity0.json').read_bytes()
events=lambda k:[r for r in rows if r['k']==k]
z=events('pan41')[0]['t']
rel=events('release')[0]['t']
ms=lambda v:round((v-z)*1000,6)
r6=lambda v:round(v,6)
q95=lambda v:sorted(v)[(len(v)*95-1)//100]
def stats(x):
    if not x:return dict(n=0,ms=0)
    return dict(n=len(x),ms=r6(sum(x)),median=r6(statistics.median(x)),p95=r6(q95(x)),maximum=r6(max(x)))
def active(k):return [r for r in events(k) if z<=r['t']<rel]
raw=active('ui44')+active('canvas44')
signals=sorted([dict(t=ms(r['t']),label=r['name'],main=r['main']) for r in raw],key=lambda s:s['t'])
spans=active('span')
byname=lambda k:[v for v in spans if v['name']==k and v['main']]
def calls(k):return [x for x in active('canvas44') if x['name']==k]
ui=dict(collections.Counter(r['name']for r in active('ui44')))
render={}
for k in ('marks','camera','aimScale','carpet'):
    seq=calls(k)
    groups=collections.Counter((tuple(v['size']),tuple(v['values'])) for v in seq)
    render[k]=dict(main=sum(v['main'] for v in seq),unique=len(groups),cost=stats([v['cpu'] for v in seq]),
        wall=stats([(v['end']-v['t'])*1000 for v in seq]),first=[dict(size=size,params=vals,n=n) for (size,vals),n in groups.most_common(4)])
t=order['inputs']
requests=[f['issue']for f in order['frames']if 0<f['issue']<ms(rel)]
gaps=[r6(b-a)for a,b in zip(requests,requests[1:])]
pans=events('pan41')[:-1]
assert len(t)==len(pans)==len(active('input'))
lags=[1000*(r['t']-r['stamp'])for r in pans]
sol=[v for v in events('solve')if z<=v['end']<rel]
solves=[dict(gen=r['gen'],current=r['current'],start=ms(r['start']),end=ms(r['end']),received=ms(r['received']),
             wait=r6(1000*(min(rel,r['received'])-r['end']))) for r in sol]
data=dict(arm=arm,run=base.parent.name,path=str(ev.relative_to(base.parent)),motion=order['sha'],identity=sha(ev/'identity0.json'),
        pid=frames['status']['pid'],config=order['config'],release=ms(rel),input=len(t),activeRequests=len(requests),
        allDraws=len(order['frames']),firstInputs=t[:4],firstFrames=order['frames'][:4],
        firstSampleToRequest=[r6(v-t[0]['stamp'])for v in requests[:3]],firstGaps=gaps[:3],
        firstTicks=[ms(v['t'])for v in active('tick41')[:3]],largestGap=gaps.index(max(gaps))+1,
        requestGaps=stats(gaps),touchToCallback=stats(lags),ui=ui,canvas=render,
        firstSolve=solves[0],wait=stats([s['wait'] for s in solves]),compute=stats([s['end']-s['start'] for s in solves]),
        before=order['before'],after=order['after'],exactPose=order['poseCheck'],poseDiff=order['lastPoseDiff'],
        mainSpans={k:stats([v['cpu']for v in byname(k)])for k in ('updateUIView','sight','cameraCommit','requestLiveTrajectoryPreview','drawTrajectory')})
# The total-count hypothesis fails when release and a solver callback also commit.
# Preserve that result, and check each actual input against its own spans.
data['allSpanCountsEqualInputCount']=(data['mainSpans']['requestLiveTrajectoryPreview']['n']==data['mainSpans']['cameraCommit']['n']==len(t))
nudges=byname('nudgeP01TableFreeAim')
assert len(nudges)==len(t)
data['additionalSpans']={}
for k in ['requestLiveTrajectoryPreview','cameraCommit']:
    seq=byname(k)
    def contains(n,v):return n['t']<=v['t']<=v['end']<=n['end']
    assert all(sum(contains(n,v) for v in seq)==1 for n in nudges)
    extra=[v for v in seq if not any(contains(n,v) for n in nudges)]
    assert len(seq)==len(t)+len(extra)
    data['additionalSpans'][k]=[dict(start=ms(v['t']),end=ms(v['end']),
        inRelease=pans[-1]['t']<events('pan41')[-1]['t']<=v['t']<=v['end']<=rel,
        enclosing=[s['name']for s in spans if s is not v and s['main'] and contains(s,v)])for v in extra]
data['system']=None
if (dst/'blocked.json').exists():
    b=load(dst/'blocked.json');a=load(dst/'alignment.json')
    assert a['motionSha']==order['sha'] and b['pid']==a['pid']==data['pid']
    assert abs(sum(b['all']['states'].values())-ms(rel))<.00001
    assert requests==[v['at'] for v in a['requests']]
    roots=b['roots']
    assert all(0<=r['a']<=r['b']<=ms(rel)for r in roots)
    iq=[v for v in b['blocked'] if v['imageQueue']]
    assert all(v['switch'] and v['resume'] and sum(r['a']<=v['start']<v['end']<=r['inner']for r in roots)==1 for v in iq)
    ratio=lambda v:r6(100*v/ms(rel))
    data['system']=dict(all=b['all'],runningPct=ratio(b['all']['states']['Running']),queuePct=ratio(b['all']['queueMs']),
            roots=len(roots),sleepingRoots=sum(r['sleeps']>0 for r in roots),sleeps=len(iq),early=b['gaps'][:3],
            solveOverlapMs=r6(sum(r['queueMs']for r in b['solveWait'])),rootRate=r6(len(roots)*1000/ms(rel)))
    partitions=[]
    left=0
    for root in roots:
        def cnt(lo,hi):return dict(collections.Counter(x['label']for x in signals if lo<=x['t']<hi))
        partitions.append(dict(start=root['a'],end=root['b'],inner=root['inner'],cmd=root['cmd'],queue=root['queueMs'],
            preceding=cnt(left,root['a']),during=cnt(root['a'],root['b'])))
        left=root['b']
    data['system']['rootWithDraw']={k:dict(before=sum(k in r['preceding'] for r in partitions),
        inside=sum(k in r['during'] for r in partitions))for k in render}
    (dst/'intervals.json').write_text(json.dumps(dict(partitions=partitions,labels=signals,solves=solves),indent=1)+'\n')
(dst/'metrics.json').write_text(json.dumps(data,indent=2)+'\n')
for k in ['pid','input','activeRequests','firstSampleToRequest','firstGaps','ui','canvas','touchToCallback','wait','firstSolve','poseDiff','system']:
    print(k,data[k])
