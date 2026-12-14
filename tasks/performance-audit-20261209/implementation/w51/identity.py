"""Content identities only. Resource cleanup remains a separate state record."""
import json,hashlib,sys,math,struct,statistics
from pathlib import Path
base=Path(__file__).resolve().parent
d=Path(sys.argv[1])
run=Path((d/'run.txt').read_text().strip())
read=lambda path:json.loads(path.read_bytes())
def digest(path):
    with path.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
before=read(run/'evidence/before.json')
r=read(base/'result.json')
a=read(base/'gesture.json')
g=d/'gesture'
assert all(read(g/'summary.json')[k]==v for k,v in {'passedTests':1,'failedTests':0,'skippedTests':0}.items())
profiles=[k for k in read(base.parent/'w50/identity.json')['sources']]
source={k:{'before':before[k]['sha256'],'now':digest(Path(k))}for k in profiles}
common=[(s['firstShown'][str(i)],t['firstShown'][str(i)]) for p,s,t in zip(r['pairs'],r['native']['samples'],r['direct']['samples']) for i in p['sameIndices']]
def direction(k):
    x,_,z=struct.unpack('<fff',struct.pack('<III',*read(g/(k+'.json'))['after']['aim']))
    return math.degrees(math.atan2(z,x))
switch=d/'switch/handoff'
eq={k:digest(switch/('encoded'+k+'.png'))==digest(switch/('submitted'+k+'.png')) for k in ['2D','3D']}
assert all(eq.values())
paths=['summary.json','delta.json','build.log','switch/summary.json','switch/delta.json','switch/handoff/state.json','gesture/summary.json','gesture/tests.json','gesture/device.log','gesture/CuePhys.uuid','gesture/CuePhysUITests-Runner.uuid']
for k in ('native','direct'):
    paths.extend([k+'/state.json',k+'/display.json',k+'/args.json','gesture/'+k+'.json'])
    paths.extend(str(f.relative_to(d)) for f in sorted((d/k).glob('*.xml')))
paths.extend(str(f.relative_to(d)) for f in sorted(switch.glob('*.png')))
assert digest(base/'measurement.patch')==read(run/'run.json')['evidence_sha256']['measurement.patch']
result={'run':run.name,'prior':digest(base.parent/'w50/integration.patch'),'production':source,
        'patches':{p.name:digest(p) for p in sorted(base.glob('*.patch'))},'raw':{p:digest(d/p)for p in paths},
        'sameScreenshot':eq,'differentGesturesAngleDegrees':abs(direction('native')-direction('direct')),
        'continuousMatched':dict(count=len(common),earlier=sum(y<x for x,y in common),
            native=statistics.median(x for x,y in common),direct=statistics.median(y for x,y in common),
            earlierBy=statistics.median(x-y for x,y in common))}
print(json.dumps(result,indent=1))
