"""For the record with no matched sleeps, independently bound all suspension using actual
thread residency across the entire gesture and each main-thread RBLayer command.
The W42 nonempty-wait analysis failed and its exit status is not replaced.
"""
from pathlib import Path
from collections import Counter
import sys,json,hashlib
from xml.etree import ElementTree as et
home=Path(__file__).resolve().parent
h=home/'isolated'
folder=Path(sys.argv[1])/'isolated'
a=json.loads((h/'alignment.json').read_bytes())
logs=(folder.parent/'isolated-trace.log').read_text()
assert "assert iq and all(x['switch'] for x in iq)" in logs and 'iq 0 []' in logs
base=sum(a['origin'])/2
tm=lambda n:round(n/1e6-base,6)
sha={}
def table(key):
    p=folder/(key+'.xml')
    with p.open('rb') as f:sha[key]=hashlib.file_digest(f,'sha256').hexdigest()
    tree=et.parse(p)
    keys=[v.text for v in tree.findall('./node/schema/col/mnemonic')]
    idx={x.get('id'):x for x in tree.iter()if x.get('id')}
    get=lambda x:idx[x.get('ref')]if x.get('ref')else x
    for row in tree.iter('row'):
        d=dict(zip(keys,map(get,row)))
        if 'thread'in d and d['thread'].get('fmt')!=a['thread']:continue
        t=int(get(row[0]).text)
        duration=int(d['duration'].text)if 'duration'in d else 0
        if tm(t+duration)<0 or tm(t)>a['release']:continue
        yield t,d,get
fmt=lambda r,k:r[k].get('fmt')
states=[]
for t,r,_ in table('thread-state'):
    stop=t+int(r['duration'].text)
    if tm(stop)<=0 or tm(t)>=a['release']:continue
    states.append(dict(start=tm(t),end=tm(stop),state=fmt(r,'state'),tick=t,stop=stop))
states.sort(key=lambda s:s['tick'])
assert states[0]['start']<=0 and states[-1]['end']>=a['release']
assert all(x['stop']==y['tick']for x,y in zip(states,states[1:]))
samples={}
for t,r,get in table('context-switch-sample'):
    if fmt(r,'thread-state')!='Blocked':continue
    stack=[get(item).get('name','?')for item in r['backtrace']]
    assert t not in samples or samples[t]==stack
    samples[t]=stack
switches={}
for t,r,get in table('context-switch'):switches.setdefault(t,set()).add(fmt(r,'event'))
blocked=[s for s in states if s['state']=='Blocked']
stacks=[]
for r in blocked:
    stack=samples.get(r['tick'],[])
    if stack not in stacks:stacks.append(stack)
    r.update(switch='Blocked' in switches.get(r['tick'],()),resume='Runnable' in switches.get(r['stop'],()),
        stack=stacks.index(stack),imageQueue='usleep' in stack and any('RB::SurfacePool::wait_image_queue' in v for v in stack))
assert not any(x['imageQueue']for x in blocked)
assert not any('wait_image_queue' in frame for s in samples.values() for frame in s)
cpu=[]
for t,r,get in table('time-profile'):
    cpu.append((tm(t),[get(x).get('name','?')for x in list(r.values())[-1]]))
writes={}
for t,r,get in table('metal-io-surface-access'):
    if int(r['pid'].text)==a['pid'] and int(r['access-type'].text)==1:
        writes.setdefault(fmt(r,'cmdbuffer-id'),[]).append(dict(t=tm(t),size=[int(r[k].text)for k in ('width','height')],surface=int(r['surface-id'].text)))
r6=lambda x:round(x,6)
def residency(x,y,profile=False):
    overlap=lambda s:max(0,min(s['end'],y)-max(s['start'],x))
    amounts=Counter()
    for s in states:
        if s['end']<=x or s['start']>=y:continue
        amounts[s['state']]+=overlap(s)
    assert abs(sum(amounts.values())-(y-x))<1e-5
    matches=[s for s in blocked if s['imageQueue'] and overlap(s)>0]
    result=dict(a=x,b=y,ms=r6(y-x),states={k:r6(v)for k,v in amounts.items()},
        queueMs=r6(sum(overlap(q)for q in matches)),sleeps=len(matches))
    if profile:
        seq=[s for t,s in cpu if x<=t<y]
        labels=['GraphHost.flushTransactions','FreePlayView.','dailyPaletteBall','updateUIView','AngleSceneView.','RB::','CA::Transaction','MobileTableRendering.isEnabled','handlePan','requestLiveTrajectoryPreview','DailyTemplateHeader','PositionPlayViewModel.','SwiftUI','AG::Graph']
        result['cpu']=dict(samples=len(seq),**{n:sum(any(n in f for f in s)for s in seq)for n in labels})
    return result
roots=[]
for r in a['roots']:
    w,=writes[r['cmd']]
    assert w['size']==[2368,1664] and r['start']<=r['inner']<=r['innerEnd']<=r['end']
    roots.append(dict(**residency(r['start'],r['end']),cmd=r['cmd'],write=w,inner=r['inner'],innerEnd=r['innerEnd']))
assert all(x['b']<=y['a'] for x,y in zip(roots,roots[1:]))
status=dict(coverageFrom=states[0]['start'],coverageTo=states[-1]['end'],intervals=len(states),blocked=len(blocked),
    identified=sum(bool(stacks[s['stack']])for s in blocked),rootCount=len(roots),rootWall=r6(sum(r['ms']for r in roots)),
    insideFirst90=r6(sum(r['states'].get('Blocked',0)for r in roots if r['b']<=90)),
    blockedInside=r6(sum(r['states'].get('Blocked',0)for r in roots)),
    blockedBeforeEncode=r6(sum(residency(r['a'],r['inner'])['states'].get('Blocked',0)for r in roots)))
print(status)
summary=dict(method='whole-window scheduler residency, W42 nonempty stack check failed',coverage=status,
    run=a['run'],pid=a['pid'],thread=a['thread'],sha=sha,all=residency(0,a['release'],True),roots=roots,stacks=stacks,blocked=blocked,
    gaps=[residency(x['at'],y['at'],i<4)for i,(x,y)in enumerate(zip(a['requests'],a['requests'][1:]))],
    solveWait=[residency(r['end'],min(r['receive'],a['release']))for r in a['solves']])
print(summary['all'])
(h/'blocked.json').write_text(json.dumps(summary,indent=1)+'\n')
