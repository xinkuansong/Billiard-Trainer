"""Geometric work estimate only, using real W69 B1 poses on the bed plane."""
from fixed_light import np,matrix,read,digest,root,archive,cone
import sys,json
sys.path.insert(0,str(archive))
from w65 import rebuild
from pathlib import Path
if not __debug__: raise RuntimeError('Assertions required')
here=Path(__file__).parent
box=root/'output/performance-daily-wave69-20261214/device/B1'
assert digest(box/'block.json')==read(here/'native.json')['B1']['sha']
assert digest(box/'state.json')==read(here/'identity.json')['W69-B1']['stateHash']
b,s=map(read,[box/'block.json',box/'state.json'])
a,c,t=[v['t'] for v in b['inputs'] if v['action'] in ('strike','contact','stop')]
w=sorted([e for e in b['events'] if e['event']=='will'],key=lambda e:e['start'])
v=float(np.array([s['solved']['fov']],dtype='<u8').view('<f8')[0])
assert s['size']==[1640,2360] and s['keys65'][-1]=='cueBall'
C=matrix(w[0]['p'])[0]
eye=C[:3,3]
f=1180/np.tan(v*np.pi/360)
def sample(stride):
    y,x=np.mgrid[0:2360:stride,0:1640:stride]
    rays=np.c_[(x.ravel()+stride/2-820)/f,(1180-y.ravel()-stride/2)/f,-np.ones(x.size)]@C[:3,:3].T
    p=eye+((.8-eye[1])/rays[:,1,None])*rays
    p=p[(abs(p[:,0])<1.26)&(abs(p[:,2])<.625)&(rays[:,1]<0)]
    p[:,1]=.8
    return p,x.size
def inside(p,center):
    # Reuse the production cone's existing four plane tests. Each cone
    # contains the original 8 x 4 lamp samples plus their expanded discs.
    x,z,h,_=center.astype(float)
    dy=h
    H=2.2
    q=np.sqrt(6.45159980621338/(32*np.pi))
    radius=.028576+q*np.clip((dy+.028576)/(H-q),0,1)+64*2**-23*np.hypot(3,.635)
    def ok(d,mid,half):
        a,b=mid-half,mid+half
        return (dy*a-H*d<=radius*np.hypot(a,H)) & (H*d-dy*b<=radius*np.hypot(b,H))
    u=ok(x-p[:,0],-p[:,0],.875*2.54)
    return np.array([u&ok(z-p[:,2],side*.635-p[:,2],.75*.635) for side in (-1,1)])
def frame(p,n,sec):
    e=min(w,key=lambda r:abs(r['start']-c-sec))
    assert w[0]['p']==e['p'] and e['start']<t
    xyz=matrix(e['poses'][:16])[:,:3,3]
    slots=rebuild(dict(worldXYZ=dict(zip(s['keys65'],xyz)),keys65=s['keys65']))['full']
    mask=np.zeros(len(p),np.int64)
    blocked=np.zeros(len(p),bool)
    ray=p-eye
    d2=(ray**2).sum(1)
    for j,(bx,bz,h,_) in enumerate(slots.astype(float)):
        top=h+.028575
        bound=.028575+top/(2.2-top)*(np.hypot(bx,bz)+3.0931346330254206)
        mask[(p[:,0]-bx)**2+(p[:,2]-bz)**2<=bound**2]|=1<<j
        offset=np.array([bx,.8+h,bz])-eye
        dist=np.clip((ray*offset).sum(1)/d2,0,1)
        blocked|=((ray*dist[:,None]-offset)**2).sum(1)<=.028575**2
    cut=(mask!=0)&~blocked
    r=p[cut]
    m=mask[cut]
    old=np.zeros(len(r),int)
    count=np.zeros((2,len(r)),int)
    perBall={}
    for j,ball in enumerate(slots):
        i=(m&(1<<j))!=0
        old+=i
        hit=inside(r[i],ball)
        count[:,i]+=hit
        perBall[s['keys65'][j]]=dict(near=int(i.sum()),check=int(hit.any(0).sum()))
    high=count.sum(0)>0
    assert np.array_equal(high,cone(r,m,slots))
    before=int(64*old[high].sum())
    after=int(32*count.sum())
    return dict(seconds=round(e['start']-c,4),sampleCount=n,check64=int(high.sum()),near64=len(r),
                before=before,after=after,reduction=round(100*(1-after/before),2),
                perBall=perBall,testsPerScreenPixelAvoided=round((before-after)/n,3),
                maxOld=int(old[high].max()),maxNew=int(count.max()))
def stages(k):
    p,n=sample(k)
    return [frame(p,n,time) for time in [-.6,.1,.25,.5,.75,1,1.5,2,2.5,3,4,5.5]]
if __name__=='__main__':
    print(json.dumps({f'stride{k}':stages(k) for k in (8,4)},indent=2))
