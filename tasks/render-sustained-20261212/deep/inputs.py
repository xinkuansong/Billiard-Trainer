"""Validated, identical old data for independent tests. No live app resources."""
import hashlib, json, io
from pathlib import Path
import numpy as np
if not __debug__: raise RuntimeError("assertions required")
here=Path(__file__).resolve().parent
digests={}
for p in ['products/audit.json','architecture/scale_signal.json']:
    for k,h in json.loads((here.parent/p).read_bytes())['inputs'].items():
        assert digests.setdefault(k,h)==h
def buf(path):
    data=path.read_bytes()
    assert hashlib.sha256(data).hexdigest()==digests[str(path)]
    return data
def scenes():
    for name in ['single-low','single-near','edge-low','rack-overview','scatter-overview']:
        f=Path('output/render-lowdim-20261113/pixel-lowk-r3')/name
        truth=Path('output/render-activity-20261113/b3/benchmark-results')/name/'aa/reference-diagnostic.bin'
        raw=np.frombuffer(buf(f/'samples.bin'),'<f4').reshape(-1,12).astype(float)
        idx,bed=[np.load(io.BytesIO(buf(f/key)),allow_pickle=False) for key in ('pixel-indices.npy','bed-mask.npy')]
        balls=np.frombuffer(buf(f/'balls.bin'),'<f4').reshape(-1,4).astype(float)
        y=np.frombuffer(buf(truth),'<f4').reshape(-1,16).astype(float)
        assert len(raw)==len(idx)==len(bed)==len(y) and (np.diff(idx.astype(int))>0).all()
        yield name,raw,idx,bed,balls[balls[:,3]>0],y
def margin(p,balls):
    d=np.full(len(p),np.inf)
    for x,z,h,w in balls:
        top=h+.028575
        assert 0<top<2.19
        rad=.028575+top/(2.2-top)*(np.hypot(x,z)+3.0931346330254206)
        d=np.minimum(d,np.hypot(p[:,0]-x,p[:,2]-z)-rad)
    return d
