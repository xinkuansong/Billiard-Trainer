"""Independent six-node quadrature. Compare to archived far eight, no A modification."""
from pathlib import Path
import numpy as np,json
here=Path(__file__).resolve().parent
source=(here.parent/'independent/B.py').read_text()
exec(source[source.index('def dot'):source.index('def field')].replace('return w[:,:,0].sum(1)*8/len(L)','return w[:,:,0] @ (weights if len(L)==6 else np.ones(8))'))
exec(source[source.index('def gates'):source.index('def motion')])
L6=np.array([(i*X,3.,Z*j*np.sqrt(41/20)) for j in [-1,0,1] for i in [-.5,.5]])
weights=np.where(L6[:,2]==0,64/41,50/41)
for k in range(6):
    assert abs(weights@(L6[:,2]/Z)**k-((L8[:,2]/Z)**k).sum())<1e-12
t=np.array([-1.5,-.5,.5,1.5])
assert np.isclose(((t*(t*t-41/20))**2).sum(),1.8)
def vec(y,a):
    return np.c_[np.sqrt(1-y*y)*np.cos(a),np.broadcast_to(y,a.shape),np.sqrt(1-y*y)*np.sin(a)]
def randomSet(seed,N=131072,ny=.996,dr=.02,vy=.27):
    rng=np.random.default_rng(seed)
    U=lambda a,b:rng.uniform(a,b,N)
    p=np.c_[U(-1.27,1.27),np.full(N,.8),U(-.635,.635)]
    n=vec(U(ny,1.),U(0,2*np.pi));v=vec(U(vy,1.),U(0,2*np.pi))
    z=np.c_[p,n,v,U(.8-dr,.8+dr)]
    return z[dot(v,n)[:,0]>.05]
def error(z):
    return abs(S(z,L6)-S(z,L8))
def analyze(z):
    e=error(z);_,w=gates(z)
    old=int((w==0).sum());new=int((w==1).sum());both=len(w)-old-new
    return dict(size=len(z),raw=stats(e),blend=stats(e*w),rawWorst=z[e.argmax()].tolist(),counts=[old,both,new],saved=int(2*new-6*both))
out={}
out['tight']=analyze(randomSet(20261213))
out['wide']=analyze(randomSet(20261214,ny=.97,dr=.08,vy=.05))
N=131072
U=lambda a,b:rng.uniform(a,b,N)
rng=np.random.default_rng(71413)
x=np.c_[U(.6,1.27),np.full(N,.8),U(-.635,.635),vec(.996,U(0,2*np.pi)),vec(.27,U(-.5,.5)),np.full(N,.78)]
for val in [.78,.82]:
    x[:,9]=val
    out[str(val)]=analyze(x)
q=np.c_[[[.44,.8,.515]],unit(np.array([[.06,1.,.06]])),unit(np.array([[1.,.32,.4]])),.7801]
out['former']=float(error(q)[0])
# Fixed seed adversarial search. Repeatedly perturb the largest errors, keeping the same gates.
def points(a):
    x,z,ny,az,vy,phi,r=a.T
    return np.c_[x,np.full(len(x),.8),z,vec(ny,az),vec(vy,phi),r]
rng=np.random.default_rng(10288)
lo=np.array([-1.27,-.635,.995,-np.pi,.25,-np.pi,.775])
hi=np.array([1.27,.635,1,np.pi,1,np.pi,.825])
a=rng.uniform(lo,hi,(8192,7))
for step in range(24):
    z=points(a)
    e=error(z)*gates(z)[1]
    elite=a[np.argsort(e)[-128:]]
    if step<23:
        noise=rng.standard_normal((63,len(elite),7))*(hi-lo)*.1*.73**step
        a=np.vstack([elite,(elite+noise).reshape(-1,7).clip(lo,hi)])
out['search']={'maximum':float(e.max()),'point':z[e.argmax()].tolist()}
counts=json.loads((here.parent/'independent/B.json').read_text())['all']
old,both,new=counts['counts']
out['archivedBudget']=(2*new-6*both)/counts['original']
print(json.dumps(out,allow_nan=False,indent=2))
