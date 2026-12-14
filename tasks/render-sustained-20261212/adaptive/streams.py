"""Resample the archived physics log only as a source of render inputs."""
import json,hashlib
import numpy as np
from pathlib import Path
here=Path(__file__).resolve().parent
def make(tag,start):
    path=Path('build/break-potting-research-20261002/diagnostics-results.json')
    raw=path.read_bytes()
    row=next(x for x in json.loads(raw) if x['id']=='d_g_'+tag+'_s1_production_repeat1')
    assert row['settled'] and row['contactValid']
    t=np.r_[row['contact']['time']+np.arange(12)/60,start+np.arange(12)/60]
    print(row['id'],str(row['pocketPaths'][0])[:350])
    y=np.zeros((24,16,4),'<f4')
    for a in row['trajectories']:
        time,x,z=np.array(a['frames']).T
        assert min(np.diff(time))>=0 and time[0]<=t[0] and t[-1]<=time[-1]
        y[:,a['slot']+1,:]=np.c_[np.interp(t,time,x),np.interp(t,time,z),np.full(24,.028575),np.full(24,.85)]
    gap=np.linalg.norm(y[:,:,None,:2]-y[:,None,:,:2],axis=-1)+np.eye(16)
    print(abs(y[:,:,:2]).max((0,1)),gap.min(),t[[0,-1]])
    return dict(job=row['id'],sha256=hashlib.sha256(raw).hexdigest(),times=t.tolist(),balls=y.tolist(),minimumDistance=float(gap.min()))
if __name__=='__main__':
    for k,tag,start in [('break','t-10_b-2',.52),('angle','t10_b2',.34)]:
        (here/(k+'.json')).write_text(json.dumps(make(tag,start),separators=(',',':'))+'\n')

def subset():
    # Render only these occupied slots of the second trajectory in the second segment.
    # This is a controlled sparse input, not a new physics result.
    row=json.loads((here/'angle.json').read_bytes())
    y=np.array(row['balls'])
    slots=[0,1,4,7,11]
    y[12:,[i for i in range(16) if i not in slots]]=0
    (here/'mixed.json').write_text(json.dumps(dict(row,secondSlots=slots,balls=y.tolist()),separators=(',',':'))+'\n')
if __name__=='__main__':subset()
