"""For the real input series, join each consecutive confirmed pair using W52 surface and command tests."""
import sys,bisect
from pathlib import Path
h=Path(__file__).resolve().parent
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import *
import check
d=Path(sys.argv[1]).resolve()
class Gesture(Trace):
    def points(self):
        s=self.e['samples'][0]
        assert len(self.e['samples'])==1 and self.e['status']=='gesture'
        pairs=self.frames(1)
        for prev,f in zip(pairs,pairs[1:]):
            if f['idx']!=prev['idx']+1 or f['swapTime']>s['release']:continue
            b=self.stamp(prev['swapTime'])
            t=self.stamp(f['swapTime'])
            v=self.v[bisect.bisect_right(self.v,b)]
            z=self.swaps[t,f['surface']]
            u=self.queues[val(z,'swap-id')]
            yield f,s,z,t,u,v,b,'long' if t-b>25000000 else 'regular'
q=Gesture(d.parent,d.parent,d.name,trial=True)
# count roots only over the gesture. All frame-level matching is identical to W52.
code=(h.parent/'w52/check.py').read_text().split("if __name__")[0]
assert code.count("s['inputs'][2]['planned']")==2
code=code.replace("s['inputs'][2]['planned']+.45","s['release']").replace("s['inputs'][2]['planned']","s['inputs'][0]['sent']")
exec(code)
a=analyze(q)
f=q.d['frames']
print('PID',q.n,'found',len(f),'confirmed',len(q.frames(1)),'intervals',len(a),'long',[(r['idx'],r['kind'])for r in a if r['kind']=='long'])
requests=group(q.rows('ca-client-present-request'),'cmdbuffer-id')
for prev,s,z,t,u,v,b,kind in q.points():
    r=next(k for k in a if k['idx']==prev['idx'])
    def at(k):return round((k-v)/1e6,5)if k is not None else None
    idx=prev['idx']
    item=next(e for e in q.e['frames']if e['event']=='gpu53'and e['drawable']==prev['drawable'])
    req=[x for x in requests[r['table']] if val(x,'surface-id')==r['surface']]
    assert len(req)==1
    r.update(prev=at(b),will=at(q.stamp(prev['will'])),appEnd=at(q.stamp(item['gpuEnd'])),commit=at(q.stamp(prev['commit'])),
        presentRequest=at(q.stamp(prev['req'])),minDuration=fmt(req[0],'minimal-duration'),atTime=fmt(req[0],'at-time'),delay=fmt(z,'delay'),
        minQuanta=fmt(z,'min-quanta'),ready=at(q.stamp(prev['ready'])),swapID=val(z,'swap-id'),vsync=v,
        getNext2=at(q.stamp(f[idx+1]['ready'])) if idx+1<len(f)and f[idx+1].get('ready') else None)
    if kind=='long':print('long',str(r)[:1320])
(d/'deadlines.json').write_text(json.dumps(dict(hashes=q.files,rows=a),indent=1))
