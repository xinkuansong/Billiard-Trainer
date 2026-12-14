"""Separate terminal-frame safety from UI harness success and keep rejected gates."""
import json,sys
from pathlib import Path
if not __debug__:
    raise RuntimeError('Assertions required')
here=Path(__file__).resolve().parent
a,b=[json.loads((here/name).read_text()) for name in ('frames.json','trial.json')]
assert a['snapshot']==b['snapshot'] and a['udid']==b['udid']
assert json.loads((Path(b['run'])/'delta.json').read_text())==[]
result=dict(snapshot=b['snapshot'],switch=b['switch'],gestures={})
for key in ('1','3'):
    baseline=a['gestures'][key]
    r=b['gestures'][key]
    scheduled,done=r['armed'],r['consumed']
    frames=r['trace']
    sameEndpoints=baseline['panX']==r['panX'] and baseline['panY']==r['panY']
    samePose=r['lastPoseSHA']==baseline['lastPoseSHA']
    errors=[]
    def check(condition,message):
        if not condition:
            errors.append(message)
    check(len(scheduled)==len(done)==1,'gate did not fire exactly once')
    check(r['idle'][0]<baseline['idle'][0] and r['frameCount']<baseline['frameCount'],'missing reduction')
    check(r['distinctPoses']==1 and not r['animated'],'unexpected motion')
    check(not r['disagreements'],'activity observations did not agree')
    check(not r['postIdle']['subsequentActive'],'reactivated within observation')
    check(r['firstPostUpdateDid'] is not None,'last update lacks a following complete trajectory draw')
    if done:
        c=done[0]
        seen=[item for item in r['receipts'] if item['at']<=c['at'] and item['gen']==c['gen']
              and item['revision']==c['revision']]
        check(c['gen']==r['generation'] and len(r['pacingSpans'])==1 and
              r['pacingSpans'][0]['consume']==c['at'] and r['pacingSpans'][0]['sample']==r['idle'][0] and
              c['at']<c['deadline'],'invalid consumed generation or time')
        check(c['deadline']==r['renewals'][-1]['deadline'],'unrelated extension')
        check(any(f['hasNode'] and f['stamp']==s['stamp'] and r['proof']['applied']<=f['will']<=f['did']<=s['at']<=c['at']
                  and not f['animated'] and f['deadlineOnly'] for s in seen for f in frames),'missing same generation draw before early idle')
        check(all(x<=c['at'] or any(t>=x for t in r['lateInvalidations']) for x in r['updates']['updateUIViewEnd']
                  if x<c['deadline']),'missing update invalidation')
    late=[]
    for stamp in r['lateInvalidations']:
        later=[f for f in frames if f['hasNode'] and f['will']>=stamp]
        check(bool(later),'no draw after late invalidation')
        late.append([stamp,later[0]['did'] if later else None])
    check(b['switch']['reawakened'] and b['switch']['returnedToIdle'],'switch did not wake or return to idle')
    result['gestures'][key]=dict(errors=errors,terminalCallbackCounts=[baseline['frameCount'],r['frameCount']],
       idleMs=[baseline['idle'][0],r['idle'][0]],firstNodeDidMs=[baseline['firstNodeDid'],r['firstNodeDid']],
       activeInputs=[baseline['inputCount'],r['inputCount']],angleDelta=[baseline['angleDelta'],r['angleDelta']],
       equalFinalPose=samePose,equalPanEndpoints=sameEndpoints,lateUpdateToDidMs=late,
       afterIdle=[baseline['postIdle'],r['postIdle']])
result['scheduleChecksPassed']=not any(r['errors'] for r in result['gestures'].values())
result['strictPairPassed']=all(r['equalPanEndpoints'] and r['equalFinalPose'] for r in result['gestures'].values())
result['passed']=result['scheduleChecksPassed'] and result['strictPairPassed']
print(json.dumps(result,indent=2))
