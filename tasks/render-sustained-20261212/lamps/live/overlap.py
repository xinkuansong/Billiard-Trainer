"""Measure time overlap only. Different threads may run concurrently."""
import sys,json,math,statistics
from pathlib import Path
root=Path(sys.argv[1])
def unions(spans):
    out=[]
    for a,b in sorted(spans):
        if out and out[-1][1]>=a:out[-1][1]=max(b,out[-1][1])
        elif b>a:out.append([a,b])
    return out
def length(a):return 1000*sum(r-l for l,r in a)
def intersect(a,b):return unions((max(l,x),min(r,y)) for l,r in a for x,y in b)
def p95(seq):return sorted(seq)[math.ceil(.95*len(seq))-1]
data={}
for name in ('A1','B1','B2','A2'):
    e=json.loads((root/name/'motion.json').read_text())['events']
    data[name]={}
    for n in (0,1):
        inputs=[r for r in e if r['k']=='input' and r['n']==n]
        a,b=inputs[0]['wake'],next(r['t'] for r in e if r['k']=='release' and r['n']==n)
        windows={'api':unions((r['start'],r['end']) for r in inputs),
            'afterDeadline':unions((r['end']+.011793,nextWake) for r,nextWake in zip(inputs,[x['wake'] for x in inputs[1:]]+[b]))}
        gaps=unions((r['t'],r['end']) for r in e if r['k']=='get')
        frames=sorted([r for r in e if r['k']=='will' and a<=r['t']<b],key=lambda r:r['t'])
        poseTimes=[y['t'] for x,y in zip(frames,frames[1:]) if x['pose']!=y['pose']]
        waits=[1000*(y-x) for x,y in zip(poseTimes,poseTimes[1:])]
        result=dict(movingPoseCount=len(poseTimes),meanPoseGapMs=statistics.mean(waits),p95PoseGapMs=p95(waits),
            maxPoseGapMs=max(waits),drawerOccupiedPct=100*length(intersect(gaps,[(a,b)]))/(1000*(b-a)))
        for key,spans in windows.items():
            result[key+'Ms']=length(spans)
            result[key+'OverlapMs']=length(intersect(gaps,spans))
            result[key+'OverlapPct']=100*result[key+'OverlapMs']/length(spans)
        data[name][['first','third'][n]]=result
        print(name,n,[round(v,2) for v in result.values()])
Path(__file__).with_name('overlap.json').write_text(json.dumps(data,indent=2)+'\n')
