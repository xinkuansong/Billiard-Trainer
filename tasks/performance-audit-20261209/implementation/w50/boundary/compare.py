"""One matched release. Use the original failure's input and matrix bits as independent references."""
from pathlib import Path
import sys,json,hashlib
home=Path(sys.argv[1])
read=lambda f:json.loads(f.read_bytes())
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
run=Path((home/'run.txt').read_text().strip())
ev=run/'evidence'
original=home.parent/'probe/state.json'
assert sha(original)==read(Path(__file__).resolve().parent.parent/'summary.json')['rawSHA']
failed=read(original)['samples'][1]
refs={'start':failed['before'],'first':failed['changes'][0]['pose'],'second':failed['changes'][1]['pose'],'held':failed['held']}
def pose(matrix):
    return next((k for k,v in refs.items() if v==matrix),'other')
out={'run':run.name,'input':sha(original),'kit':read(home/'summary.json'),'probe':sha(ev/'measurement.patch'),'build':sha(home/'build.log')}
assert out['probe']==read(run/'run.json')['evidence_sha256']['measurement.patch']
traces={}
for mode in ('native','direct'):
    path=home/mode/'state.json'
    d=read(path)
    assert d['pid']==read(home/mode/'launch.json')['result']['process']['processIdentifier'] and d[mode] and d['status']=='done'
    steps=d['steps']
    before=next(t for t in steps if t['name']=='held')
    start=before['time']
    after=[s for s in steps if s['time']>=start]
    def rel(t):return round(1000*(t-start),3)
    changed=[{'name':i['name'],'t':rel(i['time']),'pose':pose(i['model'])} for i,j in zip(after[1:],after) if i['model']!=j['model']]
    labeled={i['name']:i for i in steps}
    traces[mode]=labeled
    seq=[(i['name'],pose(i['model']),rel(i['time'])) for i in after]
    frames=d['rendered']
    assert all(f['native']==d['native'] for f in frames)
    counts={}
    for f in frames:
        k=pose(f['model'])
        counts[k]=counts.get(k,0)+1
    data=dict(pid=d['pid'],raw=sha(path),solvedCurrent=d.get('solvedCurrent'),finalState=d.get('finalState'),
        matchesInput=[labeled[name]['aim']==failed['changes'][n]['aim'] for n,name in enumerate(('first','second'))],
        originalPoses={name:pose(labeled[name]['model']) for name in ('initial','first','second','held','releaseReturned','settled')},
        sameAimAfterRelease=all(i['aim']==failed['changes'][1]['aim'] for i in after),
        postReleaseChanges=changed,writeSequence=seq,renderedModelCounts=counts,
        renderedOtherThanHeld=[(rel(f['t']),pose(f['model'])) for f in frames if f['model']!=before['model']])
    out[mode]=data
    if mode=='direct':
        checks={k:d.get(k) for k in ('nativeDuringHold','detachedWhileHeld','reattachedWhileHeld','resumed')}
        marks=d['marks']
        expected=['hold','to2D','to3D','resume','discard','newRender']
        out['inFlight']={'checks':checks,'events':list(sorted(marks,key=marks.get)),'orderVerified':set(marks)==set(expected) and sorted(marks,key=marks.get)==expected,
                         'timeout':'timeout' in marks,'oldReachedEncoder':'staleEntered' in marks}
out['crossPath']={k:traces['native'][k]['model']==traces['direct'][k]['model'] for k in ('initial','first','second','held','releaseReturned','settled')}
print(json.dumps(out,indent=1))
