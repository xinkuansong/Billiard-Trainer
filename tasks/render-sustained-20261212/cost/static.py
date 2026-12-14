"""Conservative fixed-camera tile model, then cross-check with actual coverage counts."""
from pathlib import Path
import numpy as np
source=Path(__file__).resolve().parent.parent
exec((source/'w27/map_capture.py').read_text().split('passes=[')[0])
def study(ev):
    stream=[block(f'MTLBuffer-{k}-0'.encode())[:size*(58830 if k==404 else 39102)] for k,size in zip(range(400,405),(12,12,8,16,4))]
    assert hashlib.sha256(b''.join(stream)).hexdigest()=='b0bd05041f37b18c9df057d30ba975d063c4977684333d50acabaf2f40208001'
    buf=block(b'MTLBuffer-675-1')
    cam=buf[3328:3584]+buf[4160:4288]
    assert hashlib.sha256(cam).hexdigest()=='992f14220087a4b4c88c1d52bead001a35707130081f925709e695759e3f2255'
    view,inv,proj,vp,m,mv=np.frombuffer(cam,'<f4').reshape(6,4,4).transpose(0,2,1).astype(float)
    p=np.frombuffer(stream[0],'<f4').reshape(-1,3)
    tri=np.frombuffer(stream[4],'<u4').reshape(-1,3)
    w=np.c_[p,np.ones(len(p))]@m.T
    raw=w[:,1].copy()
    flat=abs(raw-.7947377)<1e-5
    w[(raw>=.79473769664764404-1.e-5)&(raw<.8-1.e-5),1]+=.005262315273284912
    clip=w@vp.T
    assert (clip[:,3]>0).all()
    xy=(1+clip[:,:2]/clip[:,3:]*[1,-1])*[1180,820]
    inside=np.zeros((205,295),bool);blocked=np.zeros_like(inside)
    lo=np.ceil((xy[tri].min(1)-9)/8).astype(int).clip(0,[295,205])
    hi=(np.floor((xy[tri].max(1)+1)/8).astype(int)+1).clip(0,[295,205])
    flat3=flat[tri].all(1)
    for i in np.where((hi>lo).all(1)&(raw[tri].max(1)>=.79470))[0]:
        x,y=lo[i];X,Y=hi[i]
        if not flat3[i]:
            blocked[y:Y,x:X]=True
            continue
        a,b,c=xy[tri[i]]
        h,k=np.ogrid[y:Y,x:X]
        sign=np.sign(np.linalg.det([b-a,c-a]))
        ok=True
        for j,l in ((a,b),(b,c),(c,a)):
            u,v=l-j
            ok=ok&((((8*h+4-j[1])*u-(8*k+4-j[0])*v)*sign)>5*(abs(u)+abs(v)))
        inside[y:Y,x:X]|=ok
    out=dict(interior=int(inside.sum()),unblocked=int((inside&~blocked).sum()))
    iy,ix=np.nonzero(inside&~blocked)
    def plane(x,y):
        u=(x/1180-1)/proj[0,0];v=(1-y/820)/proj[1,1]
        d=lambda j:u*inv[j,0]+v*inv[j,1]-inv[j,2]
        f=(.8-inv[1,3])/d(1)
        assert (f>0).all()
        return [inv[j,3]+f*d(j) for j in (0,2)]
    x,z=plane(8*ix[:,None]+[-1,-1,9,9],8*iy[:,None]+[-1,9,-1,9])
    b=np.fromfile(ev/'balls.bin','<f4').reshape(-1,4).astype(float)
    b=b[b[:,3]>0]
    assert len(b)==5
    def hit(ball,allCorners=False):
        a,t,h,_=ball;top=h+.028575
        radius=.028575+top/(2.2-top)*(np.hypot(a,t)+3.0931346330254206)
        if allCorners:return (((x-a)**2+(z-t)**2)<(radius-.00005)**2).all(1)
        def gap(q,coord):return np.maximum(0,np.maximum(q-coord.max(1),coord.min(1)-q))
        return gap(a,x)**2+gap(t,z)**2 <= (radius+.00005)**2
    free=~np.any([hit(b[0]+[.018*j,0,0,0]) for j in range(13)],axis=0)
    picked=free&np.any([hit(ball) for ball in b[1:]],axis=0)
    out.update(free=int(free.sum()),picked=int(picked.sum()),inner=int((picked&np.any([hit(ball,True) for ball in b[1:]],axis=0)).sum()))
    out['lift']=[int((picked&hit([b[0,0]+.216,b[0,1],h,b[0,3]])).sum()) for h in [.12,.18,.36]]
    px,py=np.meshgrid(np.arange(8),np.arange(8))
    xx,yy=8*ix[picked,None]+px.ravel(),8*iy[picked,None]+py.ravel()
    cx,cz=plane(xx+.5,yy+.5)
    a,t,h,g=b[0]
    def ao(dx):return (1-(g/.85)*.0008165306*h/((cx-a-dx)**2+(cz-t)**2+h*h)**1.5).astype('<f4')
    out['changedContact']=int((ao(0)!=ao(.018)).sum())
    counts=np.load(ev/'base-zones.npz')['counts'].astype('i8')
    used=counts[yy,xx]
    out['covered']=used.sum((0,1)).tolist()
    out['fullTiles']=int((used[:,:,0]==4).all(1).sum())
    def directions(v):return (8*v[...,0]+56*v[...,1]).sum()
    out['fraction']=float(directions(used)/directions(counts))
    out['testedFraction']=float(used[...,2].sum()/counts[...,2].sum())
    out['memoryMiB']=[(xx.size*i+inside.size*4)/2**20 for i in [24,32]]
    return out
if __name__=='__main__':
    import sys
    print(json.dumps(study(Path(sys.argv[1]))))
