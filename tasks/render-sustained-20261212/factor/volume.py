"""Height-aware shared denominator. Fit a scalar denominator and three parity-constrained numerators."""
import numpy as np,sys,json
from pathlib import Path
p9=Path(__file__).resolve().parent
sys.path.insert(0,str(p9.parent/'visibility'))
from rational import exact
def terms(order):
    return [(i,k-j-i,j) for k in range(order+1) for j in range(k+1) for i in range(k-j+1)]
def grid(m,h):
    x,z,y=np.mgrid[0:1.38:complex(m),0:.74:complex(m),-.06:.04:complex(h)]
    return x.ravel(),z.ravel(),y.ravel()
def basis(order,x,z,h):
    return np.column_stack([(x*x)**i*(z*z)**j*h**k for i,j,k in terms(order)])
def fit(d):
    x,z,h=grid(19,6)
    goal=exact(x,z,h+.8)
    b=basis(d,x,z,h)
    mat=np.zeros((x.size,3,b.shape[1],4))
    for k,a in enumerate([x,np.ones_like(x),z]):mat[:,k,:,k]=b*a[:,None]
    mat[:,:,:,3]=-goal[:,:,None]*b[:,None,:]
    M=np.delete(mat.reshape(x.size*3,-1),3,1)
    c=np.linalg.lstsq(M,goal.ravel(),rcond=None)[0]
    coeff=np.insert(c,3,1).reshape(-1,4).astype('f')
    x,z,h=grid(67,17)
    v=basis(d,*[a.astype('f') for a in (x,z,h)])@coeff
    f=v[:,:3]*np.c_[x,x*0+1,z]/v[:,3:]
    err=np.linalg.norm(f-exact(x,z,.8+h),axis=1)
    lower=1-sum(abs(float(c[-1]))*1.38**(2*i)*.74**(2*j)*.06**k for c,(i,j,k) in zip(coeff[1:],terms(d)[1:]))
    return dict(peak=float(err.max()),floor=lower,coeff=coeff.tolist())
def volumetric(y,d=3):
    coeff=json.loads((p9/'volume.json').read_text())[str(d)]['coeff']
    a=y.index('    float x=p.x*p.x')
    b=y.index('    return float3(1,.985f,.96f)*(dot',a)
    body='    float x=p.x*p.x,z=p.z*p.z,h=p.y-.8f;\n    float4 v='
    body+='\n      +'.join('float4('+','.join(f'{v:.11e}f' for v in c)+')'+('*('+'*'.join(['x']*i+['z']*j+['h']*k)+')' if i+j+k else '') for c,(i,j,k) in zip(coeff,terms(d)))
    return y[:a].replace('abs(p.y-.8f)>.00002f || abs(p.x)>1.27f || abs(p.z)>.635f','p.y<.74f || p.y>.84f || abs(p.x)>1.38f || abs(p.z)>.74f')+body+';\n'+y[b:]
if __name__=='__main__':
    data={d:fit(d) for d in [3,4]}
    for d,v in data.items(): print(d,v['peak'],v['floor'])
    (p9/'volume.json').write_text(json.dumps(data,indent=1)+'\n')
