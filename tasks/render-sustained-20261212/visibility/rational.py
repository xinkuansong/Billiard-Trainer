"""Fit the full front-facing irradiance vector with a single shared denominator."""
from pathlib import Path
import json,numpy as np
def exact(x,z,y):
    a,b=2.5399999618530273,1.2699999809265137
    v=[np.stack([i-x,3+0*x-y,k-z],axis=1) for i,k in [(-a,-b),(-a,b),(a,b),(a,-b)]]
    f=np.zeros_like(v[0])
    for l,r in zip(v,v[1:]+v[:1]):
        t=np.cross(l,r)
        m=np.linalg.norm(t,axis=1)
        f+=t*(np.arctan2(m,(l*r).sum(1))/m)[:,None]
    return f*.5*12.96944123374527/3.14159265
def basis(x,z,d):
    return np.stack([x**(2*i)*z**(2*(k-i)) for k in range(d+1) for i in range(k+1)],1)
def grid(m):
    u,v=np.mgrid[0:1:complex(m),0:1:complex(m)]
    return u.flatten()*1.27,v.flatten()*.635
def fit(d):
    x,z=grid(53)
    t=exact(x,z,.8)
    b=basis(x,z,d)
    lhs=np.zeros((len(x),3,b.shape[1],4))
    for k,r in enumerate([x,np.ones_like(x),z]):lhs[:,k,:,k]=b*r[:,None]
    lhs[:,:,:,3]=-b[:,None,:]*t[:,:,None]
    y=np.linalg.lstsq(np.delete(lhs.reshape(3*len(x),-1),3,axis=1),t.flatten(),rcond=None)[0]
    return np.insert(y,3,1).reshape(-1,4).astype('f')
def check(c,d):
    x,z=grid(313)
    v=basis(x.astype('f'),z.astype('f'),d)@c
    f=v[:,:3]*np.c_[x,x*0+1,z]/v[:,3:]
    return dict(denominator=[float(v[:,3].min()),float(v[:,3].max())],
        peak=[float(np.linalg.norm(f-exact(x,z,y),axis=1).max()) for y in [.79998,.8,.80002]])
def lower_bound(c,d):
    terms=[(i,k-i) for k in range(1,d+1) for i in range(k+1)]
    assert len(terms)+1==len(c) and c[0][-1]==1
    return 1-sum(abs(float(row[-1]))*1.27**(2*i)*.635**(2*j)
                 for row,(i,j) in zip(c[1:],terms))
def code(c):
    basis=['1.f','z','x','z*z','x*z','x*x','z*z*z','x*z*z','x*x*z','x*x*x']
    return '''float3 compressed(float3 p,float3 n) {
    if(abs(p.y-.8f)>.00002f || abs(p.x)>1.27f || abs(p.z)>.635f ||
       n.y*(3.f-p.y)-dot(n.xz,p.xz)<=dot(abs(n.xz),float2(2.54f,1.27f))+.0001f)
        return v62PanelDiffuse(p,n);
    float x=p.x*p.x,z=p.z*p.z;
    float4 v='''+'\n        +'.join('float4('+','.join(f'{a:.11e}f' for a in row)+')*('+key+')' for key,row in zip(basis,c))+''';
    return float3(1,.985f,.96f)*(dot(v.xyz,float3(p.x,1,p.z)*n)/v.w);
}
'''
if __name__=='__main__':
    out={}
    for d in [2,3]:
        c=fit(d)
        out[d]=dict(check=check(c,d),coeff=c.tolist())
        assert lower_bound(c,d)>.84
        print(d,out[d]['check'])
    Path(__file__).with_suffix('.json').write_text(json.dumps(out,indent=1)+'\n')
