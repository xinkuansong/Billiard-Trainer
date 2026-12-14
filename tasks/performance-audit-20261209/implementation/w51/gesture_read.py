from events import match
"""Real recognizer sequence; XCUITest motion is not a replay of the per-callback fixed inputs."""
from pathlib import Path
import json,statistics,hashlib,sys,math
d=Path(sys.argv[1])
read=lambda p:json.loads(p.read_bytes())
def ms(a,b):return round((a-b)*1000,4)
def summary(v):
    v=sorted(v)
    return dict(n=len(v),median=round(statistics.median(v),3),p95=v[math.ceil(len(v)*.95)-1],max=max(v)) if v else None
res={}
allinputs=[]
for mode in ('native','direct'):
    path=d/(mode+'.json')
    r=read(path)
    assert r['status']=='gesture' and r[mode] and r['native']!=r['direct']
    pans,x,receipts,msFrames,start,seen,on,intervals=match(r)
    allinputs.append([e['aim'] for e in x])
    res[mode]=dict(pid=r['pid'],raw=hashlib.sha256(path.read_bytes()).hexdigest(),env=r['environment'],end=r['end'],
        actualBegin=pans[0]['xy'],actualEnd=pans[-1]['xy'],firstPerson=r['before']['first'] and r['after']['first'],
        touchToRecognition=ms(start,r['touch']),receiveToRecognition=ms(start,r['received']),
        duration=ms(r['release'],start),accepted=len(x),pans=len(pans),deltaTotal=sum(i['delta']for i in x),shownInPan=len(on),
        positive=len(msFrames),zeros=sum(not v for v in receipts.values()),matched=len(seen),
        touchToFirst=ms(seen[1]['at'],r['touch']) if 1 in seen else None,
        panToFirst=ms(seen[1]['at'],start) if 1 in seen else None,
        second=ms(seen[2]['at'],x[1]['t']) if 2 in seen else None,
        firstMatched=[[k,v['frame'],ms(v['at'],start)] for k,v in list(seen.items())[:4]],
        afterAimToReceipt=summary([ms(v['at'],x[k-1]['t']) for k,v in seen.items()]),
        changedGaps=summary([ms(v['at'],u['at']) for u,v in zip(list(seen.values()),list(seen.values())[1:])]),
        intervals=summary(intervals),long=sum(v>25 for v in intervals),
        lastKept=x[-1]['aim']==r['after']['aim'],solved=r.get('current'),rest=r['rest'],released=not r['after']['drag'])
res['sameInput']=allinputs[0]==allinputs[1]
res['sameLast']=allinputs[0][-1]==allinputs[1][-1]
print(json.dumps(res,indent=1))
