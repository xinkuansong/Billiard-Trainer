"""Preserve rejected same-version controls. Arithmetic diagnostics only."""
from stage import *
import shutil

run=Path("output/local-test-runs/5aa4e9db11c645c0ba5d7b5d24b45341")
ev,work=run/'evidence',run/'work'
assert 'Experiment failed image controls' in (ev/'check.log').read_text()
initial=Path("output/local-test-runs/769485fb6b6a497bbbcfa9c13805ce92")
assert read(ev/'hashes.json')['N']!=read(ev/'hashes.json')['W']==read(initial/'evidence/hashes.json')['W']
images = {}
for name,h in read(ev/'hashes.json').items():
    p = work/(name+'.raw')
    assert digest(p)==h
    images[name]=np.memmap(p,'<f2','r').reshape(2360,1640,4)
baseline=images['W']
assert not np.array_equal(baseline,images['N'])
# Check whether large changes lie near ball silhouettes in this camera.
cam = matrix(ref)[0]
xyz = matrix(stroke[0]['poses'][:16])[:,:3,3]
centers=(xyz-cam[:3,3]) @ cam[:3,:3]
f = 1180/np.tan(np.radians(vfov)/2)
def distance_to_edge(y,x):
    rays=np.column_stack([(x+.5-820)/f,(1180-y-.5)/f,-np.ones(len(x))])
    rays/=np.linalg.norm(rays,axis=1,keepdims=True)
    distances=[]
    for center in centers:
        along=np.sum(center*rays,axis=1)
        d=np.linalg.norm(center-rays*along[:,None],axis=1)
        distances.append(abs(d-.028575)*f/along)
    return np.min(distances,axis=0)
def compare(trial,ref):
    d=np.max(np.abs(images[trial].astype('f')-images[ref]),axis=2)
    assert np.isfinite(d).all()
    y,x=np.where(d>1/255)
    out=dict(changed=int((d>0).sum()),large=len(y),peak=float(d.max()),p99=float(np.quantile(d,.99)))
    if 0<len(y)<50000:
        ds=distance_to_edge(y,x)
        out.update(nearBallEdge=int((ds<2).sum()), edgeMedian=float(np.median(ds)))
        np.savez_compressed(ev/(trial+ref+'.npz'),y=y,x=x,first=images[ref][y,x],second=images[trial][y,x])
    return out
audit = {pair:compare(*pair) for pair in ('NW','CW','HW','CH','QW','MW')}

x,y=np.where(np.max(np.abs(images['Q'].astype('f')-images['W']),axis=2)>0)[::-1]
cam=matrix(ref)[0]
f=1180/np.tan(vfov*np.pi/360)
rays=np.c_[(x+.5-820)/f,(1180-y-.5)/f,-np.ones(len(x))]@cam[:3,:3].T
p=cam[:3,3]+rays*((.8-cam[1,3])/rays[:,1,None])
same = np.any(images['N'][y,x]!=images['W'][y,x],axis=1)
stripe = ~same & (abs(p[:,0]-1.205)<.002)
side = ~same & ~stripe & (abs(p[:,2]+.625)<.002)
audit.update(sameVersionRejected=True,sharedPositions=int(same.sum()),xStripe=int(stripe.sum()),zStripe=int(side.sum()))
assert (same|stripe|side).all()
np.savez_compressed(ev/'failed-images.npz',**images)
with np.load(ev/'failed-images.npz') as f:
    assert all(np.array_equal(f[k],v) for k,v in images.items())
shutil.copyfile(here/'reject.py',ev/'reject.py')
(ev/'reject.json').write_text(json.dumps(audit,indent=2))
print(audit['NW'],audit['sharedPositions'],audit['xStripe'],audit['zStripe'])
