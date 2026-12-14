"""Measure temporal co-occurrence of page / wheel work and matched root submissions."""
from pathlib import Path
import sys,json,collections
h=Path(__file__).resolve().parent
results={}
for role in ('control','isolated'):
    load=lambda s:json.loads((h/role/(s+'.json')).read_bytes())
    q=load('intervals')
    w=load('window')
    b=load('blocked')
    m=load('metrics')
    assert m['motion']==w['motion'] and b['pid']==w['pid']
    parts=[]
    left=0
    for r in q['partitions']:
        counts=r['preceding']
        t=r['start']
        wheels=[a for a in w['checks']if left<=a['at']<t]
        parts.append(dict(start=t,end=r['end'],queue=r['queue'],wheel=len(wheels),page=counts.get('page',0),
            gainValues=[a['observed']for a in wheels],aim=counts.get('aim',0),ruler=counts.get('aimRuler',0),
            notifications=counts.get('publish',0),forward=counts.get('forward',0)))
        left=r['end']
    def summary(rows):
        return dict(roots=len(rows),waits=sum(bool(r['queue'])for r in rows),
                    queueMs=round(sum(r['queue']for r in rows),6),aim=sum(r['aim']for r in rows),
                    pages=sum(r['page'] for r in rows),wheels=sum(r['wheel']for r in rows),ruler=sum(r['ruler']for r in rows))
    assert abs(summary(parts)['queueMs']-b['all']['queueMs'])<.00001
    assert all(r['write']['size']==[2368,1664]for r in b['roots'])
    gains=w['checks']
    s=dict(allRoots=summary(parts),withPage=summary([r for r in parts if r['page']]),
           noPage=summary([r for r in parts if not r['page']]),
           withWheelOnly=summary([r for r in parts if not r['page']and r['wheel']]),
           withRulerNoPage=summary([r for r in parts if not r['page']and r['ruler']]),
           withoutAim=summary([r for r in parts if not r['aim']]),
           exactGainChanges=sum(x['observed']!=y['observed'] for x,y in zip(gains,gains[1:])),
           bySecond=round(m['input']*1000/m['release'],3),cpu=b['all']['cpu'])
    print(role,s)
    results[role]=dict(pid=b['pid'],sha=m['motion'],stats=s,intervals=parts)
(h/'attribution.json').write_text(json.dumps(results,indent=1)+'\n')
