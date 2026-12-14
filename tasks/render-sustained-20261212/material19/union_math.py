"""Check projected solid angle on the measured light rig. Synthetic receivers, no rerender."""
from probe import codes,folder
import json,numpy as np,re
def rig():
    rows=codes()['N'].splitlines()
    def parse(name):
        line,=[r for r in rows if ' v62Emitter'+name+'(int i)' in r]
        return np.array([[float(y)for y in x.split(',')]for x in re.findall(r'float3\(([^)]+)\)',line)])
    c,u,v,n=map(parse,['Center','U','V','Normal'])
    assert np.all(c[0]+v[0]==c[1]-v[1]) and np.array_equal(n[0],n[1])
    assert np.array_equal(u[0],u[1]) and np.array_equal(v[0],v[1])
    assert any('v62EmitterGain(int i)'in r and '{1.0,1.0}'in r for r in rows)
    return c,u[0],v[0]
def dot(a,b):return np.sum(a*b,axis=-1)
def unit(z):return z/np.sqrt(dot(z,z))[:,None]
def panel(c,u,v,p,n):
    a=c-p
    vs=[a-u-v,a-u+v,a+u+v,a+u-v]
    buf=np.zeros((len(p),8,3),dtype=p.dtype)
    count=np.zeros(len(p),dtype=int)
    for i,x in enumerate(vs):
        y=vs[(i+1)%4]
        d,e=dot(x,n),dot(y,n)
        keep=d>=0
        buf[keep,count[keep]]=x[keep]
        count+=keep
        cut=keep!=(e>=0)
        t=d[cut]/(d[cut]-e[cut])
        buf[cut,count[cut]]=x[cut]+(y[cut]-x[cut])*t[:,None]
        count+=cut
    s=np.zeros(len(p),dtype=p.dtype)
    for i in range(8):
        k=(count>=3)&(count>i)
        if not k.any():continue
        x,y=unit(buf[k,i]),unit(buf[k,(i+1)%count[k]])
        z=np.cross(x,y)
        length=np.sqrt(dot(z,z))
        inc=np.arctan2(length,dot(x,y))*dot(z,n[k])/np.maximum(length,1e-7)
        s[k]+=np.where(length>1e-7,inc,0)
    return np.abs(s)*.5
def check():
    c,u,v=rig()
    rng=np.random.default_rng(191214)
    p=rng.uniform([-1.65,.02,-1.1],[1.65,1.6,1.1],(32768,3))
    n=unit(rng.normal(size=p.shape))
    n[:4096]=np.eye(3)[np.arange(4096)%3]*np.where(np.arange(4096)%2,-1,1)[:,None]
    # Put receiver horizon through a corner or through the shared edge.
    r=c[np.arange(8192)%2]+u*np.where(np.arange(8192)%4<2,-1,1)[:,None]+v*np.where(np.arange(8192)%8<4,-1,1)[:,None]-p[-8192:]
    n[-8192:]=unit(np.cross(r,n[-8192:]))
    out=dict(synthetic=len(p),axis=4096,horizon=8192)
    for t in [np.float64,np.float32]:
        a,b,d,x,w=[z.astype(t) for z in (c,u,v,p,n)]
        both=sum(panel(q,b,d,x,w) for q in a)
        one=panel(a.mean(0),b,2*d,x,w)
        e=np.abs(one-both)
        assert np.isfinite(e).all()
        out[t.__name__]=dict(peak=float(e.max()),p99=float(np.percentile(e,99)),over1e5=int((e>1e-5).sum()))
    print(out)
    return out
if __name__=='__main__':(folder/'math.json').write_text(json.dumps(check(),indent=1)+'\n')
