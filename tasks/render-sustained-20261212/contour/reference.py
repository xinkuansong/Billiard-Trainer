"""Independently reconstruct archived W images from the two saved J renderings."""
from pathlib import Path
import json,hashlib
import numpy as np

root=Path('output/local-test-runs')
def sha(b):return hashlib.sha256(b).hexdigest()
def checked(run,name):
    r=root/run
    raw=(r/'evidence'/name).read_bytes()
    assert sha(raw)==json.loads((r/'run.json').read_bytes())['evidence_sha256'][name]
    return raw

def compare():
    reference='b1f5d3089bfc4d63b45f891785206473'
    orig='8243e7922fa146b49766ebb7c5f5c5dc'
    delta=np.frombuffer(checked(orig,'W30-yaw-3.delta'),'<u4').reshape(-1,3)
    frame=json.loads(checked(reference,'W30-yaw.json'))['frames'][3]
    assert sha(delta.tobytes())==frame['delta']
    def reconstruct(raw):
        image=np.frombuffer(raw,'<u4').copy()
        assert np.array_equal(image[delta[:,0]],delta[:,2])
        image[delta[:,0]]=delta[:,1]
        return image
    j=checked('99ef683f76944078b4fb03e2121930be','yaw-check-3.bgra')
    assert sha(j)==frame['b']
    a=reconstruct(j)
    assert sha(a.tobytes())==frame['a']
    b=reconstruct(checked('52864786388644fd86d49c5c2bb00a6f','mismatch.bgra'))
    ids=np.flatnonzero(a!=b)
    diff=b[ids].view('u1').astype(int)-a[ids].view('u1')
    assert len(ids)==2 and np.abs(diff).max()==1
    return dict(archived=frame['a'],reconstructed=sha(b.tobytes()),
                positions=np.stack((ids%2360,ids//2360),axis=1).tolist(),BGRA=diff.reshape(-1,4).tolist())
if __name__=='__main__':print(compare())
