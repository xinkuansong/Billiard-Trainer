"""Generate render-only stimuli from two unused archived ball streams."""
from pathlib import Path
import sys
root12=Path(__file__).resolve().parent
sys.path.insert(0,str(root12.parent/'adaptive'))
from transition import sample,raw,np,json,hashlib
from benefit import quadrature
def segment(tag,t,ids=None,opposite=False):
    row=next(r for r in json.loads(raw) if r['id']=='d_g_'+tag+'_s1_production_repeat1')
    if t is None:t=row['contact']['time']
    times=t+np.arange(12)/60
    assert min(x['time'] for x in row['pocketPaths'])>times[-1]
    y=sample(row,times)
    if opposite:y[:,:,:2]*=-1
    if ids is not None:y[:,[k for k in range(16) if k not in ids]]=0
    pos=y[:,y[0,:,3]>0,:2]
    gap=np.linalg.norm(pos[:,:,None,:]-pos[:,None,:,:],axis=-1)+np.eye(pos.shape[1])
    assert gap.min()>.057 and abs(pos[:,:,0]).max()<=1.27 and abs(pos[:,:,1]).max()<=.635
    measures=[quadrature(p.astype(float),j,True,2) for j,p in enumerate(pos)]
    return dict(job=row['id'],times=times.tolist(),slots=ids,opposite=opposite,minimum=float(gap.min()),measures=measures),y
def write(name,a,b):
    rows=[a,b]
    obj=dict(sha256=hashlib.sha256(raw).hexdigest(),segments=[v for v,y in rows],balls=np.concatenate([y for v,y in rows]).tolist())
    (root12/(name+'.json')).write_text(json.dumps(obj,separators=(',',':'))+'\n')
    for v,y in rows:
        print(name,v['job'],v['slots'],*[np.round(np.array([z[key] for z in v['measures']])*100,2) for key in ['score','capped']])
if __name__=='__main__':
    write('entry',segment('t10_b0',None),segment('t10_b0',.55,[0,3,14]))
    write('rolling',segment('t0_b0',.51),segment('t0_b0',.74,[0,1,2,7,11]))
