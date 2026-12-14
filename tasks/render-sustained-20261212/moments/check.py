"""Plane/light frame, metres, Y up. Independent double precision reference to field kernels."""
from pathlib import Path
import sys,json,numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'quadrature'))
from model import S,L,L8,unit,dot,clear,scenes,randomSet,stats,vec
R=.8**4
def coeff(p,v,lights):
    u=lights-p[:,None]; l=unit(u); h=unit(l+v[:,None])
    m=l[:,:,1:2]; b=h[:,:,1:2]; s=np.sqrt(R+(1-R)*m*m); T=m+s; D=1+(R-1)*b*b
    a=12.96944123374527*6.45159980621338*2/len(lights)/3.14159265**2*m**2/(dot(u,u)*T*D**2)*(.012+.988*(1-dot(h,v[:,None]))**5)
    dm=l[:,:,[0,2,1]].copy();dh=h[:,:,[0,2,1]].copy()
    dm[:,:,2]=0;dh[:,:,2]=0;dr=np.array([0,0,1.])
    ds=(2*(1-R)*m*dm+(1-m*m)*dr)/(2*s)
    t=(dm+ds)/T; d=(2*(R-1)*b*dh+b*b*dr)/D
    g=dm/m-t-2*d
    gy=1-(m+(1-R)*m*m/s)/T-4*(R-1)*b*b/D
    def quad(prod):
        t2=((1-R)*prod(dm,dm)-2*m*prod(dm,dr)-prod(ds,ds))/(2*s*T)
        d2=((R-1)*prod(dh,dh)+2*b*prod(dh,dr))/D
        return prod(t,t)-t2+3*prod(d,d)-2*d2+2*prod(t,d)-prod(dm/m,t+2*d)
    diag=quad(np.multiply)
    mix=quad(lambda a,b:a*b[...,[1,2,0]]+b*a[...,[1,2,0]])
    return (a*np.concatenate([np.ones_like(a),g,diag,gy,mix],2)).sum(1)
def evaluate(x,c):
    p,n,v,r=np.split(x,[3,6,9],axis=1)
    A=r[:,0]**4; nv=dot(n,v)[:,0]
    f=c[:,0]*A/(nv+np.sqrt(A+(1-A)*nv**2))
    z=np.c_[n[:,0],n[:,2],A-R]
    b=(dot(z,c[:,1:4])[:,0]+c[:,7]*(n[:,1]-1))/c[:,0]
    q=(dot(z*z,c[:,4:7])+dot(z*z[:,[1,2,0]],c[:,8:]))[:,0]/c[:,0]
    return np.array([f*(1+b),f*(1+b+q),f/(1-.5*b+.375*b*b-.5*q)**2])
def field(eye,t,lamp):
    i,j=np.indices((t+1,2*t+1)).reshape(2,-1)
    p=np.c_[j/t*1.27-1.27,np.full(len(j),.8),i/t*1.27-.635]
    return np.vstack([coeff(k,unit(eye-k),lamp) for k in np.array_split(p,1+len(p)//1024)]).reshape(t+1,2*t+1,-1).astype('f2').astype(float)
def lookup(f,x):
    t=len(f)-1
    u,v=((x[:,[0,2]]+[1.27,.635])*t/1.27).T
    j=np.minimum(u.astype(int),2*t-1);i=np.minimum(v.astype(int),t-1)
    a,b=(u-j)[:,None],(v-i)[:,None]
    return (1-b)*((1-a)*f[i,j]+a*f[i,j+1])+b*((1-a)*f[i+1,j]+a*f[i+1,j+1])
def truth(x,lamp):return S(x,lamp).sum(1)*64/len(lamp)
def direct(x,lamp):
    c=np.vstack([coeff(k[:,:3],k[:,6:9],lamp) for k in np.array_split(x,1+len(x)//1024)])
    return evaluate(x,c)
def report(e):return dict(zip(['linear','quadratic','rational'],map(stats,abs(e))))
def test():
    eyes={r['id']:np.array(r['eye']) for r in json.loads(Path('output/render-lowdim-20261113/pixel-lowk-r3/pixel-fixtures.json').read_text())['records']}
    archive={};random={};stress={}
    for name,raw,k,bed,balls,y in scenes():
        eye=eyes[name]
        p,n,v,r=raw[:,:3],unit(raw[:,4:7]),unit(raw[:,8:11]),raw[:,11]
        valid=bed&(abs(p[:,1]-.8)<2e-5)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)&(n[:,1]>=.995)&(abs(r-.8)<=.025)&(v[:,1]>=.25)
        a=archive[name]=dict(bed=int(bed.sum()),eye=eye.tolist())
        for near,lamp in enumerate([L8,L]):
            ids=np.where(valid&(y[:,3]==near))[0]
            if near:ids=ids[clear(p[ids],balls)]
            if not len(ids):continue
            x=np.c_[p,n,v,r][ids];ref=y[ids,12]
            assert abs(v[ids]-unit(eye-p[ids])).max()<.0001
            if not near:assert not y[ids,7].any()
            a[str(len(lamp))]=dict(reference=stats(abs(truth(x,lamp)-ref)),exactGrid=report(direct(x,lamp)-ref))
            for t in [32,64]:
                e=evaluate(x,lookup(field(eye,t,lamp),x))-ref
                a[str(len(lamp))][str(t)]=report(e)
    for ny,dr,vy in [(.995,.025,.25),(.998,.02,.25),(.99,.04,.15)]:
        z=randomSet(457134,16384,ny,dr,vy)
        for lamp in [L8,L]:
            random[str((ny,dr,vy,len(lamp)))]=report(direct(z,lamp)-truth(z,lamp))
    for lamp in [L8,L]:
        rng=np.random.default_rng(681273)
        lo=np.array([-1.27,-.635,.995,-np.pi,.25,-np.pi,.775]);hi=np.array([1.27,.635,1,np.pi,1,np.pi,.825])
        a=rng.uniform(lo,hi,(2048,7))
        for i in range(14):
            p,q,h,ang,t,phi,k=a.T
            z=np.c_[p,p*0+.8,q,vec(h,ang),vec(t,phi),k]
            e=abs(direct(z,lamp)[2]-truth(z,lamp))
            elite=a[np.argsort(e)[-32:]]
            a=np.vstack([elite,(elite+rng.standard_normal((63,32,7))*(hi-lo)*.1*.7**i).reshape(-1,7).clip(lo,hi)])
        stress[len(lamp)]=dict(peak=e.max(),x=z[e.argmax()].tolist())
    print(json.dumps(dict(archive=archive,random=random,stress=stress),indent=2))
if __name__=='__main__':test()
