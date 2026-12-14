"""Additional read-only edge diagnostics, keeping all W74 failures and both references."""
from ledger import *
import struct,itertools,math
root=h.parents[3]/'output'
here=root/'performance-daily-wave74-20261214'
ledger=read(here/'ledger.json')
p=here/'device/direct'
s=read(p/'state.json')
assert all(hashlib.sha256((p/k).read_bytes()).hexdigest()==v for k,v in ledger['sources'].items())
z=s['steps'];start=z[0]['arrival'];up=s['lift'];frames=ledger['frames']
cut=frames[0]['will']+.3
w=[f for f in frames if cut<=f['will'] and start<=f['display']<up]
events=read(p/'block.json')['events']
gets=[e for e in events if e['event']=='get']
def overlap(u,v,a,b):return max(0,min(v,b)-max(u,a))
def elapsed(t):return ms(t-start)
def brief(u,v):
    spans=[t for t in s['intervals74']if u<=t['start']<=t['end']<=v]
    group=lambda label:[t for t in spans if t['name']==label]
    sights=group('sight')
    assert all(x['end']<=y['start'] for x,y in zip(sights,sights[1:]))
    return dict(ms=ms(v-u),sight=len(sights),segments=len(group('segment')),
        sightMs=ms(sum(t['end']-t['start']for t in sights)),getMs=ms(sum(overlap(u,v,t['start'],t['time'])for t in gets)),
        cameraMs=ms(sum(t['end']-t['start']for t in group('poseWriteThroughCommit'))))
moves={x['index']:brief(x['begin'],x['end']) for x in z if x['begin']>=cut}
stats={k:metrics(x[k]for x in moves.values())for k in next(iter(moves.values()))}
sights=sum(x['sightMs']for x in moves.values());total=sum(x['ms']for x in moves.values())
post=[e for e in frames if up<=e['display']<up+.280]
last=s['results71'][-1]
lag=lambda f:ms(f['display']-up)
def pair(tag):
    ref=root/'performance-daily-wave71-20261214/device'/tag
    a=read(ref/'state.json');b=s
    x,y=[v['next']for v in [a,b]]
    def vec(v):return [struct.unpack('f',struct.pack('I',i))[0] for i in v]
    time=lambda t:vec([int(t)])[0]
    de={i+1:[l,r]for i,(l,r)in enumerate(itertools.zip_longest(x['events'],y['events']))if l!=r}
    shifts={k:math.dist(vec(x['final'][k]),vec(y['final'][k]))for k in diff(x['final'],y['final'])}
    return dict(finalShiftMeters=shifts,seconds=time(y['time'])-time(x['time']),
            events=de,kindsAt=[i for i,(l,r) in de.items()if not l or not r or l[1]!=r[1]],
            oldEnd=ms(next(e['receipt']['t']for e in read(ref/'ledger71.json')['rows']if e['n']==79)-a['lift']),
            initialLevel=a['samples'][1]['level'],mergedControls=[[k for k in diff(x,y)if k not in ('t','nodes','level')]for x,y in zip(a['samples'],b['samples'])],
            nodes=[diff(x['nodes'],y['nodes'])for x,y in zip(a['samples'],b['samples'])],
            nodePositions=[[k for k in x['nodes']if x['nodes'][k][12:15]!=y['nodes'][k][12:15]]for x,y in zip(a['samples'],b['samples'])])
fresh=[e for e in frames if e.get('new')]
output=dict(firstWill=elapsed(frames[0]['will']),firstPositive=elapsed(fresh[0]['display']),firstDirection=fresh[0]['direction'],
    neverShown=sorted(set(range(1,80))-{x['direction']for x in fresh}),zeroIDs=[e['id']for e in frames if not e['display']],
    firstMoves=[ms(x['end']-x['begin'])for x in z[:3]],steady=stats,moves=moves,totalMs=total,sightMs=sights,sightFraction=sights/total,
    steadyDepth=metrics(f['depth']for f in w),steadyWillToShow=metrics(ms(f['display']-f['will'])for f in w),
    latestCompleted=sum(max(e['index']for e in z if e['end']<=u['will'])==u['direction']for u in w),
    simultaneous=sum(bool(f['writingAtWill']) for f in w),zeroAfterLift=sum(not f['display']and f['will']>=up for f in frames),
    postGaps=[[u['id'],v['id'],lag(u),lag(v),ms(v['display']-u['display']),u.get('direction'),v.get('direction')]for u,v in zip(post,post[1:])if v['display']-u['display']>.020],
    lastDisplay=lag(frames[-1]),lastScheduledMinusLift=ms(z[-1]['planned']-up),lastInputEndMinusLift=ms(z[-1]['end']-up),
    finalRequest=last['g'],adoptedDifference=[k for k in last.keys()&s['next'].keys()-{'free'} if last[k]!=s['next'][k]],
    refs={tag:pair(tag)for tag in ('B1','B2')})
print(json.dumps(output,indent=1,sort_keys=True,allow_nan=False))
