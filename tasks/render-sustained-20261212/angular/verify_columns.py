"""Can also finish a captured validation run without another GPU pass."""
import hashlib,json,sys
from pathlib import Path
import numpy as np
cases=['base','low16','normal5','normal16','lift','soft','low16end','edge5','restore']
def verify(ev,work):
    out={}
    for pose in cases:
        images=json.loads((ev/(pose+'-validate.json')).read_bytes())['images']
        assert set(images)==set('MPC')
        row=out[pose]={}
        for k,digest in images.items():
            raw=(work/(pose+'-'+k+'.rgba')).read_bytes()
            assert hashlib.sha256(raw).hexdigest()==digest
            a=np.frombuffer(raw,'<f2').reshape(1640,2360,4).astype('f')
            assert np.isfinite(a).all()
            e,s,saved,alpha=a.transpose(2,0,1)
            assert e.min()>=0 and s.min()>=0
            ok=alpha==2
            t=row[k]=dict(full=int(ok.sum()),miss=int((saved<0).sum()),negative=int((alpha>2).sum()),
                affected=int(((saved>0)&ok).sum()),saved=int(saved[ok].astype('d').sum()))
            for name,x in [('E',e),('S',s)]:
                t[name]=dict(peak=float(x.max())*1e-5,over=int((x>10).sum()))
    assert out['base']==out['restore']
    assert json.loads((ev/'base-validate.json').read_bytes())['images']==json.loads((ev/'restore-validate.json').read_bytes())['images']
    (ev/'confirm.json').write_text(json.dumps(out,indent=1)+'\n')
if __name__=='__main__':
    p=Path('output/local-test-runs')/sys.argv[1]
    verify(p/'evidence',p/'work')
