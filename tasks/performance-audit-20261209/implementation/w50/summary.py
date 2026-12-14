"""Interpret only matched camera poses and positive drawable times from the W50 process."""
import sys,json,statistics,hashlib
from pathlib import Path
home=Path(sys.argv[1])
path=home/'probe/state.json'
read=lambda p:json.loads(p.read_bytes())
r=read(path)
assert r['pid']==read(home/'probe/launch.json')['result']['process']['processIdentifier']
stages={s['name']:s for s in r['stages']}
expected={'entry':None,'direct':True,'back2D':False,'return3D':True,'staleFailure':True,'beforeFailure':True,'fallback3D':True,'fallback2D':False,'fallbackReturn':True}
checks={}
for key,mode in expected.items():
    if key not in stages:
        checks[key]=['missing']
        continue
    s=stages[key]
    if mode==None: mode=s['perspective']
    direct=mode and not key.startswith('fallback')
    checks[key]=[f for f in ('sameHost','sameScene','sameCamera','delegate','mounted','aligned','sameGestures','samples4','black' if mode else 'clear') if not s[f]]
    if s['perspective']!=mode or (s['mode']=='perspective3D')!=mode: checks[key].append('mode')
    if s['direct']!=direct or s['native']==direct:checks[key].append('renderer')
    if s['gestures']<5:checks[key].append('gestures')
    if not s.get('retired',True):checks[key].append('retired')
    if s['playing']:checks[key].append('still playing')
    if s['activeToken']!=direct or s['directObserved']!=direct:checks[key].append('direct ownership')
    if key in ('return3D','staleFailure','beforeFailure') and not s['reused']:checks[key].append('reuse')
for key,prev in [('back2D','direct'),('return3D','back2D'),('fallback3D','beforeFailure'),('fallback2D','fallback3D'),('fallbackReturn','fallback2D')]:
    if key not in stages or prev not in stages:continue
    counter='directCount' if key=='return3D' else 'nativeFrames'
    if stages[key][counter]<=stages[prev][counter]:checks[key].append('no new '+counter)
for key in ('fallback2D','fallbackReturn'):
    if key in stages and 'fallback3D' in stages and stages[key]['directCount']!=stages['fallback3D']['directCount']:checks[key].append('direct still issuing')
def ms(a,b):
    return round((a-b)*1000,3) if a and b else None
samples=[]
for s in r['samples']:
    frames=sorted([f for f in r['frames'] if f['sample']==s['n']],key=lambda f:f['id'])
    a,b=s['changes']
    assert len(a['pose'])==len(b['pose'])==16
    def classify(p):
        if not p:return None
        return 2 if p==b['pose'] else 1 if p==a['pose'] else 0 if p==s['before'] else -1
    def pose(f):
        w,d=classify(f.get('will')),classify(f.get('did'))
        return w if w==d else -2
    def valid(f):return f.get('present',0)>0 and f['present']<s['release'] and f['present']>=f['issue']
    def first(key):return min((f for f in frames if pose(f)==key and valid(f) and f['willAt']>=s['changes'][key-1]['time']),key=lambda f:f['present'],default={})
    first1,first2=first(1),first(2)
    second_request=frames[1] if len(frames)>1 else {}
    req=next((f for f in frames if f['input']==2),{})
    matching=next((f for f in frames if pose(f)==2),{})
    report=dict(n=s['n'],count=len(frames),zero=sum(f.get('present')==0 for f in frames),missing=sum('present' not in f for f in frames),
        interval=ms(b['time'],a['time']),move2=ms(b['end'],b['time']),req2input=second_request.get('input'),req2pose=pose(second_request),
        distinct=(a['aim']!=b['aim'] and len(a['aim'])==len(b['aim'])==3 and s['before']!=a['pose']!=b['pose'] and s['before']!=b['pose']),
        held=s['held']==b['pose'],drag=all(k['first'] and k['dragging'] for k in [a,b]),
        released=s['released'],rest=s['rest'],solvedCurrent=s['solvedCurrent'],
        firstReceipt=ms(first1.get('present'),a['time']),secondReceipt=ms(first2.get('present'),b['time']),
        receiptGap=ms(first2.get('present'),first1.get('present')),fromBegin=ms(first2.get('present'),s['begin']),
        firstRequestAfterSecond=req.get('id'),firstRenderSecond=matching.get('id'),firstPositiveSecond=first2.get('id'),
        firstSecondRequestMS=ms(req.get('issue'),b['time']),inputAtIssue=first2.get('input'),
        ordinal=frames.index(first2)+1 if first2 else None,
        validSecond=sum(valid(f) and pose(f)==2 for f in frames),
        earlierUnknown=[f['id'] for f in frames if pose(f)==2 and not valid(f) and (not first2 or f['id']<first2['id'])],
        beforePositive=[[f['id'],f['input'],classify(f.get('will')),classify(f.get('did')),ms(f['issue'],b['time']),ms(f.get('present'),b['time'])] for f in frames if not first2 or f['id']<=first2['id']])
    times=[b['time']]+[first2.get(k) for k in ['issue','encode','willAt','didAt','submit','gpuStart','gpuEnd','present']]
    names=['toIssue','queueAndDrawable','toWill','willToDid','didToSubmit','submitToGPU','gpuSpan','gpuEndToPresent']
    report['segments']={k:ms(y,x) for k,x,y in zip(names,times,times[1:])}
    samples.append(report)
out=dict(status=r['status'],pid=r['pid'],rawSHA=hashlib.sha256(path.read_bytes()).hexdigest(),switchIssues=checks,samples=samples)
keys=['interval','move2','firstReceipt','secondReceipt','receiptGap','fromBegin','firstSecondRequestMS','ordinal']+(list(samples[0]['segments']) if samples else [])
out['median']={}
for k in keys:
    values=[{**s,**s['segments']}[k] for s in samples if {**s,**s['segments']}[k]!=None]
    if values:out['median'][k]=[round(statistics.median(values),3),len(values)]
print(json.dumps(out,ensure_ascii=False,indent=1))
