"""Offline upper bound on exact same-camera reuse in the two archived W24 gestures."""
from pathlib import Path
import hashlib, json
from collections import Counter

if not __debug__:
    raise RuntimeError("Assertions required")
base=Path(__file__).resolve().parents[3]/'output/performance-daily-wave24-20261212'
analysis=json.loads((base/'analysis.json').read_text())
raw=Path(analysis['path']).read_bytes()
assert hashlib.sha256(raw).hexdigest()==analysis['sha256']=='dc1bb8ebb112d890f675a022758c0d0ee93c4f1f4fbb74a04b8c007299f7f3bf'
rows=sorted(json.loads(raw)['rows'],key=lambda x:x['t'])
starts=[r for r in rows if r['name']=='pan' and r['a']==1]
ends=[r for r in rows if r['name']=='pan' and r['a']==3]
assert len(starts)==len(ends)==2
output=dict(path=analysis['path'],sha=analysis['sha256'],gestures={})


def summarize(seq):
    assert len(seq)>1 and all(len(r['pose'])==16 for r in seq)
    poses=[tuple(r['pose']) for r in seq]
    positions=[p[12:15] for p in poses]
    assert all(b['t']>a['t'] for a,b in zip(seq,seq[1:]))
    def identical(values):
        return sum(a==b for a,b in zip(values,values[1:]))
    return dict(frames=len(seq),transitions=len(seq)-1,distinct=len(set(poses)),
        repeatsAnyPrior=len(poses)-len(set(poses)),sameAsPrevious=identical(poses),
        samePosition=identical(positions),elapsedMs=(seq[-1]['t']-seq[0]['t'])*1000)


for key,first,last in zip(['1','3'],starts,ends):
    source=first['source']
    prev=analysis['gestures'][key]
    assert source==last['source']==prev['source']
    selected=[r for r in rows if r['source']==source and first['t']<=r['t']<=last['t']+.85]
    aims=[r for r in selected if r['name']=='aim' and r['t']<=last['t']]
    assert len(aims)==prev['aims'] and all(r['c']==int(key) for r in aims)
    end=[r for r in selected if r['name']=='aimEnd' and r['t']<=last['t']]
    assert len(end)==len(aims)
    ws=[r for r in selected if r['name']=='will']
    assert len(set(w['a'] for w in ws))==len(ws)
    valid=Counter(r['a'] for r in rows if r['source']==source and r['name']=='did')
    assert all(valid[w['a']]==1 for w in ws)
    # Separate the final solve/update from potentially idle time. Neither end event proves display.
    release=last['t']
    trailing=[r for r in rows if release<r['t']<=release+.85 and r['source'] in (0,source)]
    def events(name):
        return [r for r in trailing if r['name']==name]
    def offset(row):
        return (row['t']-release)*1000
    stamp={name:[offset(r) for r in events(name)] for name in (
        'trajectoryEnd','applied','geometryEnd','updateUIViewEnd','display','will','did','tickEnd')}
    assert len(stamp['applied'])==len(stamp['trajectoryEnd'])==1
    lastUpdate=max(max(stamp[n]) for n in ('applied','trajectoryEnd','geometryEnd','updateUIViewEnd'))
    stamp.update(afterFinalCallback=sum(t>stamp['applied'][0] for t in stamp['will']),
                 afterLastUpdate=sum(t>lastUpdate for t in stamp['will']),
                 within500ms=sum(t<=500 for t in stamp['will']))
    output['gestures'][key]=dict(aims=len(aims),tailMs=stamp,
        active=summarize([w for w in ws if aims[0]['t']<=w['t']<=end[-1]['t']]),
        afterRelease=summarize([w for w in ws if w['t']>last['t']]))
print(json.dumps(output,indent=2))
