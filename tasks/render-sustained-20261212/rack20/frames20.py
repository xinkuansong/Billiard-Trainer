"""W64 frozen frame chain. No device IO. Run from repository root with python3 -B."""
import json,hashlib,struct,math,itertools,statistics,bisect
from pathlib import Path
from collections import Counter
here=Path(__file__).resolve().parent
root=Path('output/performance-daily-wave63-20261214/rack/device/hands/complete')
prior=Path('tasks/performance-audit-20261209/implementation/w63/game.json')
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
prev=json.loads(prior.read_bytes())
def read(k):
    p=root/k
    assert sha(p)==prev['sha256'][k]
    return json.loads(p.read_bytes())
st=read('status.json')
assert st['pid']==1161 and st['msaa'] and st['direct'] and st['rate']==60
ss=st['samples'];t0=ss[0]['t'];times=[x['t']for x in ss]
blocks=[read(f'raw/block-{i}.json')for i in range(0,271,5)]
ev=sorted([v for b in blocks for v in b['events']],key=lambda x:x['id'])
marks=sorted([(e['t'],e['action'])for b in blocks for e in b['inputs']if e['action']in ('strike','contact','stop')])
assert [k for t,k in marks]==['strike','contact','stop']*13
shots=[tuple(t for t,k in marks[j:j+3])for j in range(0,39,3)]
def sample(t):return ss[bisect.bisect_right(times,t)-1]
def ids(s):return tuple(s['keys'])
changes=[(a['t'],b['t'],len(ids(a)),len(ids(b)))for a,b in zip(ss,ss[1:])if ids(a)!=ids(b)]
def tag(k):return [e for e in ev if e['event']==k]
gets,shown,will,did,cmd=map(tag,('get','shown','will','did','gpu53'))
bydraw={x['drawable']:x for x in cmd}
byp={x['id']:x['time']for x in shown}
assert len(cmd)==len(bydraw)==9388 and len(shown)==len(byp)==len(gets)==9386
assert len(set(g['drawable']for g in gets))==len(gets)
issued=sorted(c['issued']for c in cmd);entered=sorted(c['entered']for c in cmd)
def pending(t):return bisect.bisect_right(issued,t)-bisect.bisect_right(entered,t)
def phase(t):
    for i,(a,b,c) in enumerate(shots,1):
        if a<=t<c:return i,'stroke' if t<b else 'roll'
    return 0,'idle'
def eye(p):return struct.unpack('<16f',struct.pack('<16I',*p))
frames=[]
for i,(g,w,d) in enumerate(zip(gets,will,did,strict=True)):
    c=bydraw[g['drawable']];t=byp[g['id']];r=w['time'];s,e=c['gpuStart'],c['gpuEnd']
    assert c['issued']<=c['entered']<=g['start']<=g['time']<=c['encode']<=w['start']<=r<=d['start']<=d['time']<=c['submit']
    assert c['submit']<=(gets[i+1]['time']if i+1<len(gets)else st['tick'])
    assert c['ok'] and 0<s<=e and (not t or e<=t) and w['p']==d['p'] and not w['native'] and not d['native']
    assert (g['width'],g['height'],g['format'])==(1640,2360,81)
    a=sample(r);j=bisect.bisect_right(times,r)
    slot=ids(a) if j<len(ss) and ids(a)==ids(ss[j]) else None
    frames.append(dict(i=i,t=t,r=r,s=s,e=e,stamp=c['issued'],pose=tuple(w['p']),shot=phase(t)[0],part=phase(t)[1],readphase=phase(r),slot=slot,
      span=1000*(e-s),wait=1000*(g['time']-g['start']),q=1000*(c['entered']-c['issued']),back=pending(r),cpu=1000*(c['submit']-c['encode'])))
# Apportion the union of recorded command intervals equally among simultaneous commands.
# Pure interval accounting; cannot recover per-pass busy time from command timestamps.
events=sorted([(f[k],sign,i) for i,f in enumerate(frames) for k,sign in [('s',1),('e',-1)]])
for c in cmd:
    if c['encode']<gets[0]['time']:
        j=len(frames)+len(events)
        events.extend([(c['gpuStart'],1,j),(c['gpuEnd'],-1,j)])
events.sort()
active=set();last=events[0][0];union=0;peak=0
for t,sign,i in events:
    if active:union+=t-last
    peak=max(peak,len(active))
    for n in active:
        if n>=len(frames):continue
        f=frames[n]
        f['share']=f.get('share',0)+1000*(t-last)/len(active)
        if len(active)>1:f['multi']=f.get('multi',0)+1000*(t-last)
    if sign==1:active.add(i)
    else:active.remove(i)
    last=t
for f in frames:f.setdefault('multi',0)
def mean(g,k):return statistics.mean(x[k]for x in g)
def stats(g):
    if not g:return dict(n=0)
    pairs=[(a,b)for a,b in zip(g,g[1:])if b['i']==a['i']+1 and a['shot']==b['shot']]
    return dict(n=len(g),pairs=len(pairs),slow=sum(y['t']-x['t']>.025 for x,y in pairs),same=sum(y['pose']==x['pose']for x,y in pairs),
       overlap=sum(y['s']<x['e']for x,y in pairs),endGap=round(statistics.mean((y['e']-x['e'])*1e3 for x,y in pairs),4)if pairs else None,
       **{k:round(mean(g,k),4)for k in ('span','share','multi','wait','cpu','q','back')})
visible=[f for f in frames if f['t']]
assert all(a['t']<b['t']for a,b in zip(visible,visible[1:]))
windows=[[f for f in visible if f['shot']==i]for i in range(1,14)]
if __name__=='__main__':
    print('changes',[(round(x-t0,1),round(y-t0,1),a,b)for x,y,a,b in changes])
    for i,(g,(a,b,c)) in enumerate(zip(windows,shots),1):
        p,n=Counter(f['pose']for f in g).most_common(1)[0]
        print(i,len(ids(sample(a))),*[round(t-t0,1)for t in (a,b,c)],n,len(g),*[round(v,2)for v in eye(p)[12:15]],*[round(mean(g,k),2)for k in ('span','share','wait','q','back')])
