"""Independent numeric check on archived micro-normal inputs and stress directions."""
from design21 import *
sys.path.insert(0,str(here.parent/'adaptive'))
from kernel11 import dot,unit,pi,area
from inputs import scenes,margin
def arc(x,new):
    p=x[:,:3]
    n=unit(x[:,4:7])
    if new:
        H=3-p[:,1,None]
        b=np.c_[2.54+p[:,0],1.27-p[:,2],2.54-p[:,0],1.27+p[:,2]]
        m=np.c_[-p[:,2],-p[:,0],p[:,2],p[:,0]]
        L=np.array([1.27,2.54,1.27,2.54],dtype=x.dtype)
        d=np.c_[n[:,0],-n[:,2],-n[:,0],n[:,2]]
        r2=H*H+b*b
        r=np.sqrt(r2)
        total=abs(dot((H*d+n[:,1,None]*b)/r,np.arctan2(2*L*r,r2+(m-L)*(m+L))))*.5
    else:
        total=0.
        for s in [-1,1]:
            c=np.array([0,3,.635*s],dtype=x.dtype)-p
            v=unit(c[:,None,:]+np.array([[-2.54,0,-.635],[-2.54,0,.635],[2.54,0,.635],[2.54,0,-.635]],dtype=x.dtype))
            b=np.roll(v,-1,axis=1)
            cross=np.cross(v,b);length=np.sqrt(dot(cross,cross))
            total+=.5*abs((np.arctan2(length,dot(v,b))*dot(cross,n[:,None,:])/length).sum(1))
    return total*(12.96944123374527/pi)
def spec(x,near,new):
    p=x[:,None,:3]
    n=unit(x[:,None,4:7]);v=unit(x[:,None,8:11])
    nv=np.maximum(.001,dot(n,v));a2=np.maximum(.01,x[:,None,11]**2)**2
    nx,nz=(8,4) if near else (2,2)
    xyz=np.array([(2.54*((2*i+1)/nx-1),3,.635*s+.635*((2*j+1)/nz-1))
                for s in [-1,1] for i in range(nx) for j in range(nz)],dtype=x.dtype)
    delta=xyz-p
    if new:
        dx,H,dz=delta.transpose(2,0,1)
        r=dx*dx+H*H+dz*dz
        inv=1/np.sqrt(r)
        contract=lambda a: (a[:,:,0]*dx+a[:,:,1]*H+a[:,:,2]*dz)*inv
        nl,vl,vv=contract(n),contract(v),dot(v,v)
        h=1/np.sqrt(1+vv+2*vl)
        nh=np.maximum(0,(nl+dot(n,v))*h)
        u=1-np.maximum(0,(vl+vv)*h)
        F=.012+.988*u*u*u*u*u
        D=1+(a2-1)*nh*nh
        smith=lambda t:t+np.sqrt(a2+(1-a2)*t*t)
        f=12.96944123374527/pi*area/(nx*nz)*H[:,0]*a2[:,0]/(pi*smith(nv)[:,0])
        return f*np.cumsum(nl*inv*F/(r*D*D*smith(nl)),axis=1)[:,-1]
    r=dot(delta,delta)
    l=delta/np.sqrt(r)[:,:,None]
    h=unit(l+v)
    nl=np.maximum(.001,dot(n,l))
    F=.012+.988*(1-np.maximum(0,dot(v,h)))**5
    t=1+(a2-1)*np.maximum(0,dot(n,h))**2
    D=a2/(pi*t*t)
    smith=lambda t:2*t/(t+np.sqrt(a2+(1-a2)*t*t))
    weighted=12.96944123374527/pi*np.maximum(0,dot(n,l))*np.maximum(0,l[:,:,1])/r*(area/(nx*nz))
    assert np.min(weighted.sum(1))*.96>1e-6
    return np.cumsum(weighted*D*smith(nv)*smith(nl)*F/(4*nv*nl),axis=1)[:,-1]
def guard(raw):
    p=raw[:,:3];n=unit(raw[:,4:7]);v=unit(raw[:,8:11])
    L=n[:,1]*3-dot(p,n)-2.54*abs(n[:,0])-1.27*abs(n[:,2])
    return ((abs(p[:,0])<=2.54)&(abs(p[:,2])<=1.27)&(p[:,1]>=0)&(p[:,1]<=.9)&
            (v[:,1]>=0)&(dot(n,v)>=0)&(raw[:,11]**4>=.0625)&(raw[:,11]**4<=1)&(L>.05))
def main():
    syntax()
    out={}
    def check(label,raw,near,ok):
        use=guard(raw)&ok
        sel=raw[use]
        summary=dict(n=len(raw),eligible=int(use.sum()),nearInputs=int((use&near).sum()))
        assert len(sel)>0
        for label2,fn,part in [('arc',arc,sel),('far',lambda x,b:spec(x,False,b),raw[use&~near]),
                               ('near',lambda x,b:spec(x,True,b),raw[use&near])]:
            if not len(part):continue
            peaks=[]
            for precision in ('f8','f4'):
                peak=0
                for i in range(0,len(part),4096):
                    x=part[i:i+4096].astype(precision)
                    y=abs(fn(x,True)-fn(x,False))
                    assert y.shape==(len(x),)
                    assert np.isfinite(y).all()
                    peak=max(peak,float(y.max()))
                peaks.append(peak)
            assert peaks[0]<1e-10 and peaks[1]<1e-4,(label,label2,peaks)
            summary[label2]=peaks
        out[label]=summary
    for name,raw,_,_,balls,_ in scenes():
        near=margin(raw[:,:3],balls)<=0
        # Stress both quadrature sizes even on occluded inputs. No claim to recover runtime coverage.
        check(name,raw,near,np.ones(len(raw),bool))
    rng=np.random.default_rng(2101)
    raw=rng.normal(size=(32768,12))
    raw[:,0]=rng.uniform(-2.54,2.54,len(raw));raw[:,1]=rng.uniform(0,.9,len(raw))
    raw[:,2]=rng.uniform(-1.27,1.27,len(raw))
    raw[:,5]=5
    raw[:,9]=10**rng.uniform(-7,-1,len(raw))
    raw[:,11]=rng.uniform(.5,1,len(raw))
    check('grazing',raw,np.arange(len(raw))%2==0,np.ones(len(raw),bool))
    record=dict(rawInputChecks=out,shaderHashes={k:sha(v.encode()) for k,v in programs().items()})
    (here/'math21.json').write_text(json.dumps(record,indent=2)+'\n')
    print(sum(v['eligible'] for v in out.values()), out['grazing'])
if __name__=='__main__':main()
