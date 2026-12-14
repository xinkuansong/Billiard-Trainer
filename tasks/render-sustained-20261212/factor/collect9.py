"""Extract the two completed scenes before the failed workspace is released."""
from pathlib import Path
import hashlib,json,numpy as np
home=Path(__file__).resolve().parent
root=Path("output/local-test-runs/7b0f0f6c853746a0a2f7497fce5b0684")
ev=root/'evidence'
def read(p):return json.loads(p.read_bytes())
def image(f,h=None):
    b=f.read_bytes()
    if h:assert hashlib.sha256(b).hexdigest()==h
    x=np.frombuffer(b,'<f2').reshape(1640,2360,4).astype('f')
    assert np.isfinite(x).all()
    return x
out={}
for pose in ['base','turn']:
    hashes=read(ev/(pose+'-time.json'))['images']
    def get(k):return image(root/'work'/(pose+'-'+k+'.rgba'),hashes[k])
    row=out[pose]={}
    ref=get('W')
    for k,h in hashes.items():
        if k=='W':continue
        x=get(k)
        assert np.array_equal(x[:,:,3],ref[:,:,3])
        d=np.max(abs(x-ref),2)
        row[k]=dict(peak=float(d.max()),changed=int((d>0).sum()),over001=int((d>.001).sum()),mean=float(d.mean()))
d=abs(image(ev/'original-low-B.rgba')-image(ev/'drift-low-B.rgba')).max(2)
out['failure']=dict(peak=float(d.max()),changed=int((d>0).sum()),over001=int((d>.001).sum()))
(home/'initial.json').write_text(json.dumps(out,indent=1)+'\n')
