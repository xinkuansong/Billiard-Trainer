"""Preserve measured and untimed image differences from the interrupted run before releasing scratch."""
from pathlib import Path
import hashlib,json,numpy as np
base=Path(__file__).resolve().parent
e=Path('output/local-test-runs/b5771b509b374ba7951de48462c2c7ca/evidence')
work=e.parent/'work'
out={}
for p in ['base','turn','low','fp']:
    def pixels(k):
        data=(work/(p+'-'+k+'.rgba')).read_bytes()
        h=hashlib.sha256(data).hexdigest()
        if p!='fp':assert h==json.loads((e/(p+'-time.json')).read_bytes())['images'][k]
        a=np.frombuffer(data,'<f2').reshape(1640,2360,4).astype('f')
        assert np.isfinite(a).all()
        return a,h
    w,hs=pixels('W');out[p]=dict(W=hs)
    for k in ['P2','P','F','J','H','L','B']:
        a,h=pixels(k)
        assert np.array_equal(a[:,:,3],w[:,:,3])
        d=abs(w-a).max(2)
        out[p][k]=dict(hash=h,changed=int((d>0).sum()),peak=float(d.max()),mean=float(d.mean()))
    assert out[p]['P']==out[p]['P2'] and out[p]['B']==out[p]['H']
(base/'interrupted.json').write_text(json.dumps(out,indent=1))
