"""Offline W74 only. Preserve the observed set of selected requests; never manufacture a solve."""
from pathlib import Path
from collections import Counter
import statistics as st,json,hashlib,math
if not __debug__:raise RuntimeError('assertions required')
h=Path(__file__).resolve().parent
root=h.parents[4]
p=root/'output/performance-daily-wave74-20261214/device/direct'
run=root/'output/local-test-runs/d396e8825f06478fb880f2c1e38cd847'
deadline=root/'tasks/performance-control/research/deadline.json'
read=lambda f:json.loads(f.read_bytes())
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
d=read(deadline)
assert {k:sha(p/k)for k in ('state.json','block.json')}==d['source']
source=read(run/'evidence/before.json')
assert sha(run/'evidence/before.json')==read(run/'run.json')['evidence_sha256']['before.json']
names=('PositionPlayViewModel.swift','FreePlayView.swift','CameraRig.swift','PositionPlayShotSolver.swift',
       'AngleTrainingScene.swift','AngleSceneView.swift','PositionPlayModels.swift','DirectPotBankFallback.swift')
fixed={k:v['sha256']for k,v in source.items()if Path(k).name in names}
assert len(fixed)==8 and all(sha(root/k)==v for k,v in fixed.items())
s=read(p/'state.json')
assert s['pid']==1329 and not s['invalid']
q,r,w,req=[{e['g']:e for e in s['events71'] if e['stage'] in kinds}for kinds in
           [('queue',),('return',),('routeEnd','applyEnd'),('request',)]]
assert len(req)==80 and list(q)==list(r)==list(w) and len(q)==31 and all(not v['cancel']for v in r.values())
assert list(q)==[z['g']for z in s['results71']] and all(z['full'] and z['feasible'] for z in s['results71'])
frames={v['request']:v for v in d['frames'] if v['drag']}
assert len(frames)==59 and list(frames)==list(range(26,85))
selected=[g for g in frames if g in q]
assert len(selected)==23
ms=lambda v:v*1000
def desc(xs):
 v=sorted(xs)
 return dict(n=len(v),min=v[0],median=st.median(v),p95=v[math.ceil(.95*len(v))-1],max=v[-1],total=sum(v))
def intervals(n,key):
    return [(e['start'],e['end'])for e in s['intervals74']if e['n']==n and e['name']==key and e['start']<s['lift']]
def overlap(parts,t0,t1):
    return sum(max(0,min(y,t1)-max(x,t0))for x,y in parts)
ticks=read(p/'block.json')['events']
poses={tuple(v['pose'][12:15]):v['index']+5 for v in s['steps']}
shown={z['id']:z['time'] for z in ticks if z['event']=='shown'}
def stream(tag,key):
    return sorted((v for v in ticks if v['event']==tag),key=lambda v:v[key])
wills=stream('will','start')
actualWill={}
for frame,get,gpu in zip(wills,stream('get','start'),stream('gpu74','encode'),strict=True):
    if frame['start']<wills[0]['start']+.300 or not 0<shown[get['id']]<s['lift']:continue
    g=poses[tuple(frame['p'][12:15])]
    assert g not in actualWill and abs(gpu['beforePresent']-req[g]['t']-frames[g]['fromRequestToEndMS']/1000)<1e-8
    actualWill[g]=frame['start']
assert list(actualWill)==list(frames)
byGen={}
for g,f in frames.items():
    v=req[g]
    n=v['n']
    step=s['steps'][n-1]
    assert step['index']==n==f['camera'] and v['aim']==step['aim']
    cue,=intervals(n,'cue')
    preview,=intervals(n,'previewRequest')
    sight=intervals(n,'sight')
    assert len(sight)==18 and all(x[1]<=y[0]for x,y in zip(sight,sight[1:]))
    h0,h1=sight[0][0],sight[-1][1]
    t0=preview[1]
    assert step['begin']<=preview[0]<=v['t']<cue[0]<cue[1]<=t0<=h0<h1<=step['end']
    prev=max(k for k in q if k<g)
    prevQ=q[prev]['queued']
    # livePreviewLastStart is written just before queuedAt. A deadline based on
    # queuedAt cannot claim an earlier admissible slot than the actual timer.
    due=prevQ+1/24
    assert v['scheduled']!=v['flight']
    end=v['t']+f['fromRequestToEndMS']/1000
    assert actualWill[g]<=end
    z=byGen[g]=dict(n=n,g=g,previous=prev,scheduled=v['scheduled'],flight=v['flight'],selected=g in q,
        safeSnapshotAt=t0,request=v['t'],deadlineProxy=due,will=actualWill[g],beforePresent=end,
        sight=sight,callbackEnd=step['end'],sightMS=ms(sum(y-x for x,y in sight)),
        dueVsPreviewEndMS=ms(due-t0),dueVsSightEndMS=ms(due-h1),remainingMS=ms(end-t0))
    if g not in q:continue
    front=q[g]['queued']
    started,done,deliver=[r[g][k]for k in ('start','end','delivery')]
    assert not v['flight'] and v['scheduled'] and step['end']<=front<=started<=done<=deliver<=w[g]['t']
    assert front>=due and prevQ<r[prev]['delivery']<=v['t']
    duration=done-started
    earliest=max(due,t0)
    # Counterfactual only. Hold inputs, job choices, phase and measured solve durations fixed.
    # Make the worker dispatch, snapshot, result handoff and all route writes free.
    gain=max(0,front-earliest) if earliest<h1 else 0
    z.update(queued=front,computed=done,returned=deliver,written=w[g]['t'],solveMS=ms(duration),
        waitForLaunchMS=ms(front-v['t']),waitForWorkerMS=ms(started-front),
        previewToQueueMS=ms(front-t0),gateRemainingMS=ms(max(due-t0,0)),
        postGateMS=ms(front-earliest),returnWaitMS=ms(deliver-done),applyMS=ms(w[g]['t']-deliver),
        limitAtSightMS=ms(overlap(sight,earliest,front)),earliestShiftMS=ms(gain),
        earliestByTimer=earliest+duration if gain else done,
        earliestNoGate=t0+duration,missEvenAtRequestMS=ms(v['t']+duration-end),
        requiredReductionPct=100*(1-(end-t0)/duration))
assert all(v['selected'] or v['flight'] or v['dueVsSightEndMS']>=0 for v in byGen.values())
rows=[byGen[g]for g in selected]
keys=('sightMS','waitForLaunchMS','waitForWorkerMS','gateRemainingMS','postGateMS','returnWaitMS','applyMS',
      'solveMS','remainingMS','missEvenAtRequestMS','requiredReductionPct','limitAtSightMS','earliestShiftMS')
out=dict(source=d['source'],deadline=sha(deadline),fileHashes=fixed,selected=selected,
    dispatchSites=Counter('selected'if z['selected']else('inFlight'if z['flight']else'coalesced')for z in byGen.values()),
    stats={k:desc(z[k]for z in rows)for k in keys},
    allRemainingMS=desc(z['remainingMS']for z in byGen.values()),
    allElapsedMS=desc(ms(v['end']-v['start'])for k,v in r.items()if k!=85),
    fullDelivered=list(w),allWrittenDuringGesture=sum(x['t']<s['lift'] for x in w.values()),
    release=dict(queuedMs=ms(q[85]['queued']-s['lift']),appliedMs=ms(w[85]['t']-s['lift'])),rows=list(byGen.values()))
out['gateSensitivity']={}
for eps in (0,.1,.5,1):
    parts=lambda z:z['deadlineProxy']-eps/1000
    relevant=[z for z in rows if parts(z)<z['sight'][-1][1]]
    out['gateSensitivity'][str(eps)]=dict(
        dueAtPreview=[z['g']for z in relevant if parts(z)<=z['safeSnapshotAt']],
        dueBySightEnd=[z['g']for z in relevant],
        eligibleOverlapMS=sum(ms(overlap(z['sight'],max(parts(z),z['safeSnapshotAt']),z['queued']))for z in relevant))
# Count only possible earlier full reference availability, not proof of actual trajectory pixels.
def bound(scenario,at):
    def point(g):
        z=byGen.get(g)
        if not z or scenario=='recorded':return w[g]['t']
        if scenario=='noWorkerWait':return z['written']-z['waitForWorkerMS']/1000
        if scenario=='overlapConstantDelay':return z['written']-z['earliestShiftMS']/1000
        if scenario=='zeroTransfer':return z['computed']
        return z[scenario]
    latest=[max(k for k in w if point(k)<=z[at]) for z in byGen.values()]
    base=[max(k for k in w if w[k]['t']<=z[at]) for z in byGen.values()]
    lag=[g-k for g,k in zip(byGen,latest)]
    return dict(same=sum(n==0 for n in lag),lag=Counter(lag),improvedOverRecorded=sum(a>b for a,b in zip(latest,base)),latest=latest)
out['availability']={at:{sc:bound(sc,at) for sc in ('recorded','noWorkerWait','overlapConstantDelay','zeroTransfer','earliestByTimer','earliestNoGate')}for at in ['will','beforePresent']}
out['cadence']={}
for how in ('onlyIfAlreadyDue','timerDuringSight','noGate'):
    shifted={}
    for z in rows:
        ready=z['safeSnapshotAt']
        if how=='onlyIfAlreadyDue':ready=ready if ready>=z['deadlineProxy'] else z['queued']
        if how=='timerDuringSight':ready=z['queued']-z['earliestShiftMS']/1000
        shifted[z['g']]=ready
    # Resetting the period on an advanced launch moves later deadlines across future inputs.
    crossings=[]
    for g,time in shifted.items():
        if time>=q[g]['queued']:continue
        oldDue=q[g]['queued']+1/24
        newDue=time+1/24
        newer=[j for j in req if j>g and newDue<req[j]['t']<=oldDue]
        if newer:crossings.append(dict(g=g,newer=newer,nextActual=min(j for j in q if j>g)))
    out['cadence'][how]=dict(shifted=[g for g,t in shifted.items()if t<q[g]['queued']],crossings=crossings)
out['extraCost']=dict(selectedElapsedMS=sum(z['solveMS']for z in rows),missing=59-len(rows),
    additionalAtObservedMedianMS=(59-len(rows))*out['stats']['solveMS']['median'],
    samplesMS=ms(s['lift']-s['steps'][20]['arrival']),allAtMeanMS=59*st.mean(z['solveMS']for z in rows))
out['script']=sha(Path(__file__))
(h/'timing.json').write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
for k,v in out['stats'].items():print(k,*[round(v[key],4)for key in ('min','median','p95','max','total')])
for at,items in out['availability'].items():
 for mode,v in items.items():print(at,mode,v['same'],v['improvedOverRecorded'],dict(v['lag']))
for k in ['dispatchSites','allRemainingMS','gateSensitivity','extraCost']:print(k,out[k])
for k,v in out['cadence'].items():print(k,len(v['shifted']),v['crossings'][:3])
