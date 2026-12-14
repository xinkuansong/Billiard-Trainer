"""Previously unused later intervals, rotate in the same manner as transition.py."""
from transition import *
def smooth_score(a,i):
    from projection10 import camera
    eye=np.array([-1.72,.909,-.31])
    back=eye-[0,.8,0];back/=np.linalg.norm(back)
    right=np.cross([0,1,0],back);right/=np.linalg.norm(right)
    c,s=np.cos((i-5.5)*.033),np.sin((i-5.5)*.033)
    v=np.c_[a[:,0],np.full(len(a),.8),a[:,1]]@np.array([[c,0,s],[0,1,0],[-s,0,c]])-eye
    depth=-v@back; dist=np.linalg.norm(v,axis=1)
    dx=depth/camera[4,0]-abs(v@right)
    dz=depth/camera[5,1]-abs(v@np.cross(back,right))
    margin=np.minimum.reduce([dx,dz,depth-.5,2.18-dist])
    m,c=pair_weights(a,COLUMN)
    return float(.109*camera[4,0]*camera[5,1]/4*(np.clip(.5+margin/.097,0,1)/np.maximum(depth,.5)**3)@(m/c))
if __name__=='__main__':
    row=next(r for r in json.loads(raw) if r['id']=='d_g_t-10_b-2_s1_production_repeat1' and 'trajectories' in r)
    y=[];meta=[]
    for start in [2.4,3.2]:
        t=start+np.arange(12)/60
        assert t[-1]<min(p['time'] for p in row['pocketPaths'])
        a=sample(row,t)
        a[:,:,:2]*=-1
        gap=np.linalg.norm(a[:,:,None,:2]-a[:,None,:,:2],axis=-1)+np.eye(16)
        scores=[smooth_score(x[:,:2].astype('d'),i) for i,x in enumerate(a)]
        meta.append(dict(job=row['id'],times=t.tolist(),minimumDistance=float(gap.min()),score=profile(a,True).tolist(),smooth=scores))
        print(np.round(scores,2))
        y.extend(a.tolist())
    (here/'late.json').write_text(json.dumps(dict(segments=meta,balls=y,sha256=hashlib.sha256(raw).hexdigest()),separators=(',',':'))+'\n')
