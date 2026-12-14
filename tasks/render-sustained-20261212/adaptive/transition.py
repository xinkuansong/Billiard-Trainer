"""Choose a continuous window by geometry alone, before timing."""
from pressure import density,pair_weights,COLUMN
from streams import here,hashlib,json,Path,np
path=Path('build/break-potting-research-20261002/diagnostics-results.json')
raw=path.read_bytes()
def sample(row,t):
    y=np.zeros((len(t),16,4),'<f4')
    for b in row['trajectories']:
        tm,x,z=np.array(b['frames']).T
        assert np.diff(tm).min()>=0 and tm[0]<=t[0] and tm[-1]>=t[-1]
        y[:,b['slot']+1,:]=np.c_[np.interp(t,tm,x),np.interp(t,tm,z),np.full(len(t),.028575),np.full(len(t),.85)]
    return y
def profile(a,low):
    result=[]
    for i,y in enumerate(a):
        xz=y[y[:,3]>0,:2].astype('d')
        f=density(low,xz,i)
        m,c=pair_weights(xz,COLUMN)
        result.append(float(f@(m/c)))
    return np.array(result)
def scan(row):
    end=min([p['time'] for p in row['pocketPaths']]+[row['duration']])
    times=np.arange(.16,end-.19,.05)
    valid=[]
    for start in times:
        a=sample(row,start+np.arange(12)/60)
        if abs(a[:,:,0]).max()>1.27 or abs(a[:,:,1]).max()>.635:continue
        a[:,:,:2]*=-1;score=profile(a,True)
        if 3<=(score>1).sum()<=9:
            valid.append((float(np.ptp(score)),start,score))
    if valid:print(row['id'],max(valid))
if __name__=='__main__':
    for row in json.loads(raw):
        if 'trajectories' in row and 'production_repeat1' in row['id']:scan(row)
    # Rotate the complete ball state by pi instead of changing the frozen camera.
    y=[];meta=[]
    for tag,start in [('t-10_b-2',1.61),('t10_b2',1.06)]:
        row=next(r for r in json.loads(raw) if r['id']=='d_g_'+tag+'_s1_production_repeat1')
        times=start+np.arange(12)/60
        assert min(x['time'] for x in row['pocketPaths'])>times[-1]
        a=sample(row,times)
        a[:,:,:2]*=-1
        gap=np.linalg.norm(a[:,:,None,:2]-a[:,None,:,:2],axis=-1)+np.eye(16)
        meta.append(dict(job=row['id'],times=times.tolist(),minimumDistance=float(gap.min()),score=profile(a,True).tolist()))
        y.extend(a.tolist())
        print(tag,gap.min())
    (here/'turn.json').write_text(json.dumps(dict(segments=meta,balls=y,sha256=hashlib.sha256(raw).hexdigest()),separators=(',',':'))+'\n')
