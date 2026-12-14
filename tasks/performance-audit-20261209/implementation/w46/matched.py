"""Find common physical directions without treating different gestures as an identical input test."""
from pathlib import Path
import json,sys,collections,hashlib
h=Path(__file__).resolve().parent
root=Path(sys.argv[1])
def load(arm,ev):
    path=ev/'T1/motion.json'
    w=json.loads((h/arm/'window.json').read_bytes())
    assert w['motion']==hashlib.sha256(path.read_bytes()).hexdigest()
    event=json.loads(path.read_bytes())['events']
    inputs=[x for x in event if x['k']=='input']
    assert len(inputs)==len(w['sourceGains'])
    by=collections.defaultdict(list)
    for x,gain in zip(inputs,w['sourceGains'],strict=True):
        assert gain['direction']==[x['aim'][0],x['aim'][2]]
        by[tuple(x['aim'])].append(dict(index=x['i']+1,gain=gain['gain'],pose=x['pose'],delta=x['delta']))
    return w,by
w,a=load('control',root)
v,b=load('isolated',root/'isolated/evidence')
com=[]
for key,items in a.items():
    if key not in b:continue
    if len(items)!=1 or len(b[key])!=1:continue
    x,y=items[0],b[key][0]
    com.append(dict(aim=key,a=x['index'],b=y['index'],samePose=x['pose']==y['pose'],sameGain=x['gain']==y['gain'],
                    sameDelta=x['delta']==y['delta'],diff=[(i,r,s)for i,(r,s)in enumerate(zip(x['pose'],y['pose'],strict=True))if r!=s]))
def changes(d):
    out=[]
    for i,s in enumerate(d['sourceGains'],1):
        if not out or s['gain']!=out[-1]['bits']:out.append(dict(i=i,t=s['at'],bits=s['gain'],direction=s['direction']))
    return out
s=dict(uniquePairs=len(com),ambiguous=len(a.keys()&b.keys())-len(com),samePose=sum(q['samePose']for q in com),
    sameGain=sum(q['sameGain']for q in com),sameDelta=sum(q['sameDelta']for q in com),
    controlChanges=changes(w),isolatedChanges=changes(v))
print(s)
(h/'matched.json').write_text(json.dumps(dict(summary=s,control=w['motion'],isolated=v['motion'],pairs=com),indent=1)+'\n')
