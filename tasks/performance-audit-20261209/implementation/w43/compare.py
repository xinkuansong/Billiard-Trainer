"""Compare only the local candidate with the saved W42 System Trace. Durations in ms."""
import json,hashlib,sys,statistics
from pathlib import Path
h=Path(__file__).resolve().parent
old=h.parent/'w42'
base,trial=map(Path,sys.argv[1:3])
read=lambda p:json.loads(p.read_bytes())
def raw(ev,k):
    data=(ev/k).read_bytes()
    assert hashlib.sha256(data).hexdigest()==read(ev.parent/'run.json')['evidence_sha256'][k]
    return json.loads(data)
def fraction(a,b):return round(100*a/b,3)
def measure(dir,ev):
    a,o,b=[read(dir/(n+'.json')) for n in ['alignment','onset','blocked']]
    assert a['run']==o['run']==b['run']==ev.parent.name
    events=raw(ev,'T1/motion.json')['events']
    assert hashlib.sha256((ev/'T1/motion.json').read_bytes()).hexdigest()==a['motionSha']
    group=lambda name:[x for x in events if x['k']==name]
    first=group('pan41')[0]['t']
    active=group('input')
    pending=group('after')[0]
    term={k:v for k,v in pending.items() if k not in ['t','mem']}
    duration=a['release']
    gap=b['gaps'][0]
    assert b['all']['ms']==duration
    lags=[1000*(x['t']-x['stamp']) for x in group('pan41')[:-1]]
    waits=[x['ms']for x in b['solveWait']]
    gaps=[x['ms']for x in b['gaps']]
    p95=lambda x:sorted(x)[(len(x)*95-1)//100]
    sol=[x for x in group('solve')if first<=x['start'] and x['end']<=group('release')[0]['t']]
    v=[(r['end']-r['start'])*1000 for r in sol]
    detail=dict(run=a['run'],config=raw(ev,'T1/config.json'),duration=duration,count=len(active),issued=len(group('issued')),activeDraws=len(a['requests']),
        req1=a['requests'][0]['at'],req2=a['requests'][1]['at'],gap1=gap['ms'],run1=gap['states']['Running'],
        firstEye=b['eyes'][0]['eye'],secondEye=b['eyes'][1]['eye'],secondEvent=o['onset'][1]['enter'],
        latestAtSecond=max(x['pan']for x in o['onset']if x['commit']<=b['eyes'][1]['will']),
        secondTick=o['firstRefresh'][0],t2Stamp=o['onset'][1]['stamp'],t2Commit=o['onset'][1]['commit'],
        lagMedian=statistics.median(lags),lagP95=p95(lags),gapMedian=statistics.median(gaps),gapP95=p95(gaps),gapMax=max(gaps),
        gap1Graph=gap['cpu']['GraphHost.flushTransactions'],gap1Samples=gap['cpu']['samples'],
        running=b['all']['states']['Running'],runningPct=fraction(b['all']['states']['Running'],duration),
        queue=o['totalMs'],queuePct=fraction(o['totalMs'],duration),blocked=b['all']['states']['Blocked'],
        roots=o['roots'],rootsPerSecond=1000*o['roots']/duration,withSleep=o['withSleep'],sleeps=o['totalSleeps'],
        cpu=b['all']['cpu'],solveCount=len(waits),solveWaitTotal=sum(waits),solveWaitMedian=statistics.median(waits),
        solveWaitP95=p95(waits),solveOverlap=o['solveOverlapMs'],solveComputeMedian=statistics.median(v),
        releasePoseCheck='FAIL' if o['diff'] else 'PASS',poseDiff=o['diff'],lastAim=o['aim'],end=term)
    return detail,active
aa=raw(base,'identity0.json');bb=raw(trial,'identity0.json')
assert aa['base']==bb['base'] and aa['inputs']==bb['inputs'] and aa['changes'].keys()==bb['changes'].keys()
diff=[k for k,v in aa['changes'].items()if bb['changes'][k]!=v]
assert {Path(x).name for x in diff}=={'AngleSceneView.swift','FreePlayView.swift','V52DailyClearanceUITests.swift'}
for name in ['args.json','Surface.swift','probe.py','projection.swift','gesture.py']:
    assert (base/name).read_bytes()==(trial/name).read_bytes()
assert raw(base,'T1/rig.json')==raw(trial,'T1/rig.json')
x,xa=measure(old,base)
# No usable W43 System Trace. Do not populate thread stats from its control.
recovery=raw(trial,'recovery.json')
assert not recovery['traceValid'] and recovery['traceExit']==-6 and recovery['traceExport']==10
order=read(h/'stage/order.json')
assert order['run']==trial.parent.name and order['sha']==read(trial.parent/'run.json')['evidence_sha256']['T1/motion.json']
def app(ev,starts,frames):
    rows=raw(ev,'T1/motion.json')['events']
    g=lambda k:[r for r in rows if r['k']==k]
    z=g('pan41')[0]['t']
    rel=g('release')[0]['t']
    ms=lambda v:round(1000*(v-z),6)
    requests=[ms(r['t']) for r in g('issued') if z<r['t']<rel]
    gaps=[round(b-a,6)for a,b in zip(requests,requests[1:])]
    pans=g('pan41')[:-1]
    assert [r['pan']for r in pans]==[r['pan']for r in g('input')]
    lags=[1000*(r['t']-r['stamp'])for r in pans]
    sol=[r for r in g('solve') if z<r['end']<rel]
    waits=[1000*(min(rel,r['received'])-r['end'])for r in sol]
    v=[1000*(r['end']-r['start'])for r in sol if r['start']>=z]
    p95=lambda x:sorted(x)[(len(x)*95-1)//100]
    inp=g('input')
    last=inp[-1]
    end={k:v for k,v in g('after')[0].items()if k not in ('t','mem')}
    pose=[[i,a,b]for i,(a,b)in enumerate(zip(last['pose'],end['pose'],strict=True)) if a!=b]
    active=[r for r in g('span') if r['main'] and z<=r['t']<rel]
    named=lambda k:[r for r in active if r['name']==k]
    assert end['direction']==[last['aim'][j] for j in [0,2]]
    assert all(ms(pans[i]['t'])==r['enter'] for i,r in enumerate(starts))
    assert all(ms(g('issued')[i]['t'])==r['issue'] for i,r in enumerate(frames))
    newest=max(r['pan'] for r in starts if r['commit']<=frames[1]['will'])
    return dict(run=ev.parent.name,config=raw(ev,'T1/config.json'),duration=ms(rel),count=len(inp),issued=len(g('issued')),
        activeDraws=len(requests),req1=requests[0],req2=requests[1],req3=requests[2],gap1=gaps[0],gap2=gaps[1],
        req1To3=round(requests[2]-requests[0],6),firstEye=frames[0]['eye'],secondEye=frames[1]['eye'],thirdEye=frames[2]['eye'],
        secondEvent=starts[1]['enter'],latestAtSecond=newest,secondTick=ms(g('tick41')[0]['t']),
        t2Stamp=starts[1]['stamp'],t2Commit=starts[1]['commit'],t2Lag=lags[1],t3Commit=starts[2]['commit'],
        firstStampToReq1=requests[0]-starts[0]['stamp'],firstStampToReq3=requests[2]-starts[0]['stamp'],
        thirdCommitToReq3=round(requests[2]-starts[2]['commit'],6),
        lagMedian=statistics.median(lags),lagP95=p95(lags),gapMedian=statistics.median(gaps),gapP95=p95(gaps),gapMax=max(gaps),
        solveCount=len(waits),solveWaitTotal=sum(waits),solveWaitMedian=statistics.median(waits),solveWaitP95=p95(waits),
        solveComputeMedian=statistics.median(v),firstSolve=[ms(sol[0][k]) for k in ['start','end','received']],
        firstWait=waits[0],firstTicks=[ms(r['t'])for r in g('tick41')[:3]],
        updateUIView=len(named('updateUIView')),updateSpanMs=sum((r['end']-r['t'])*1000 for r in named('updateUIView')),
        earlyUpdates=[[ms(r['t']),ms(r['end'])]for r in named('updateUIView')if ms(r['t'])<requests[2]],
        releasePoseCheck='FAIL'if pose else 'PASS',poseDiff=pose,lastAim=last['aim'],end=end),inp
onset=read(old/'onset.json')
ref,inputs=app(base,onset['onset'],[dict(issue=r['request']['at'],will=r['will'],eye=r['eye'])for r in read(old/'blocked.json')['eyes']])
for k in x.keys() & ref.keys():
    assert x[k]==ref[k] or (isinstance(x[k],(float,int))and abs(x[k]-ref[k])<0.0001),(k,x[k],ref[k])
x.update(ref)
data,ya=app(trial,order['inputs'][:5],order['frames'][:4])
y=dict.fromkeys(x)
y.update(data)
assert y['releasePoseCheck']==order['poseCheck']
assert y['running'] is None and y['queue'] is None and y['roots'] is None
history=read(h.parent/'w41/native/order.json')
def early(d):
    f=d['frames'][:3]
    t=[r['issue'] for r in f]
    return dict(run=d['run'],requests=t,gaps=[round(b-a,6)for a,b in zip(t,t[1:])],eyes=[r['eye']for r in f],
        timeFromFirstSample=[round(v-d['inputs'][0]['stamp'],6) for v in t],appShown=[r['on']for r in f])

delta=lambda a,b:[k for k in a.keys()|b.keys() if a.get(k)!=b.get(k)]
select=lambda xs:[(v['pan'],v['delta'],v['aim'],v['pose'])for v in xs]
labels=raw(trial,'T1/palette43.json')
rows=labels['cases']
assert len(rows)==28 and {(x['case'],x['dark'])for x in rows}=={(i,d)for i in range(14) for d in (False,True)}
wrong=[(r['case'],r['dark'])for r in rows if not(r['equal']and r['oldSize']==r['newSize'] and r['oldSHA']==r['newSHA'])]
assert labels['requested']>0
out=dict(control=x,candidate=y,history=early(history),trialEarly=early(order),trace=recovery,decision="REJECT",changed=diff,configDiff=sorted(delta(x['config'],y['config'])),endDiff=sorted(delta(x['end'],y['end'])),
         gestureExact=select(xa)==select(ya),matchLast=select(xa)[-1][2:]==select(ya)[-1][2:],palette=labels,pixelFailures=wrong)
(h/'comparison.json').write_text(json.dumps(out,indent=2,ensure_ascii=False)+'\n')
for k in x:
    if k in ('config','end'):continue
    if y[k]!=None:print(k,x[k],y[k])
for k in ['configDiff','endDiff','gestureExact','matchLast','pixelFailures']:print(k,out[k])
print('labels',labels['requested'],labels['built'])
assert not wrong, wrong
assert recovery["traceValid"] and y["releasePoseCheck"]=="PASS" and out["gestureExact"] and not out["endDiff"]
