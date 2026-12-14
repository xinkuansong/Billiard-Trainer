"""Clip thread residency and matched queue sleeps to the same first 90 ms as the app probes."""
import sys,json,hashlib
from pathlib import Path
here=Path(__file__).resolve().parent
role=sys.argv[2]
folder=here/role
stage=Path(sys.argv[1])/role
load=lambda k:json.loads((folder/(k+'.json')).read_bytes())
a=load('alignment')
b=load('blocked')
m=load('metrics')
w=load('window')
assert a['motionSha']==w['motion']==m['motion'] and b['pid']==w['pid']==a['pid']
# Share the exact W42 XML decoding, process/thread selector and clock alignment.
source=here.parent/'w42/blocked.py'
segment=source.read_text().split('events={}')[0]
env=dict(__file__=str(folder/'blocked.py'))
sys.argv=[str(source),str(stage)]
exec(compile(segment,str(source),'exec'),env)
start=0
end=90
tm=env['tm']
r6=lambda x:round(x,6)
def clip(t,u):return max(0,min(end,u)-max(start,t))
dur={}
parts=[]
for t,row,_ in env['table']('thread-state'):
    x,y=tm(t),tm(t+int(row['duration'].text))
    if clip(x,y)<=0:continue
    state=env['fmt'](row,'state')
    parts.append((x,y))
    dur[state]=dur.get(state,0)+clip(x,y)
parts.sort()
assert parts[0][0]<=0 and parts[-1][1]>=end and all(x[1]==y[0] for x,y in zip(parts,parts[1:]))
assert abs(sum(dur.values())-end)<1e-5 and abs(dur.get('Blocked',0)-sum(clip(s['start'],s['end'])for s in b['blocked']))<1e-5
assert b['sha']['thread-state']==env['hashes']['thread-state']
waits=[s for s in b['blocked']if s['imageQueue'] and clip(s['start'],s['end'])>0]
def wait(x=0,y=90):return r6(sum(clip(max(x,s['start']),min(y,s['end']))for s in waits))
roots=[dict(start=r['a'],end=r['b'],within=r6(clip(r['a'],r['b'])),queueWithin=wait(r['a'],r['b']),queueFull=r['queueMs'])
        for r in b['roots']if clip(r['a'],r['b'])>0]
assert abs(sum(r['queueWithin']for r in roots)-wait())<1e-5
sol=m['firstSolve']
out=dict(arm=role,pid=w['pid'],motion=w['motion'],window=[0,end],threadStateSha=b['sha']['thread-state'],
    states={k:r6(v)for k,v in dur.items()},queue=wait(),roots=roots,app=w['early'],pages=w['firstPages'],
    firstSolve=sol,firstWaitWithin=r6(clip(sol['end'],sol['received'])),firstQueueOverlapWithin=wait(sol['end'],sol['received']),
    firstQueueOverlapFull=b['solveWait'][0]['queueMs'])
(folder/'early90.json').write_text(json.dumps(out,indent=1)+'\n')
for k in ['states','queue','roots','firstSolve','firstWaitWithin','firstQueueOverlapWithin','firstQueueOverlapFull']:print(k,out[k])
