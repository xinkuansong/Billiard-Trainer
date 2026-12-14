"""Reconstruct only main-thread states of this gesture. Match each switch on its clock tick, never nearest-neighbor."""
import sys,hashlib,json,statistics
from xml.etree import ElementTree as et
from pathlib import Path
from collections import Counter
h=Path(__file__).resolve().parent
p=Path(sys.argv[1])
q=json.loads((h/'alignment.json').read_bytes())
base=sum(q['origin'])/2
ev=Path((p/'run.txt').read_text().strip())/'evidence'
assert ev.parent.name==q['run']
hashes={}
def table(name):
    file=p/(name+'.xml')
    with file.open('rb') as f:hashes[name]=hashlib.file_digest(f,'sha256').hexdigest()
    tree=et.parse(file)
    idx={v.get('id'):v for v in tree.iter()if v.get('id')}
    def at(v):return idx[v.get('ref')]if v.get('ref')else v
    labels=[v.text for v in tree.findall('./node/schema/col/mnemonic')]
    for row in tree.iter('row'):
        ns=int(at(row[0]).text)
        if not -20<ns/1e6-base<q['release']+30:continue
        r=dict(zip(labels,map(at,row)))
        if 'thread'in r and r['thread'].get('fmt')!=q['thread']:continue
        yield ns,r,at
def tm(ns):return round(ns/1e6-base,6)
def fmt(r,k):return r[k].get('fmt')
def frames(v,at):return [at(f).get('name','?')for f in v]
events={}
for t,r,_ in table('context-switch'):
    events.setdefault(t,[]).append(fmt(r,'event'))
bt={}
for t,r,at in table('context-switch-sample'):
    if fmt(r,'thread-state')=='Blocked' and len(r['backtrace']):
        stack=frames(r['backtrace'],at)
        assert t not in bt or bt[t]==stack
        bt[t]=stack
states=[]
stacks=[]
for t,r,_ in table('thread-state'):
    a,b=tm(t),tm(t+int(r['duration'].text))
    if not (a<q['release'] and b>0):continue
    state=fmt(r,'state')
    d=dict(start=a,end=b,state=state)
    if state=='Blocked':
        stack=bt.get(t,[])
        if stack not in stacks:stacks.append(stack)
        d.update(stack=stacks.index(stack),switch='Blocked' in events.get(t,[]),wake=fmt(r,'made-runnable-by-thread'),
                 resume='Runnable' in events.get(t+int(r['duration'].text),[]),
                 imageQueue='usleep' in stack and any('RB::SurfacePool::wait_image_queue' in v for v in stack))
    states.append(d)
states.sort(key=lambda x:x['start'])
assert all(x['end']<=y['start']for x,y in zip(states,states[1:]))
blocked=[x for x in states if x['state']=='Blocked']
iq=[x for x in blocked if x['imageQueue']]
print('states',len(states),len(blocked),'iq',len(iq),Counter((x['switch'],x['resume'],x['wake']) for x in iq).most_common(5))
assert iq and all(x['switch'] for x in iq)
print('stack',stacks[iq[0]['stack']][:11])
cpu=[]
for t,r,at in table('time-profile'):
    cpu.append((tm(t),frames(list(r.values())[-1],at)))
def overlap(x,a,b):return max(0,min(b,x['end'])-max(a,x['start']))
def report(a,b,cat=False):
    dur=Counter()
    for x in states:
        dt=overlap(x,a,b)
        if dt>0:dur[x['state']]+=dt
    counts=Counter()
    if cat:
        for t,stack in cpu:
            if not a<=t<b:continue
            counts['samples']+=1
            for n in ['GraphHost.flushTransactions','FreePlayView.','dailyPaletteBall','updateUIView','AngleSceneView.','RB::','CA::Transaction','MobileTableRendering.isEnabled','handlePan','requestLiveTrajectoryPreview','DailyTemplateHeader','PositionPlayViewModel.','SwiftUI','AG::Graph']:
                counts[n]+=any(n in v for v in stack)
    waits=[x for x in iq if overlap(x,a,b)]
    result=dict(a=a,b=b,ms=round(b-a,6),states={k:round(v,6)for k,v in dur.items()},queueMs=round(sum(overlap(x,a,b)for x in waits),6),sleeps=len(waits))
    if cat:result['cpu']=counts
    return result
writes={}
for t,r,at in table('metal-io-surface-access'):
    if int(r['pid'].text)==q['pid'] and int(r['access-type'].text)==1:
        key=fmt(r,'cmdbuffer-id')
        writes.setdefault(key,[]).append(dict(t=tm(t),surface=int(r['surface-id'].text),size=[int(r[k].text)for k in ('width','height')]))
roots=[]
for u in q['roots']:
    w,=writes[u['cmd']]
    root=dict(**report(u['start'],u['end']),cmd=u['cmd'],write=w,inner=u['inner'],innerEnd=u['innerEnd'])
    roots.append(root)
assert all(x['b']<=y['a'] for x,y in zip(roots,roots[1:]))
alltime=report(0,q['release'],True)
hot=[r for r in roots if r['sleeps']]
print('overall',alltime)
print('encodes',len(roots),len(hot),'queue',sum(r['queueMs']for r in roots),'cpuSpan',sum(r['ms']for r in roots),'median',statistics.median(r['queueMs'] for r in roots),'pool',Counter(r['write']['surface']for r in roots))
peak=max(roots,key=lambda r:r['queueMs'])
print('peak',peak)
print('peak delays',[round(x['end']-x['start'],3)for x in iq if overlap(x,peak['a'],peak['b'])])
gaps=[report(x['at'],y['at'],i<4) for i,(x,y) in enumerate(zip(q['requests'],q['requests'][1:]))]
print('gaps',gaps[:3])
solves=[report(r['end'],min(r['receive'],q['release'])) for r in q['solves']]
print('solves',len(solves),sum(x['ms']for x in solves),sum(x['queueMs']for x in solves))
e=json.loads((ev/'T1/motion.json').read_bytes())['events']
inputs=[r for r in e if r['k']=='input']
pans=[r for r in e if r['k']=='pan41']
z=pans[0]['t']
ms=lambda t:round((t-z)*1e3,6)
release,=[v for v in e if v['k']=='after']
sample=[]
for f in q['requests'][:4]:
    sub,=[r for r in e if r['k']=='submit' and r['seq']==f['seq']]
    will,=[r for r in e if r['k']=='will' and sub['start']<=r['t']<=sub['encoded']]
    sample.append(dict(request=f,will=ms(will['t']),eye=[i+1 for i,r in enumerate(inputs)if r['pose'][12:15]==will['pose'][12:15]]))
print('eyes',sample)
onset=[dict(pan=x['pan'],t=ms(x['t']),stamp=ms(x['stamp']))for x in pans[:6]]
print('pan',onset)
print('settled',inputs[-1]['pose']==release['pose'],release['complete'],release['paused'])
out=dict(run=q['run'],pid=q['pid'],thread=q['thread'],sha=hashes,all=alltime,roots=roots,peak=peak,gaps=gaps,solveWait=solves,
    onset=onset,eyes=sample,endPoseEqual=inputs[-1]['pose']==release['pose'],endDirectionEqual=release['direction']==[inputs[-1]['aim'][k]for k in (0,2)],
    after=release,stacks=stacks,blocked=blocked)
(h/'blocked.json').write_text(json.dumps(out,indent=1,ensure_ascii=False)+'\n')
