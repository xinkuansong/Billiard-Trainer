"""Recheck the four recorded pairs offline, including the cases hostile to stale reuse."""
from pathlib import Path
import json, struct, math, hashlib
if not __debug__:
    raise RuntimeError('Requires assertions')
root=Path(__file__).resolve().parent
results=json.loads((root/'results.json').read_text())
def read(key,folder):
    raw=(folder/key).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==results['hashes'][key]
    return json.loads(raw)
def point(values):
    return [struct.unpack('<f',struct.pack('<I',x))[0] for x in values]
def distances(a,b):
    return math.dist(point(a),point(b))
def only(xs):
    assert len(xs)==1,len(xs)
    return xs[0]
def changed(a,b):
    return [i for i,(old,new) in enumerate(zip(a,b)) if old!=new]

metrics={}
for k,r in results['gestures'].items():
    g=r['generations'][1]
    sample=read(f'd24-match-{g}.json',root/'fixtures')
    a,b=sample['before'],sample['after']
    old,new=sample['oldPhysics'],sample['newPhysics']
    assert a['board']==b['board']==b['solutionBoard'] and a['intent']==b['intent']==b['solutionIntent']
    assert sorted(a['ballOrder'])==sorted(b['ballOrder'])
    assert not r['finalStateIssues']
    info=dict(order=[a['ballOrder'],b['ballOrder']],potted=[old['potted'],new['potted']],
              oldAim=a['solutionIntent']['freeAim'],requested=a['intent']['freeAim'],
              newPocketEvents=[e['subjects'] for e in new['events'] if e['subjects'][0]=='pocket'])
    if k.endswith('-fast'):
        assert a['flags']['hasWork'] and a['flags']['computing'] and not a['flags']['displayMatch']
        assert a['version']!=a['committed'] and info['oldAim']!=info['requested']
        assert old['potted']==[] and new['potted']==['_2']
        assert info['newPocketEvents']==[['pocket','_2','pocket_3']]
        assert not r['renderComparisonCandidate']
    else:
        assert not r['preconditions'] and r['priorFrames']>0
        assert a['intent']==a['solutionIntent'] and a['board']==a['solutionBoard']
        assert len(old['cue'])==len(new['cue'])
        info.update(cueCount=len(new['cue']),cueChangedIndices=changed(old['cue'],new['cue']),
            maxCueDelta=max(distances(v,w) for v,w in zip(old['cue'],new['cue'])),
            maxFinalDelta=max(distances(v,new['final'][ball]) for ball,v in old['final'].items()),
            changedEvents=[(x['subjects'],y['subjects']) for x,y in zip(old['events'],new['events']) if x!=y])
        if k=='first-held':
            assert old!=new and info['cueChangedIndices'] and not r['renderComparisonCandidate']
        else:
            assert old==new and r['renderComparisonCandidate'] and not r['strictIncludingOrder']
    metrics[k]=info
print(json.dumps(metrics,indent=2))
