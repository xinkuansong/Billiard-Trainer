"""Summarize only one on-device manual session. Keep all events, including spurious/short windows."""
import json,sys,math,statistics,datetime,hashlib
from pathlib import Path
from phase import phase
p=Path(sys.argv[1])
def read(name):return json.loads((p/name).read_bytes())
def dump(name,x):(p/name).write_text(json.dumps(x,indent=1)+'\n')
def clock(t):return datetime.datetime.fromtimestamp(t).strftime('%H:%M:%S.%f')[:12]
h=read('latest.json')
assert h['mode']=='manual'and h['session']==json.loads((p.parent/'new-table/confirmed.json').read_bytes())['head']['session']
a=read('actions.json')
s=read('readings.json')
old=read('summary.json')
chunks=next((p/'chunks').rglob('000000.json')).parent
allfiles=[chunks/('%06d.json'%i) for i in range(h['seq']+1)]
dump('files.json',{f.name:hashlib.sha256(f.read_bytes()).hexdigest()for f in allfiles})
ev=[e for f in allfiles for e in json.loads(f.read_bytes())['events']]
out=sorted(set(e['t'] for e in ev if e['kind']=='shown'and e['t']>0))
assert len(out)==old['uniqueShown']
active=[e for e in a if e['kind']!='ready']
assert active
begin=active[0]['t']
finish=min(h['stamp'],active[-1]['t']+1)
ws=[x for x in s if begin-1.1<=x['t']<=finish+1.1]
r=phase(p)
delta=statistics.median(x['wall']-x['t'] for x in s)
summary=dict(session=h['session'],capture=[clock(s[0]['wall']),clock(s[-1]['wall'])],firstEvent=clock(begin+delta),lastEvent=clock(active[-1]['t']+delta),
    activitySeconds=active[-1]['t']-begin,recordSeconds=old['wallSeconds'],nReadings=len(s),handReadings=len(ws),
    levelPercent=[round(ws[0]['level']*100,2),round(ws[-1]['level']*100,2)], thermal=sorted(set(x['thermal']for x in ws)),
    power=sorted(set(x['power']for x in ws)),brightness=sorted(set(x['brightness']for x in ws)),lowPower=any(x['lowPower']for x in ws),
    allActive=all(x['active']and x['mode3D']and x['attached']for x in ws),statuses=old['count'],unclosed=old['unclosed'],issues=old['issues'],
    gaugeChanges=r['changes'],shots=[])
for w in old['windows']:
    if w['phase']!='stroke':continue
    roll=next((z for z in old['windows']if z['shot']==w['shot']and z['phase']=='rolling'),None)
    if roll is None:continue
    ts=[x for x in out if w['start']<=x<roll['end']]
    gaps=[1000*(v-u)for u,v in zip(ts,ts[1:])]
    summary['shots'].append(dict(index=w['shot'],start=clock(delta+w['start']),strokeFPS=w['windowFPS'],rollingFPS=roll['windowFPS'],
        firstMs=w['firstMs'],duration=roll['end']-w['start'],frames=len(ts),slow20=sum(g>20 for g in gaps),
        worstMs=max(gaps,default=None),beforeStopMs=(roll['end']-ts[-1])*1000 if ts else None))
shots=summary['shots']
if shots:
    summary['allShots']=dict(n=len(shots),duration=sum(x['duration']for x in shots),nFrames=sum(x['frames']for x in shots),
        fps=sum(x['frames']for x in shots)/sum(x['duration']for x in shots),slow20=sum(x['slow20']for x in shots),
        intervals=sum(max(0,x['frames']-1)for x in shots),medianFirstMs=statistics.median(x['firstMs']for x in shots if x['firstMs']!=None))
dump('session.json',summary)
print({k:v for k,v in summary.items() if k not in ('gaugeChanges','shots','session')})
