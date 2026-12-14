"""Positive CAMetalDrawable presentedTime only. Render delegate timestamps measure work and identify poses."""
import sys,json,statistics as st,math,hashlib,collections,itertools
from pathlib import Path
h=Path(__file__).resolve().parent
box=Path(sys.argv[1]);prev=Path(sys.argv[2])
p=box/'device/shot'
read=lambda f:json.loads(f.read_bytes())
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
diff=lambda a,b:sorted(k for k in a.keys()|b.keys() if a.get(k)!=b.get(k))
ms=lambda x:round(1000*x,5)
s=read(p/'state.json')
assert s['pid']==read(p/'launch.json')['result']['process']['processIdentifier']
assert s['native']=='LayoutAwareSceneView' and s['status']=='done'
data=read(p/'block.json')
inputs=data['inputs']
assert [u['action'] for u in inputs if u['action'] in ('strike','contact','stop')]==['strike','contact','stop']
a,c,t=[e['t']for e in inputs if e['action'] in ('strike','contact','stop')]
ev=data['events']
def pick(tag,key='start'):return sorted((q for q in ev if q['event']==tag),key=lambda q:q[key])
will,gets,did=map(pick,['will','get','did'])
shown=pick('shown','id')
byid={q['id']:q for q in shown}
assert len(byid)==len(shown) and len(set(q['id'] for q in gets))==len(gets)
positive=sorted(q['time'] for q in shown if q['time']>0)
allpos=sorted(set(positive))
def dist(seq):
    q=sorted(seq)
    if not q:return dict(n=0)
    return dict(n=len(q),p50=round(st.median(q),5),p95=round(q[math.ceil(.95*len(q))-1],5),max=round(max(q),5))
def interval_stats(stamps):
    gaps=[1000*(r-l)for l,r in zip(stamps,stamps[1:])]
    slow=[v>20 for v in gaps]
    runs=[len(list(items)) for high,items in itertools.groupby(slow) if high]
    return dict(ms=dist(gaps),over20=sum(slow),over25=sum(x>25 for x in gaps),within20Pct=round(100*(1-sum(slow)/len(slow)),3) if slow else None,
        slowRunLengths=dict(collections.Counter(runs)),maxSlowRun=max(runs,default=0))
def elapsed(w):return ms(w-a)
bytime={}
errors=[]
ledger=[]
for i,w in enumerate(will):
    limit=will[i+1]['start'] if i+1<len(will) else s['tick']
    gs=[r for r in gets if w['start']<=r['start']<=r['time']<limit]
    ds=[r for r in did if w['start']<=r['start']<limit]
    if len(gs)!=1 or len(ds)!=1:
        errors.append([i,len(gs),len(ds)]);continue
    g,d=gs[0],ds[0]
    stamp=byid.get(g['id'],{}).get('time')
    same=w['p']==d['p'] and w['m']==d['m']
    thread=w['thread']==d['thread']==g['thread']
    row=dict(index=i,will=elapsed(w['start']),did=elapsed(d['start']),get=elapsed(g['start']),ready=elapsed(g['time']),
        drawable=g['drawable'],getId=g['id'],shown=elapsed(stamp) if stamp else stamp,
        stable=same,sameThread=thread,hidden=w['hidden'])
    ledger.append(row)
    if stamp and stamp>=max(d['start'],g['time']) and thread and positive.count(stamp)==1:
        bytime[stamp]=(w,d,g,row)
assert len({r['getId'] for r in ledger})==len(ledger)
def phase(l,r):
    stamps=[x for x in allpos if l<=x<r]
    items=[bytime[x] for x in stamps if x in bytime]
    pairs=[(bytime[x][0],bytime[z][0]) for x,z in zip(stamps,stamps[1:]) if x in bytime and z in bytime]
    def changes(lo,hi):return sum(q['poses'][lo:hi]!=w['poses'][lo:hi] for q,w in pairs)
    return dict(seconds=r-l,shown=len(stamps),fps=len(stamps)/(r-l),**interval_stats(stamps),
      firstMs=ms(stamps[0]-l) if stamps else None,lastMs=ms(stamps[-1]-l) if stamps else None,
      joined=len(items),posePairs=len(pairs),ball=changes(0,16),root=changes(16,17),children=changes(17,None),
      camera=sum(q['p']!=w['p'] for q,w in pairs),hidden=sum(q[0]['hidden']for q in items),
      byBall={key:changes(i,i+1) for i,key in enumerate(s['keys65'])},
      willToShownMs=dist(x['shown']-x['will'] for *_,x in items),acquireMs=dist(x['ready']-x['get'] for *_,x in items),
      willToDidMs=dist(x['did']-x['will'] for *_,x in items),didToShownMs=dist(x['shown']-x['did'] for *_,x in items))
spans=dict(shot=(a,t),stroke=(a,c),roll=(c,t),steadyStroke=(a+.2,c),steadyRoll=(c+.2,t),tail=(t,t+7),rest=(t+1,t+7))
windows={n:phase(*lr) for n,lr in spans.items()}
def first(l,r,cond):
    return next((ms(x-l) for x in allpos if l<=x<r and x in bytime and cond(bytime[x][0])),None)
last=bytime.get(allpos[-1])
end=dict(firstWillMs=elapsed(will[0]['start']),firstDrawableMs=elapsed(gets[0]['start']),
         firstShownMs=elapsed(allpos[0]),firstChildChangeMs=first(a,c,lambda q:not q['hidden'] and q['poses'][17:]!=s['initial'][17:]),
         firstBallChangeAfterContactMs=first(c,t,lambda q:q['poses'][:16]!=s['initial'][:16]),
         firstFinalBallsAfterContactMs=first(c,t+7,lambda q:q['poses'][:16]==s['final'][:16]),
         lastAfterStopMs=ms(allpos[-1]-t),lastGetAfterStopMs=ms(gets[-1]['start']-t),
         lastGetHasFinalStamp=byid.get(gets[-1]['id'],{}).get('time')==allpos[-1],
         lastMatchesFinalNodes=bool(last and last[0]['poses']==s['final']),
         lastCameraModelMatches=bool(last and last[0]['m']==s['samples'][-1]['pose']),
         lastBallMismatch=[k for i,k in enumerate(s['keys65']) if not last or s['final'][i]!=last[0]['poses'][i]])
audit=dict(events=collections.Counter(e['event']for e in ev),positive=len(allpos),zero=sum(q['time']==0 for q in shown),
        missing=len(set(q['id']for q in gets)-set(byid)),duplicate=len(positive)-len(allpos),unmatched=errors,joined=len(bytime),
        threadMismatch=sum(not q['sameThread'] for q in ledger),poseUnstable=sum(not q['stable']for q in ledger),
        sizes=sorted(set((q['width'],q['height']) for q in gets)),zeroAtGetMs=[elapsed(q['start']) for q in gets if byid.get(q['id'],{}).get('time')==0])
cost={tag:dist(1e6*(e['end']-e['time' if tag=='get' else 'start']) for e in group)
      for tag,group in [('get',gets),('will',will),('did',did)]}
results=dict(pid=s['pid'],audit=audit,windows=windows,edge=end,probeUs=cost,conditions={k:list(set(x[k]for x in s['samples'])) for k in ('attached','active','thermal','level','charging','brightness','rate','lowPower')},
             setup={k:s[k]for k in ('lights','lightState','choice','native','size','maxRate','msaa','children','closeup')})
q=prev/'rack/device/A'
aa=read(q/'state.json')
assert read(q/'args.json')[:-2]+['-native66']==read(p/'args.json')
results['w65A']=dict(start=diff(aa['samples'][0],s['samples'][0]),finish=diff(aa['samples'][-1],s['samples'][-1]),
    solved=diff(aa['solved'],s['solved']),next=diff(aa['next'],s['next']),
    keysMatch=s['keys65']==aa['keys65'],sourceDiff=diff(*[read(Path((r/'run.txt').read_text().strip())/'evidence/before.json') for r in (box,prev/'rack')]))
results['sha256']={k:sha(p/k) for k in ['state.json','args.json','launch.json','block.json']}
for name,record in [('result',results),('ledger',ledger)]:
    (h/(name+'.json')).write_text(json.dumps(record,indent=1,allow_nan=False)+'\n')
print(audit,end,cost,results['w65A'],results['conditions'],results['setup'])
for name,row in windows.items():
    print(name,{k:v for k,v in row.items() if k not in ['byBall','slowRunLengths']})
