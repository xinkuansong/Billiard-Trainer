"""Can precomputation hide before a real shot? Only claim gaps in this app's observed queue."""
import json,sys,statistics as st
from pathlib import Path
if not __debug__:raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parents[1]/'render-sustained-20261212/rack20'))
from frames20 import frames,shots,blocks,t0,cmd
def ms(x):return round(1000*x,3)
def inspect():
    marks=sorted(v['t']for b in blocks for v in b['inputs']if v['action']in ('aim','stop','toThird'))
    out=[]
    for j,(a,c,z) in enumerate(shots):
        segment=[v for v in frames if a<=v['r']<c]
        floor=shots[j-1][2] if j else t0
        before=[v for v in frames if floor<=v['r']<a]
        assert segment and before
        ref=segment[0]
        def match(v):return v['pose']==ref['pose'] and v['slot']==ref['slot'] and v['slot'] is not None
        assert all(v['pose']==ref['pose'] for v in segment) and match(before[-1])
        unknown=sum(v['slot'] is None for v in segment)
        assert all(v['slot'] is None or match(v) for v in segment)
        start=before[-1]['r']
        for v in reversed(before):
            if not match(v):break
            start=v['r']
        last=max(v for v in marks+[floor] if v<a)
        earlier=[v for v in cmd if v['issued']<a]
        gap=a-max(v['issued']for v in earlier)
        remaining=[v for v in earlier if v['gpuEnd']>=a]
        latest=max(v['gpuEnd']for v in earlier)
        lag=a-latest
        window=a-max(start,last,latest)
        out.append(dict(shot=j+1,slots=len(ref['slot']),draws=len(segment),unknownSlots=unknown,
            lastMarkMS=ms(a-last),sameCameraAndKeysMS=ms(a-start),lastRequestMS=ms(gap),
            commandSlackMS=ms(lag),pending=len(remaining),availableAfterLastMS=ms(max(0,window)),
            preRequested=sum(v['stamp']<a for v in segment)))
    return dict(shots=out,observations={k:[v['shot'] for v in out if v['availableAfterLastMS']>=k]for k in [30,50,100,250,500,1000]},
          issueGaps={k:[v['shot'] for v in out if v['lastRequestMS']>=k]for k in [30,50,100,250,500,1000]})
if __name__=='__main__':print(json.dumps(inspect(),indent=1,allow_nan=False))
