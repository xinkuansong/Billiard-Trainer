"""One new straight break. No GPU data used in stream generation."""
from transition import *
row=next(r for r in json.loads(raw) if r['id']=='d_g_t0_b2_s1_production_repeat1')
t=np.r_[row['contact']['time']+np.arange(12)/60,.70+np.arange(12)/60]
assert min(p['time'] for p in row['pocketPaths'])>t[-1]
a=sample(row,t)
gap=np.linalg.norm(a[:,:,None,:2]-a[:,None,:,:2],axis=-1)+np.eye(16)
assert gap.min()>.05714
(here/'straight.json').write_text(json.dumps(dict(job=row['id'],times=t.tolist(),minimumDistance=float(gap.min()),balls=a.tolist(),sha256=hashlib.sha256(raw).hexdigest()),separators=(',',':'))+'\n')
