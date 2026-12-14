"""Read existing UI run artifacts. No replays, tolerance matching or device operations."""
import json,sys,hashlib,struct
from collections import Counter,defaultdict
from pathlib import Path
if not __debug__:
    raise RuntimeError("Checks must be enabled")
root=Path(sys.argv[1])
hashes={}
def read(file):
    raw=(root/file).read_bytes()
    hashes[file]=hashlib.sha256(raw).hexdigest()
    return json.loads(raw)

summary=read('summary.json')
identity=read('identity.json')
data=read('d24-2.json')
assert summary['totalTestCount']==summary['passedTests']==1
assert summary['failedTests']==summary['skippedTests']==data['overflow']==0
assert identity['selector'] in (root/'details.json').read_text()
assert all(r==0 for r in read('task-install-cleanup.json').values())
rows=sorted(data['rows'],key=lambda r:r['t'])
byname=defaultdict(list)
for row in rows:
    byname[row['name']].append(row)
def only(rs):
    assert len(rs)==1,(len(rs),rs[:2])
    return rs[0]

def count(rs,field):
    return dict(Counter(int(x[field]) for x in rs))

begins=[x for x in byname['pan'] if x['a']==1]
releases=[x for x in byname['pan'] if x['a']==3]
assert len(begins)==len(releases)==2
res=dict(run=str(root),sha=hashes,snapshot=identity['base'],udid=identity['udid'],pid=data['pid'],
         events=len(rows),presentation='unavailable in simulator',gestures={})
for camera,start,end in zip([1,3],begins,releases):
    src=start['source']
    assert end['source']==src
    zero=end['t']
    def ms(t):
        return round(1000*(t-zero),4)
    def take(name,lo=zero,hi=zero+.85):
        return [x for x in byname[name] if x['source'] in (0,src) and lo<=x['t']<=hi]
    aims=take('aim',start['t'])
    assert len(aims)>=10 and all(a['c']==camera for a in aims)
    terminal=only([x for x in take('panEnd') if x['a']==3])
    renewed=take('extend',zero,terminal['t'])
    assert renewed and all(abs(ms(x['a'])-ms(x['t'])-500)<1 for x in renewed)
    current=only(take('current'))
    generation=current['a']
    proof={}
    for k in ['queued','delivery','attached','current','applied']:
        point=only([x for x in take(k) if x['a']==generation])
        proof[k]=ms(point['t'])
    assert list(proof.values())==sorted(proof.values())
    att=only([x for x in take('attached') if x['a']==generation])
    assert att['b']>0 and att['c']>0
    decisions=take('decision')
    # Two reads separated by time can cross a deadline. Do not count such rows as exclusive.
    disagreements=[x for x in decisions if bool(x['a'])!=bool(x['c'])]
    exclusive=[x for x in decisions if x['a']==256 and x['c']==1]
    stops=[x for x in decisions if x['c']==0]
    assert stops
    frameRows=[]
    for w in take('will'):
        def same(name):
            return [r for r in take(name,zero,zero+1.1) if r['a']==w['a']]
        did=only(same('did'))
        anim=only(same('animations'))
        assert w['t']<=did['t']<=anim['t']
        nodes=[same(phase+'Node') for phase in ('will','did')]
        hasNode=all(len(v)==1 and v[0]['b']==generation and v[0]['c']==att['c'] for v in nodes)
        targets=[only(same(phase+'Target')) for phase in ('will','did')]
        ids={int(x[key]) for x in targets for key in ('b','c') if x[key]!=0}
        previous=take('decision',zero-.25,w['t'])
        pose=tuple(w['pose'])
        assert len(pose)==16
        decision=previous[-1] if previous else None
        frameRows.append(dict(will=ms(w['t']),did=ms(did['t']),stamp=w['a'],animated=bool(anim['b']),
            latestMask=int(decision['a']) if decision else None,
            deadlineOnly=bool(decision and decision in exclusive and w['t']<decision['b']),
            hasNode=hasNode,pose=pose,targets=sorted(ids)))
    unique={tuple(f['pose']) for f in frameRows}
    poseDigest=hashlib.sha256(struct.pack('<16I',*frameRows[-1]['pose'])).hexdigest()
    receipts=[dict(stamp=x['a'],gen=x['b'],revision=x['c'],at=ms(x['t'])) for x in take('receipt')]
    consume=[dict(deadline=ms(x['a']),gen=x['b'],revision=x['c'],at=ms(x['t'])) for x in take('consumed')]
    # The decision records tailTime from before consume(). Pair the actual writes
    # inside the same main-thread pacing invocation, without nearest-time matching.
    spans=[]
    pacing=[x for x in data['rows'] if x['name'] in ('pacingBegin','pacingEnd','consumed','decision')]
    for consumed in take('consumed'):
        i=only([j for j,x in enumerate(pacing) if x is consumed])
        begin,mark,choice,finish=pacing[i-1:i+3]
        assert (begin['name'],choice['name'],finish['name'])==('pacingBegin','decision','pacingEnd')
        assert choice is stops[0] and choice['source']==mark['source']==src and choice['a']==0
        assert begin['t']<=choice['t']<=mark['t']<=finish['t']
        spans.append(dict(begin=ms(begin['t']),sample=ms(choice['t']),consume=ms(mark['t']),end=ms(finish['t'])))
    later=[ms(x['t']) for x in take('lateRedraw')]
    record=[dict(deadline=ms(x['a']),at=ms(x['t'])) for x in take('armed')]
    for f in frameRows:
        f.pop('pose')
    draws=[f for f in frameRows if f['hasNode'] and f['will']>=proof['applied']]
    assert draws
    lastEvent=max(ms(x['t']) for name in ['geometryEnd','trajectoryEnd','updateUIViewEnd','applied'] for x in take(name))
    settled=[f for f in draws if f['will']>lastEvent]
    after=[f for f in settled[1:] if f['deadlineOnly'] and not f['animated'] and f['will']>settled[0]['did']]
    checks={name:[ms(x['t']) for x in take(name)] for name in ['trajectoryEnd','geometryEnd','updateUIViewEnd']}
    clocks=[dict(at=ms(x['t']),mask=int(x['a']),active=bool(x['c']),expires=ms(x['b'])) for x in decisions]
    tail=[f for f in frameRows if f['will']>ms(stops[0]['t'])]
    postIdle=dict(draws=len(tail),lastDid=frameRows[-1]['did'],displayTicks=len(take('display',stops[0]['t'])),
                  subsequentActive=sum(x['t']>stops[0]['t'] and bool(x['c']) for x in decisions),
                  willIntervals=[round(y['will']-x['will'],4) for x,y in zip(tail,tail[1:])])
    res['gestures'][camera]=dict(inputCount=len(aims),angleDelta=sum(x['a'] for x in aims),
         panX=[start['b'],end['b']],panY=[start['c'],end['c']],lastPoseSHA=poseDigest,
         receipts=receipts,consumed=consume,pacingSpans=spans,postIdle=postIdle,
         lateInvalidations=later,armed=record,terminalEnd=ms(terminal['t']),
         renewals=[dict(at=ms(x['t']),deadline=ms(x['a'])) for x in take('extend')],
         decisions=count(decisions,'a'),disagreements=len(disagreements),deadlineOnly=len(exclusive),
         idle=[ms(x['t']) for x in stops],generation=generation,nodeCount=att['b'],proof=proof,
         distinctPoses=len(unique),frameCount=len(frameRows),animated=sum(f['animated'] for f in frameRows),
         nodeFrames=len(draws),firstNodeWill=draws[0]['will'],firstNodeDid=draws[0]['did'],
         lastObservedUpdate=lastEvent,onlyDeadlineAfterLastUpdate=len(after) if len(unique)==1 else None,
         firstPostUpdateDid=settled[0]['did'] if settled else None,
         potentialFrameTimes=[f['will'] for f in after],updates=checks,clock=clocks,trace=frameRows)
left=res["gestures"][1]
idled=releases[0]["t"]+left["idle"][0]/1000
switch=[r for r in byname['decision'] if r['source']==begins[1]['source'] and idled+.1<r['t']<begins[1]['t']]
active=[r for r in switch if r['c']==1]
res['switch']=dict(reawakened=bool(active),returnedToIdle=bool(active and any(r['c']==0 and r['t']>active[-1]['t'] for r in switch)),
                   cameraFrames=sum(1 for r in byname['will'] if idled+.1<r['t']<begins[1]['t'] and r['source']==begins[1]['source']))
print(json.dumps(res,indent=2))
