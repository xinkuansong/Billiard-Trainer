"""Trace wall time only. Distinct frozen runs are never pooled as a performance pair."""
import json,hashlib,math,statistics
from pathlib import Path
if not __debug__:
    raise RuntimeError('Requires assertions')
here=Path(__file__).resolve().parent
def only(xs):
    assert len(xs)==1,len(xs)
    return xs[0]
def ms(t):
    return round(1000*t,4)

def read(file,capture):
    proof=json.loads(file.read_text())
    path=Path(proof['run'])
    raw=(path/capture).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==proof.get('hashes',proof.get('sha'))[capture]
    data=json.loads(raw)
    assert not data['overflow']
    rows=sorted(data['rows'],key=lambda r:r['t'])
    begin=[r for r in rows if r['name']=='pan' and r['a']==1]
    end=[r for r in rows if r['name']=='pan' and r['a']==3]
    assert len(begin)==len(end)==len(proof['gestures'])
    result=[]
    for lo,hi in zip(begin,end):
        zero=lo['t']
        src=lo['source']
        assert src==hi['source']
        sample=[r for r in rows if zero<=r['t']<hi['t'] and r['source'] in (0,src)]
        def pick(k):return [r for r in sample if r['name']==k]
        def intervals(name):
            spans=[]
            openAt=None
            for r in sample:
                if r['name']==name+'Begin':
                    assert openAt is None
                    openAt=r['t']
                elif r['name']==name+'End':
                    assert openAt is not None
                    spans.append((openAt,r['t']))
                    openAt=None
            assert openAt is None
            return spans
        w=pick('will')[0]
        d=only([r for r in pick('did') if r['a']==w['a'] and r['source']==src])
        assert w['source']==src and d['t']>w['t']
        # Compare enclosing times, not evenly spaced samples or CPU time.
        observed=[]
        for name in ('p01Input','trajectory','updateUIView','geometry'):
            for x,y in intervals(name):
                overlap=max(0,min(d['t'],y)-max(w['t'],x))
                observed.append(dict(action=name,start=ms(x-zero),end=ms(y-zero),
                        elapsed=ms(y-x),overlap=ms(overlap),endMinusDid=ms(y-d['t'])))
        top=max(observed,key=lambda i:i['overlap'])
        times=sorted(ms(y-x) for x,y in intervals('trajectory'))
        result.append(dict(camera=pick('aim')[0]['c'],firstWill=ms(w['t']-zero),firstDid=ms(d['t']-zero),
              firstDraw=ms(d['t']-w['t']),largestOverlap=top if top['overlap'] else None,
              trajectoryCount=len(times),median=round(statistics.median(times),4),
              p95=times[math.ceil(.95*len(times))-1],peak=times[-1],aboveOneMs=sum(x>1 for x in times)))
    return dict(path=str(path),snapshot=proof.get('snapshot',proof.get('base')),gestures=result)

prior=here.parent/'tail'
print(json.dumps({'original':read(prior/'frames.json','d24-2.json'),
                  'earlyIdle':read(prior/'trial.json','d24-2.json'),
                  'observeOnly':read(here/'results.json','d24-4.json')},indent=2))
