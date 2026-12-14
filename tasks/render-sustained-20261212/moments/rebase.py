"""Rebase before FP16, then compare the table to archived and moving-view signals."""
from fit import *
def sample(x,c):
    n=x[:,3:6];v=x[:,6:9];r=x[:,9]
    A=r**4; nv=dot(n,v)[:,0]
    f=c[:,0]*R/(nv+np.sqrt(A+(1-A)*nv**2))
    z=np.c_[n[:,0],n[:,2],r-.8]
    b=dot(z,c[:,1:4])[:,0]/c[:,0]
    q=(dot(z*z,c[:,4:7])[:,0]+dot(z*z[:,[1,2,0]],c[:,8:])[:,0]+c[:,7]*(n[:,1]-1))/c[:,0]
    return np.array([f*(1+b+q),f*(1+b+q+b*q-b**3/3)])
def grid(eye,t,lamp):
    i,j=np.indices((t+1,2*t+1)).reshape(2,-1)
    p=np.c_[j/t*1.27-1.27,np.full(len(j),.8),i/t*1.27-.635]
    c=np.vstack([transformed(coeff(k,unit(eye-k),lamp)) for k in np.array_split(p,1+len(p)//1024)])
    return c.reshape(t+1,2*t+1,-1).astype('f2').astype(float)
def gate(x,eye,ny,dr):
    return (x[:,4]>=ny)&(abs(x[:,9]-.8)<=dr)&(x[:,7]>=.05)&(np.linalg.norm(eye-x[:,:3],axis=1)>=.5)
def archive():
    eyes={r['id']:np.array(r['eye']) for r in json.loads(Path('output/render-lowdim-20261113/pixel-lowk-r3/pixel-fixtures.json').read_text())['records']}
    out={}
    for name,raw,k,bed,balls,y in scenes():
        eye=eyes[name]
        p,n,v,r=raw[:,:3],unit(raw[:,4:7]),unit(raw[:,8:11]),raw[:,11]
        ok=bed&(abs(p[:,1]-.8)<2e-5)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)
        a=out[name]=dict(bed=int(bed.sum()))
        for near,lamp in enumerate([L8,L]):
            ids=np.where(ok&(y[:,3]==near))[0]
            if near:ids=ids[clear(p[ids],balls)]
            if not len(ids):continue
            x=np.c_[p,n,v,r][ids];ref=y[ids,12]
            a[str(len(lamp))]={}
            for t in [32,64]:
                e=abs(sample(x,lookup(grid(eye,t,lamp),x))-ref)
                for ny,dr in [(.995,.025),(.99,.04),(.97,.08)]:
                    m=gate(x,eye,ny,dr)
                    if not m.any():continue
                    a[str(len(lamp))][str((t,ny))]=[stats(z[m]) for z in e]
    return out
def stress(lamp,ny,dr):
    rng=np.random.default_rng(221213)
    lo=np.array([-1.27,-.635,ny,-np.pi,.05,-np.pi,.8-dr]);hi=np.array([1.27,.635,1,np.pi,1,np.pi,.8+dr])
    a=rng.uniform(lo,hi,(2048,7))
    for i in range(14):
        p,q,h,ang,t,phi,k=a.T
        z=np.c_[p,p*0+.8,q,vec(h,ang),vec(t,phi),k]
        c=np.vstack([transformed(coeff(u[:,:3],u[:,6:9],lamp)) for u in np.array_split(z,2)])
        valid=dot(z[:,3:6],z[:,6:9])[:,0]>.001
        e=np.zeros(len(z));e[valid]=abs(sample(z[valid],c[valid])[1]-truth(z[valid],lamp))
        elite=a[np.argsort(e)[-32:]]
        a=np.vstack([elite,(elite+rng.standard_normal((63,32,7))*(hi-lo)*.1*.7**i).reshape(-1,7).clip(lo,hi)])
    return dict(peak=e.max(),x=z[e.argmax()].tolist())
if __name__=='__main__':
    print(json.dumps(dict(archive=archive(),stress={str((len(l),n)):stress(l,n,r) for n,r in [(.995,.025),(.99,.04),(.97,.08)] for l in [L8,L]}),indent=1))
