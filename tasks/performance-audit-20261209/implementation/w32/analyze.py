"""Read the W32 app data once, without rerunning the workload."""
from pathlib import Path
from collections import Counter, defaultdict
from statistics import mean, median
from math import ceil, isfinite
import json,sys

def stats(x):
    v=sorted(x)
    assert all(isfinite(a) for a in v)
    if not v:return {'n':0}
    return dict(n=len(v),mean=round(mean(v),5),median=round(median(v),5),
                p95=round(v[ceil(.95*len(v))-1],5),max=round(v[-1],5),over5=sum(a>5 for a in v))

root=Path(sys.argv[1])
def read(k):return json.loads((root/(k+'.json')).read_text())
assert read('done')['status']=='complete'
raw=read('motion')
events=raw['events']
by=defaultdict(list)
for event in events:by[event['k']].append(event)
inputs=raw['inputs']
bounded=len(sys.argv)==3
offset=72 if bounded else 0
assert [r['i'] for r in inputs]==list(range(72,216) if bounded else range(288))
ref=json.loads((Path(sys.argv[2])/'motion.json').read_text()) if bounded else raw
refInputs=ref['inputs'][:72]
assert len(refInputs)==72
assert all(i['delta']==refInputs[i['i']%72]['delta'] for i in inputs)
assert all(i['enabled'] for i in inputs)
assert all(i['delta']==inputs[i['i']%72]['delta'] for i in inputs)
groups=defaultdict(list)
marks=defaultdict(list)
for r in raw['groups']:groups[r['i']].append(r)
for r in raw['marks']:marks[r['i']].append(r)
for i,r in enumerate(inputs,offset):
    q=groups[i]
    m=marks[i]
    qms=sum(g['ms'] for g in q)
    cms=sum((g['done']-g['commit'])*1000 for g in m)
    for a in q:assert r['start']<=a['begin']<=a['end']<=r['end']
    for a in m:assert r['start']<=a['commit']<=a['done']<=r['end']
    duration=(r['end']-r['start'])*1000
    assert duration+1e-4>=qms+cms
    wq=qms-sum(x['cpu'] for x in q)
    wc=cms-sum(x['cpu'] for x in m)
    r.update(query=qms,commit=cms,qWait=wq,cWait=wc,wait=wq+wc,total=duration,off=duration-r['cpu'])
get={e['j']:e for e in by['get']}
on={e['j']:e for e in by['on']}
assert len(on)==len(by['on']) and len(get)==len(by['get'])
gpu={k:{e['seq']:e for e in by[k]} for k in ('gpuDraw','gpuCopy')}
def clock(r):return r['t']
def analyze(parts):
    custom=parts[0] in [1,2]
    rows=[]; frames=[]; intervals=[]; acquired=[]; ons=[]; calls=[]; wrong=[]
    durations=[];busy=[];failed=[];unmatched=[];stale=[];latency=[]
    for part in parts:
        seg=inputs[part*72-offset:part*72-offset+72]
        rows.extend(seg)
        start,end=seg[0]['start'],seg[-1]['end']
        durations.append((end-start)*1000)
        def window(name):return sorted([e for e in by[name] if start<=e['t']<=end],key=clock)
        busy+=window('busy');failed+=window('failed')
        frames+=window('frame')
        calls.extend(e for e in window('will') if e['custom']==custom)
        wrong.extend(e for e in window('will') if e['custom']!=custom)
        acquired.extend(e for e in window('get') if e['custom']==custom)
        presented=[e for e in window('on') if e['custom']==custom]
        ons+=presented
        intervals.extend((b['t']-a['t'])*1000 for a,b in zip(presented,presented[1:]))
        poses=[tuple(x['pose']) for x in seg]
        for e in window('will'):
            if e['custom']!=custom:continue
            prior=[i for i in seg if i['end']<=e['t']]
            if tuple(e['pose']) not in poses:unmatched.append(e)
            if prior and e['pose']!=prior[-1]['pose']:stale.append(e)
    result={k:stats([r[k] for r in rows]) for k in ('query','commit','qWait','cWait','wait','total','cpu','off')}
    result.update(queryCount=dict(Counter(len(groups[r['i']]) for r in rows)),commitCount=dict(Counter(len(marks[r['i']]) for r in rows)),
        durationMs=durations,wrongHost=len(wrong),renderCount=len(calls),unknownPose=len(unmatched),differentFromLast=len(stale),
        gets=len(acquired),missing=sum(e['j'] not in on or on[e['j']]['t']<=0 for e in acquired),
        presentCount=len(ons),busy=len(busy),failures=len(failed),interval=stats(intervals),
        over25=sum(x>25 for x in intervals),over50=sum(x>50 for x in intervals),
        acquire=stats([(a['end']-a['t'])*1000 for a in acquired]),
        acquireToScreen=stats([(on[a['j']]['t']-a['end'])*1000 for a in acquired if a['j'] in on and on[a['j']]['t']>0]))
    if custom:
        assert not any(e['read'] for e in frames)
        for k,m in gpu.items():
            valid=[m[e['seq']] for e in frames if e['seq'] in m and m[e['seq']]['status']==4 and
                   m[e['seq']]['end']>=m[e['seq']]['t']>0]
            result[k]=stats([(e['end']-e['t'])*1000 for e in valid])
        assert all(e['j'] in get and get[e['j']]['custom'] for e in frames)
        result.update(tickToRender=stats([(e['t']-e['tick'])*1000 for e in frames]),
            tickToScreen=stats([(on[e['j']]['t']-e['tick'])*1000 for e in frames if e['j'] in on and on[e['j']]['t']>0]),
            busyInsideGet=sum(any(f['get']<=b['t']<=f['acquired'] for f in by['frame']) for b in busy))
        result.update(frames=len(frames),copyCPU=stats([e['cpu'] for e in frames]),
            toScreen=stats([(on[e['j']]['t']-e['t'])*1000 for e in frames if e['j'] in on and on[e['j']]['t']>0]),
            renderWall=stats([(e['encoded']-e['t'])*1000 for e in frames]),
            copyWall=stats([(e['end']-e['acquired'])*1000 for e in frames]),
            slots=dict(Counter(e['slot'] for e in frames)))
    return result

parts=[('A1',[0]),('B1',[1]),('B2',[2]),('A2',[3]),('A',[0,3]),('B',[1,2])]
out={k:analyze(p) for k,p in parts if not bounded or k.startswith('B')}
modelA={tuple(e['pose']) for e in ref['events'] if e['k']=='will' and refInputs[0]['start']<=e['t']<=refInputs[-1]['end']}
blocksets=[{tuple(e['pose']) for e in by['will'] if inputs[j]['start']<=e['t']<=inputs[j+71]['end']} for j in range(0,len(inputs),72)]
out['audit']=dict(renderedDistinct=[len(x) for x in blocksets],outsideA1=[len(x-modelA) for x in blocksets],
   eventCounts={k:len(v) for k,v in by.items()},sizes=dict(Counter(str((a['w'],a['h'],a['format'],a['custom'])) for a in by['get'])),
   poses=[sum(a['pose']==b['pose'] for a,b in zip(refInputs,inputs[n*72:])) for n in range(len(blocksets))],
   aims=[sum(a['aim']==b['aim'] for a,b in zip(refInputs,inputs[n*72:])) for n in range(len(blocksets))],
   states=[{k:v for k,v in e.items() if k!='pose'} for e in sorted(by['before']+by['after'],key=clock)],
   errors=[e for k in gpu for e in by[k] if e['status']!=4],readback=read('pixels') if (root/'pixels.json').exists() else None)
print(json.dumps(out,ensure_ascii=False,indent=2))
