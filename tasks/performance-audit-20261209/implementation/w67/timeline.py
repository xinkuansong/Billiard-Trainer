"""Align app pose/receipt and Metal IO, GPU and the exact built-in display swap. Do not fill gaps."""
from pathlib import Path
import collections,sys,statistics as st,math,itertools,hashlib
h=Path(__file__).resolve().parent
p=Path(sys.argv[1])
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import xml,fmt,val,sha,read,group,json
s=read(p/'state.json')
data=read(p/'block.json')
pid=s['pid']
record=read(p/'record.json')
assert '--attach' not in record and record[record.index('--launch')+1:]==['--','com.youbilliards.w67native',*read(p/'args.json')]
assert pid==read(p/'ready.json')['pid']==int((p/'record67.go').read_text()) and s['status']=='done'
a,c,t=[r['t']for r in data['inputs'] if r['action'] in ('strike','contact','stop')]
events=data['events']
def pick(tag,key='start'):
    return sorted((x for x in events if x['event']==tag),key=lambda x:x[key])
will,gets,did=map(pick,['will','get','did'])
shown={x['id']:x['time']for x in pick('shown','id')}
poses={x['serial']:x for x in will+did}
assert len(poses)==len(will)+len(did)
used=set()
def rows(name):
    f=p/(name+'.xml')
    used.add(f)
    return xml(f)
def own(r):return fmt(r,'process').endswith('('+str(pid)+')')
points={}
for r in rows('os-signpost'):
    if not (own(r) and fmt(r,'subsystem')=='com.youbilliards.w67native' and fmt(r,'message').startswith('id ')):continue
    assert fmt(r,'name')=='Render67'
    serial=int(fmt(r,'message').split()[1].replace(',',''))
    pt=val(r,'time'),fmt(r,'thread')
    assert serial in poses and points.get(serial,pt)==pt
    points[serial]=pt
assert points
lo=max(t-round(poses[k]['after']*1e9) for k,(t,_)in points.items())
hi=min(t-round(poses[k]['before']*1e9) for k,(t,_)in points.items())
print('marks',len(points),lo,hi,hi-lo,collections.Counter(q[1] for q in points.values()))
assert lo<=hi and hi-lo<50000
offset=(lo+hi)//2
stamp=lambda x:round(x*1e9)+offset
origin=stamp(a)
def rel(ns):
    return (ns-origin)/1e6 if ns is not None else None
def ms(t):return rel(stamp(t))
def end(r):return val(r,'start')+val(r,'duration')
io=list(rows('metal-io-surface-access'))
writes=group([r for r in io if val(r,'access-type')==1],'surface-id')
bycmd=group(io,'cmdbuffer-id')
presents=group(rows('ca-client-present-request'),'cmdbuffer-id')
gpu=group(rows('metal-gpu-intervals'),'cmdbuffer-id')
complete=group(rows('metal-command-buffer-completed'),'cmdbuffer-id')
queues={val(r,'swap-id'):val(r,'timestamp') for r in rows('display-surface-queue')}
vsync=sorted(set(val(r,'timestamp') for r in rows('display-vsyncs-interval')))
swaps=[r for r in rows('display-surface-swap') if fmt(r,'display-name')=='Built-In Display']
def last(c):return max((end(x) for x in gpu.get(c,[])),default=None)
def finish(c):return max((val(x,'timestamp') for x in complete.get(c,[])),default=None)
buffers={}
for b in rows('metal-application-command-buffer-submissions'):
    if not own(b):continue
    cmd=val(b,'cmdbuffer-id')
    for w in bycmd.get(cmd,[]):
        if val(w,'access-type')!=1 or val(w,'pid')!=pid:continue
        surf=val(w,'surface-id')
        pr=[i for i in presents.get(cmd,[]) if val(i,'surface-id')==surf]
        if len(pr)!=1 or (val(w,'width'),val(w,'height'))!=tuple(s['size']):continue
        assert cmd not in buffers
        buffers[cmd]=dict(thread=fmt(b,'thread'),surf=surf,start=val(b,'start'),commit=end(b),request=val(pr[0],'timestamp'))
print('buffers',len(buffers),'swaps',len(swaps))
def intervals(cmd,part=None):
    return [(val(r,'start'),end(r)) for r in gpu.get(cmd,[])if not part or fmt(r,'channel-name')==part]
def length(seq):
    total=0
    end0=None
    for l,r in sorted(seq):
        if end0 is None or l>end0:end0=l
        total+=max(0,r-end0)
        end0=max(end0,r)
    return total/1e6
def latest(surf,tm):
    return max(((val(r,'timestamp'),val(r,'cmdbuffer-id')) for r in writes[surf] if val(r,'timestamp')<=tm),default=(None,None))[1]
def match(cmd,receipt):
    surface=buffers[cmd]['surf']
    final=last(cmd)
    candidates=[]
    if not final:return []
    for z in swaps:
        ts=val(z,'timestamp')
        if ts<final or ts>final+150000000 or ts not in vsync:continue
        gen=val(z,'generation-time')
        sub=queues.get(val(z,'swap-id'))
        out=val(z,'surface-id')
        plane=val(z,'layer1-surface-id')
        target=val(z,'desired-presentation-time')
        if not gen or not sub:continue
        dest=plane if plane and out==surface else out
        same=list(dict.fromkeys(val(w,'cmdbuffer-id')for w in writes[dest] if gen<=val(w,'timestamp')<=sub))
        pair=[k for k in same if any(val(m,'access-type')==0 and val(m,'surface-id')==surface for m in bycmd[k])]
        base=dict(swap=rel(ts),queue=rel(sub),generation=rel(gen),target=rel(target) if target else None,output=out,plane=plane,
                  agrees=abs(ts-stamp(receipt))<10000 if receipt else None)
        if not pair and surface==out and latest(surface,ts)==cmd and len([m for m in writes[surface] if final<val(m,'timestamp')<ts])==0:
            candidates.append(dict(base,route='direct'))
            continue
        if len(pair)!=1:continue
        m=pair[0]
        reads=[val(n,'timestamp')for n in bycmd[m] if val(n,'access-type')==0 and val(n,'surface-id')==surface]
        if latest(surface,min(reads))!=cmd:continue
        samples=[val(n,'start')for n in gpu[m] if fmt(n,'channel-name')=='Fragment' and 'Read Surface:' in fmt(n,'event-label') and str(surface) in fmt(n,'event-label').split(' ->')[0].split()]
        if not samples or not final<=min(samples)<=ts:continue
        if not all(last(k) and finish(k) for k in same) or max(last(k)for k in same)>ts:continue
        candidates.append(dict(base,route='composer',composer=m,sampled=rel(min(samples)),compositionEnd=rel(max(last(k) for k in same))))
    return candidates
frames=[]
for i,w in enumerate(will):
    if w['serial'] not in points:continue
    nxt=will[i+1]['start'] if i+1<len(will) else s['tick']
    gs=[g for g in gets if w['start']<=g['start']<=g['time']<nxt]
    ds=[z for z in did if w['start']<=z['start']<nxt]
    row=dict(i=i,will=ms(w['start']),thread=points[w['serial']][1],nGet=len(gs),nDid=len(ds),nextWill=ms(nxt))
    frames.append(row)
    if len(gs)!=1 or len(ds)!=1:continue
    g,z=gs[0],ds[0]
    receipt=shown.get(g['id'])
    row.update(did=ms(z['start']),get=ms(g['start']),ready=ms(g['time']),drawable=g['drawable'],display=ms(receipt)if receipt else receipt)
    if z['serial'] not in points or points[z['serial']][1]!=row['thread']:continue
    matches=[k for k,b in buffers.items() if b['thread']==row['thread'] and max(stamp(g['time']),stamp(z['start']))<=b['commit']<stamp(nxt)]
    row['candidates']=len(matches)
    if len(matches)!=1:continue
    cmd=matches[0]
    b=buffers[cmd]
    row.update(cmd=cmd,src=b['surf'],commit=rel(b['commit']),submitStart=rel(b['start']),request=rel(b['request']))
    scope=intervals(cmd)
    if not scope:continue
    row.update(gpuStart=rel(min(r[0]for r in scope)),gpuEnd=rel(last(cmd)),complete=rel(finish(cmd)),
               gpuUnion=length(scope),fragment=length(intervals(cmd,'Fragment')),vertex=length(intervals(cmd,'Vertex')))
    for name,ch in [('frag','Fragment'),('vert','Vertex')]:
        itv=intervals(cmd,ch)
        if itv:row.update({name+'Start':rel(min(l for l,r in itv)),name+'End':rel(max(r for l,r in itv))})
    possible=match(cmd,receipt)
    row['possibleSwaps']=len(possible)
    if len(possible)==1:row.update(possible[0])
assert len({f['cmd']for f in frames if 'cmd'in f})==sum('cmd'in f for f in frames)
print('rows',len(frames),collections.Counter((f.get('candidates'),f.get('possibleSwaps'),f.get('agrees')) for f in frames))
for f in frames[:4]:print(f)
out=dict(pid=pid,origin=origin,offset=offset,uncertaintyNs=hi-lo,contact=ms(c),stop=ms(t),rows=frames,
    source={f.name:sha(f)for f in [p/'block.json',p/'state.json',p/'record.json',p/'ready.json',p/'toc.xml',*sorted(used)]})
(h/'timeline.json').write_text(json.dumps(out,indent=1)+'\n')
