"""Read frozen observations. No equality tolerance and no physical reuse."""
import json, hashlib, sys
from pathlib import Path

if not __debug__:
    raise RuntimeError("Requires assertions")
path=Path(sys.argv[1])
digests={}
def read(filename):
    raw=(path/filename).read_bytes()
    digests[filename]=hashlib.sha256(raw).hexdigest()
    return json.loads(raw)
def one(xs):
    assert len(xs)==1,(len(xs),xs[:2])
    return xs[0]
def ms(t):
    return round(1000*t,4)
def diffs(x,y):
    return sorted(k for k in set(x)|set(y) if x.get(k)!=y.get(k))
def beforeErrors(x):
    errors=[]
    for k,v in x['flags'].items():
        expect=k in ('preview','feasible','free','displayMatch','previewMatch')
        if v!=expect: errors.append(k)
    for a,b in [('scene','committedSource'),('version','committed'),('epoch','committedEpoch'),
                ('height','committedHeight'),('nodes','committedNodes'),('detail','committedDetail'),
                ('assists','committedAssists'),('board','solutionBoard'),('intent','solutionIntent')]:
        if x.get(a)!=x.get(b):errors.append(a)
    if not x['nodes'] or len(x['nodes'])!=len(x['attached']) or not all(x['attached']):
        errors.append('attachment')
    if not x['canPlayResult']:errors.append('notSettled')
    return errors

s=read('summary.json')
idn=read('identity.json')
assert s['passedTests']==s['totalTestCount']==1 and s['failedTests']==s['skippedTests']==0
cleanup=read('task-install-cleanup.json')
assert len(cleanup)==2 and set(cleanup.values())=={0}
assert idn['selector'] in (path/'details.json').read_text()
assert idn['udid']==one(s['devicesAndConfigurations'])['device']['deviceId']
assert read('manifest.json')['snapshot_id']==idn['base']
trace=read('d24-4.json')
assert not trace['overflow']
rows=sorted(trace['rows'],key=lambda r:r['t'])
starts=[r for r in rows if r['name']=='pan' and r['a']==1]
ends=[r for r in rows if r['name']=='pan' and r['a']==3]
assert len(starts)==len(ends)==len(list(path.glob('d24-match-*.json')))==4
assert not any(r['name']=='pan' and r['a']==4 for r in rows)
out={}
for label,cam,begin,end in zip(['first-held','first-fast','third-held','third-fast'],[1,1,3,3],starts,ends):
    src=end['source']
    z=end['t']
    assert src==begin['source'] and z>begin['t']
    events=[r for r in rows if r['source'] in (0,src) and begin['t']<=r['t']<z+.93]
    def select(name):
        return [r for r in events if r['name']==name]
    def at(name,gen):
        return one([r for r in select(name) if r['a']==gen])
    def rel(row):
        return ms(row['t']-z)
    aims=select('aim')
    assert len(aims)>10 and all(r['c']==cam and r['b']==1 for r in aims)
    obs=one(select('observeRelease'))
    assert z<=obs['t']<=one([r for r in select('panEnd') if r['a']==3])['t']
    data=read('d24-match-'+str(int(obs['a']))+'.json')
    a,b=data['before'],data['after']
    assert a['scene']==b['scene']==src and z<=a['t']<=obs['t']<b['t']
    assert a['version']==obs['a'] and a['version']<b['version']
    assert b['committed']==b['version']
    prev,g=a.get('committed'),b['committed']
    inp=['board','intent','epoch','height','detail','assists','scene']
    sameInput=diffs({k:a.get(k) for k in inp},{k:b.get(k) for k in inp})
    old=data.get('oldPhysics',{})
    new=data['newPhysics']
    changed=diffs(old,new)
    for k in ('solutionSpeed','solutionTime'):
        if a.get(k)!=b.get(k): changed.append(k)
    if not data['samePlan']:changed.append('cameraPlan')
    commit=at('current',g)
    assert z<at('queued',g)['t']<=at('solved',g)['t']<=at('delivery',g)['t']<=commit['t']
    assert at('delivery',g)['b']==g
    def receipt(gen,nodes):
        if gen is None:return []
        origin=at('attached',gen)
        if origin['c'] not in nodes or origin['b']!=len(nodes):return []
        rec=[]
        for w in select('willNode'):
            if w['b']==gen and w['c']==origin['c'] and w['t']>=at('applied',gen)['t']:
                did=at('didNode',w['a'])
                if did['b']==gen and did['c']==origin['c']:
                    assert did['t']>=w['t']
                    rec.append((rel(w),rel(did)))
        return rec
    prior=[p for p in receipt(prev,a['nodes']) if p[1]<0]
    final=receipt(g,b['nodes'])
    assert final
    during={key:sum(r['t']<z for r in select(key)) for key in ('aim','queued','solved','delivery','current','trajectoryBegin','will')}
    assert min(during.values())>0
    spans=[]
    opened=None
    for row in events:
        if row['name']=='trajectoryBegin':
            assert opened is None
            opened=row['t']
        elif row['name']=='trajectoryEnd':
            assert opened is not None and opened<=row['t']
            spans.append((opened,row['t']))
            opened=None
    assert opened is None
    lastStart,lastEnd=one([(l,h) for l,h in spans if at('delivery',g)['t']<=l<=h<=commit['t']])
    dragTime=sum(h-l for l,h in spans if h<z)
    assert all(h<z or l>=z for l,h in spans)
    errors=beforeErrors(a)
    if not prior:errors.append('noPreviousReceipt')
    after=beforeErrors(b)
    if not old or not new:errors.append('missingPrediction')
    # These are sampling filters only. No assertion of mesh, pixel or full replay equivalence.
    comparable=not errors and not after and not sameInput and not changed
    out[label]=dict(during=during,lastAimBeforeReleaseMs=-rel(aims[-1]),
        dragTrajectoryMs=ms(dragTime),finalTrajectoryMs=ms(lastEnd-lastStart),
        totalTrajectoryCalls=len(spans),allTrajectoryMs=ms(sum(h-l for l,h in spans)),
        generations=[prev,a['version'],g],preconditions=errors,finalStateIssues=after,
        inputChangesAcrossRelease=sameInput,previousShotDifferences=diffs(a.get('solutionIntent',{}),a['intent']),
        oldAndNewBallOrderEqual=a.get('ballOrder')==b.get('ballOrder'),changedPredictionFields=changed,
        oldAndNewNodes=[len(a['nodes']),len(b['nodes'])],sameNodeIDs=a['nodes']==b['nodes'],
        priorFrames=len(prior),priorLastDidMs=prior[-1][1] if prior else None,
        predictionCounts=dict(points=len(new['cue']),events=len(new['events']),final=len(new['final'])),
        appliedMs=rel(commit),firstNewDidMs=final[0][1],renderComparisonCandidate=comparable,
        strictIncludingOrder=comparable and a.get('ballOrder')==b.get('ballOrder'))
print(json.dumps(dict(run=str(path),base=idn['base'],hashes=digests,events=len(rows),gestures=out),indent=2))
