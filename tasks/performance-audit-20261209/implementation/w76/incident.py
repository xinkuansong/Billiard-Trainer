"""Post-mortem for W76. Refuse a complete pair, keep all markers and distinguish repeated input."""
from pathlib import Path
import json,sys,hashlib,math,statistics as st,itertools,struct
if not __debug__:raise RuntimeError('assertions required')
h=Path(__file__).resolve().parent
p=Path(sys.argv[1])
read=lambda f:json.loads(f.read_bytes())
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
f=read(h/'frozen.json')
assert p.name=='performance-daily-wave76-20261214' and all(sha(Path(k))==v for k,v in (f['inputs']|read(h/'tools.json')).items())
assert 'AssertionError' in (p/'window.log').read_text() and read(p/'device/close.json')==dict(removed=True,same=True)
assert not any((p/'device'/k).exists()for k in ('B2','A2'))
def output(name,x):(p/name).write_text(json.dumps(x,ensure_ascii=False,indent=1,allow_nan=False)+'\n')
def diff(a,b):return sorted(k for k in a.keys()|b.keys() if a.get(k)!=b.get(k))
def value(x,n='d'):return struct.unpack('>'+n,struct.pack('>'+('Q' if n=='d' else 'I'),int(x)))[0]
summary=dict(complete=False,accept=False,why='additional strike/contact in B1, tail mismatched, B2 and A2 not run',runs={})
states={}
for tag in ['A1','B1']:
 d=p/'device'/tag
 s=states[tag]=read(d/'state.json')
 assert s['status']=='done' and s['pid']==read(d/'launch.json')['result']['process']['processIdentifier']
 assert all(s[k]['eligible23'] and s[k]['shas']==[f['N'if tag=='A1'else 'B']]for k in ('ready69','final69'))
 assert read(d/'args.json')==f['args']+['-w69Arm='+tag[0]]
 b=read(d/'block.json')
 marks=b['inputs']
 actions=[u['action']for u in marks]
 assert actions==['strike','contact','stop']+(['toThird']if tag=='A1'else['strike','contact'])
 assert (d/'qualified.json').exists()==(tag=='A1')
 a,c,t=[u['t']for u in marks[:3]]
 start2=marks[3]['t'] if tag=='B1' else None
 ordered=lambda k:sorted([q for q in b['events']if q['event']==k],key=lambda q:q['start'])
 w,di,g=map(ordered,['will','did','get'])
 ack=[q for q in b['events']if q['event']=='shown']
 stamps={e['id']:e['time'] for e in ack}
 assert len(ack)==len(stamps) and len({e['id'] for e in g})==len(g)
 ts=sorted({q['time'] for q in ack if q['time']>0})
 by={}
 ledger=[]
 for i,r in enumerate(w):
    stop=w[i+1]['start'] if i+1<len(w)else s['tick']
    gs=[e for e in g if r['start']<=e['start']<=e['time']<stop]
    ds=[e for e in di if r['start']<=e['start']<stop]
    if len(gs)!=1 or len(ds)!=1:
        ledger.append(dict(index=i,will=r['start'],unmatched=[len(gs),len(ds)]))
        continue
    get,did=gs[0],ds[0]
    stamp=stamps.get(get['id'])
    matched=bool(stamp and stamp>=max(did['start'],get['time']) and r['thread']==get['thread']==did['thread'] and list(stamps.values()).count(stamp)==1)
    if matched:by[stamp]=r
    ledger.append(dict(index=i,will=r['start'],did=did['start'],ready=get['time'],id=get['id'],shown=stamp,matched=matched,
        stable=r['p']==did['p']and r['m']==did['m'],afterStopMs=1000*(stamp-t)if stamp else stamp))
 output('incident-'+tag+'.json',ledger)
 def mov(x,y,i):return x['poses'][i][12:15]!=y['poses'][i][12:15]
 def phase(l,r):
    pos=[z for z in ts if l<=z<r]
    gaps=[(y-x)*1000 for x,y in zip(pos,pos[1:])]
    pairs=[(by[x],by[y])for x,y in zip(pos,pos[1:]) if x in by and y in by]
    cue=sum(not x['hidden'] and not y['hidden'] and mov(x,y,17)for x,y in pairs)
    balls=sum(any(mov(x,y,i)for i in range(16))for x,y in pairs)
    slow=[v>20 for v in gaps]
    ages=[1000*(x-by[x]['start'])for x in pos if x in by]
    return dict(seconds=r-l,n=len(pos),fps=len(pos)/(r-l),over20=sum(slow),within20Pct=100*(1-sum(slow)/len(gaps))if gaps else None,
       maxSlowRun=max([len(list(seq))for flag,seq in itertools.groupby(slow)if flag],default=0),
       p95=sorted(gaps)[math.ceil(.95*len(gaps))-1] if gaps else None,willMedian=st.median(ages)if ages else None,
       cue=cue,cuePerSec=cue/(r-l),balls=balls,ballsPerSec=balls/(r-l),camera=sum(x['p']!=y['p']for x,y in pairs),
       hidden=sum(by[x]['hidden']for x in pos if x in by),pairs=len(pairs),unmatched=len(pos)-len(ages),firstMs=(pos[0]-l)*1000 if pos else None)
 spans=dict(shot=(a,t),stroke=(a,c),steadyStroke=(a+.2,c),roll=(c,t),steadyRoll=(c+.2,t),earlyRoll=(c,c+2),earlySteady=(c+.2,c+2.2),lateRoll=(c+2,t),lateSteady=(c+2.2,t),tail=(t,t+7),rest=(t+1,t+7),idleBeforeExtraInput=(t+1,t+2.57469))
 if start2:spans.update(strike2ToEnd=(start2,s['tick']),contact2ToEnd=(marks[4]['t'],s['tick']))
 def first(l,r,test):return next((1000*(x-l) for x in ts if l<=x<r and x in by and test(by[x])),None)
 def moved(q,i):return q['poses'][i][12:15]!=s['initial'][i][12:15]
 windows={k:phase(l,r) for k,(l,r)in spans.items()}
 info=dict(pid=s['pid'],qualified=(d/'qualified.json').exists(),sha={k:sha(d/k)for k in ('launch.json','args.json','block.json','state.json')},
    inputs=marks,relativeStopMs=[[row['action'],1000*(row['t']-t)]for row in marks],positive=len(ts),zero=sum(z==0 for z in stamps.values()),
    positiveDuplicate=sum(z>0 for z in stamps.values())-len(ts),missing=len(set(v['id'] for v in g)-set(stamps)),joined=len(by),
    counts=[len(x) for x in [w,di,g,ack]],unstable=sum(x.get('stable') is False for x in ledger),
    firstCueMs=first(a,c,lambda q:not q['hidden'] and moved(q,17)),firstBallMs=first(c,t,lambda q:any(moved(q,i)for i in range(16))),
    firstFinalBallPoseVsStopMs=next((1000*(z-t)for z in ts if c<=z<(start2 or t+7)and z in by and by[z]['poses'][:16]==s['final'][:16]),None),
    lastPositiveMs=1000*(ts[-1]-t),lastMatchesRunEnd=ts[-1]in by and by[ts[-1]]['poses']==s['final'],
    firstPositiveAfterStopMs=first(t,t+1,lambda q:True),windows=windows,runEndDuringMovement=s['samples'][-1]['playing'],
    samples=[{k:q[k]for k in ['phase','velocity','shot','rate','moving','playing','target','rule','active','attached','thermal','brightness','level','charging','lowPower','first']}for q in s['samples']])
 summary['runs'][tag]=info
 print(tag,info['pid'],info['counts'],info['positive'],info['joined'],info['zero'],info['missing'],info['firstCueMs'],info['firstBallMs'])
 for key in spans:
    r=windows[key];print(key,*[round(r[k],3)if r[k]!=None else None for k in ['n','fps','over20','within20Pct','p95','maxSlowRun','pairs','cue','cuePerSec','balls','ballsPerSec','camera','willMedian','firstMs']])
x,y=states.values()
board=lambda q:q['board']
checks={}
for i,(l,r) in enumerate(zip(x['samples'],y['samples'],strict=True)):
 delta={k:[value(b)-value(a)for a,b in zip(l['board'][k],r['board'][k])] for k in diff(board(l),board(r)) if k in l['board'] and k in r['board']}
 checks[l['phase']]=dict(different=diff(l,r),aim=diff(l['aim'],r['aim']),boardDelta=delta,maxComponent=max((abs(t) for a in delta.values() for t in a),default=0))
summary['differences']=dict(phase=checks,initialPose=[k for i,k in enumerate(x['keys65'])if x['initial'][i]!=y['initial'][i]],
   initialCenters=[k for i,k in enumerate(x['keys65'])if x['initial'][i][12:15]!=y['initial'][i][12:15]],
   binding=diff(x['ready69'],y['ready69']),setup=[k for k in ('choice','size','cameraFOV','lights','lightState','native','msaa','maxRate','closeup','keys65','children')if x[k]!=y[k]],
   solved=diff(x['solved'],y['solved']),events=[[a,b]for a,b in itertools.zip_longest(x['solved']['events'],y['solved']['events'])if a!=b],
   timeUs=1e6*(value(y['solved']['time'],'f')-value(x['solved']['time'],'f')),nextDuringMotion=diff(x['next'],y['next']))
output('incident.json',summary)
print({k:v for k,v in summary['differences'].items()if k!='phase'})
print(checks['ready'],checks['stopped'])
