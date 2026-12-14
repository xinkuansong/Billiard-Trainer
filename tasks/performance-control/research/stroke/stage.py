"""Read W66's actual pre-impact transforms and sample geometry on the same shot."""
from pathlib import Path
import json
import statistics
import sys
import numpy as np
here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent))
from fixed_light import native, read, matrix, digest, archive
sys.path.insert(0, str(archive))
from w65 import rebuild, estimate

if not __debug__:
    raise RuntimeError('Assertions required')
assert digest(native/'block.json') == '52ce36245788dd80284e5e0cd06d247cd0b85cac3b8fb7b7399f6196fb3110e3'
assert digest(native/'state.json') == '7956f4a835972a9a35be54dd86c1003430606b5fe84aeb4d0b3715cd55c40a85'
s,d = map(read,[native/'state.json', native/'block.json'])
a,c,t = [v['t'] for v in d['inputs'] if v['action'] in ('strike','contact','stop')]
w = sorted([e for e in d['events'] if e['event']=='will'],key=lambda e:e['start'])
keys = s['keys65']
vfov = float(np.array([s['solved']['fov']],dtype='<u8').view('<f8')[0])
stroke = [e for e in w if a<=e['start']<c]
ref = stroke[0]['p']
poses = stroke[0]['poses']
assert len(stroke)==43 and len(poses)==18 and s['size']==[1640,2360]
assert all(e['p']==ref and e['poses'][:17]==poses[:17] and not e['hidden'] for e in stroke)
assert len(set(tuple(e['poses'][17]) for e in stroke))==35
assert keys==sorted(['_'+str(i) for i in range(1,16)]+['cueBall'])


def frame(e):
    return {'keys65':keys,'worldXYZ':dict(zip(keys,matrix(e['poses'][:16])[:,:3,3])),
            'willPresentationBits':e['p'],'size':s['size']}


def coverage(stride):
    records = []
    for sec in [-.60,0,.10,.25,.50,.75,1,1.50,1.75,2,2.50,3,4,5.50]:
        i = min(range(len(w)),key=lambda i:abs(w[i]['start']-(c+sec)))
        assert all(r['p']==ref for r in w[i-3:i+5])
        dt = statistics.median([w[j+1]['start']-w[j]['start'] for j in range(i-3,i+4)])
        current = frame(w[i])
        q = estimate(current,rebuild(current),vfov,stride)
        f = q['full']
        pct = lambda n:round(100*n/q['gridSamples'],4)
        records.append(dict(timeFromImpactS=round(w[i]['start']-c,4),willIndex=i,
                medianOfSevenWillIntervalsMs=round(1000*dt,4),cueHidden=w[i]['hidden'],
                screenBedPct=pct(q['bedBeforeBalls']),ballsOverBedPct=pct(q['bedBeforeBalls']-f['bedAfterBalls']),
                clear64Pct=pct(f['clear64']),check64Pct=pct(f['check64']),far8Pct=pct(f['far8'])))
    return records


if __name__ == '__main__':
    print(json.dumps(dict(willBeforeImpact=len(stroke),cueChildPoses=35,
         lockedCameraAndBalls=True,verticalDegrees=vfov,stride4=coverage(4),stride8=coverage(8)),indent=2))
