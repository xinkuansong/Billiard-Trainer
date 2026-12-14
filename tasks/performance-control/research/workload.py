"""W64 phase distribution, from original driver timestamps only. No energy inference."""
from pathlib import Path
import json
r=Path('output/performance-daily-wave63-20261214/rack/device/hands/complete')
g=json.load(open('tasks/performance-audit-20261209/implementation/w63/game.json'))
s=json.loads((r/'status.json').read_bytes()); t=s['samples'][0]['t']
p=[json.loads((r/'raw'/f'block-{j}.json').read_bytes())for j in range(0,271,5)]
inputs=sorted([e for b in p for e in b['inputs']],key=lambda x:x['t'])
ev=sorted([e for b in p for e in b['events']],key=lambda x:x['id'])
import hashlib
if not __debug__: raise RuntimeError("Assertions required")
for path,sig in g['sha256'].items():
    assert hashlib.sha256((r/path).read_bytes()).hexdigest()==sig
assert len(g['sha256'])==56
marks=[q for q in inputs if q['action'] in ['strike','contact','stop']]
shots=[]
for n in range(13):
    triple=marks[3*n:3*n+3]
    assert [q['action'] for q in triple]==['strike','contact','stop']
    a,c,z=[q['t'] for q in triple]
    assert t<a<c<z<=s['tick']
    assert all(abs(x-y)<.0001 for x,y in zip([a-t,c-t,z-t],g['shots'][n]['times']))
    shots.append((a,c,z))
stages=['before','stroke','roll','outside','after']
def at(x):
    if x<t:return 'before'
    if x>=s['tick']:return 'after'
    for a,c,z in shots:
        if a<=x<c:return 'stroke'
        if c<=x<z:return 'roll'
    return 'outside'
edges=sorted([t,s['tick']]+[q['t']for q in marks])
duration={k:sum(b-a for a,b in zip(edges,edges[1:])if at((a+b)/2)==k)for k in stages}
by={k:[]for k in stages}
cmd=[q for q in ev if q['event']=='gpu53']
assert len(cmd)==9388
def merge(rows):
    spans=[]
    for a,b in sorted(rows):
        if spans and spans[-1][1]>=a:spans[-1][1]=max(b,spans[-1][1])
        else:spans.append([a,b])
    return spans
def span(rows):return sum(b-a for a,b in merge(rows))
for u,v in merge([(q['gpuStart'],q['gpuEnd'])for q in cmd]):
    for a,b in zip(edges,edges[1:]):
        x,y=max(u,a),min(v,b)
        if x<y:by[at(x)].append((x,y))
shown=[q for q in ev if q['event']=='shown' and q['time']>0]
ids={q['id']:q['time'] for q in shown}
positive=[q for q in ev if q['event']=='get' and q['id']in ids]
lookup={q['drawable']:q for q in cmd}
assert len(positive)==len(ids)==len(shown) and len(lookup)==len(cmd)
out=dict(seconds=g['duration'],sampleSHA=g['sha256']['status.json'],phases={})
for k in stages:
    wall=duration[k]
    if wall<=0:continue
    active=span(by[k])
    group=[lookup[q['drawable']]for q in positive if at(ids[q['id']])==k]
    out['phases'][k]=dict(seconds=wall,display=len(group),commandsIssued=sum(at(q['issued'])==k for q in cmd),
        span=active,issuedPhase={j:sum(at(q['issued'])==j for q in group) for j in stages},
        delayedOver100ms=sum(q['entered']-q['issued']>.1 for q in group),
        delayedOver1s=sum(q['entered']-q['issued']>1 for q in group))
assert sum(v['display'] for v in out['phases'].values())==len(shown)
assert sum(v['display']for k,v in out['phases'].items()if k!='outside')==3981
assert abs(sum(v['seconds']for v in out['phases'].values())-g['duration'])<1.e-6
# Only elapsed phase windows. No simulated playing style, no selected sub-intervals.
out['unionSeconds']=sum(v['span']for v in out['phases'].values())
out['aimSpan']=[min(q['t']-t for q in inputs if q['action']=='aim'),max(q['t']-t for q in inputs if q['action']=='aim')]
out['perShot']=[dict(number=i+1,balls=g['shots'][i]['balls'],stroke=c-a,roll=z-c,
    toNext=shots[i+1][0]-z if i<12 else None) for i,(a,c,z)in enumerate(shots)]
if __name__=='__main__':print(json.dumps(out,indent=2))
