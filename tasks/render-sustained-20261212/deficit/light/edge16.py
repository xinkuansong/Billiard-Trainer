"""Concentrate deterministic samples near the largest held-out error, probe independent material inputs."""
from fixed16 import np,src,packed,anchors,evaluate,interp,json,unit,Path
import sparse15,inspect
def node32():
    text=inspect.getsource(src.estimate)
    assert text.count("corrected.astype('f2')")==1
    space=vars(src).copy()
    exec(text.replace("corrected.astype('f2')","corrected.astype('f4')"),space)
    return space['estimate']
def sample(e,local):
    rng=np.random.default_rng(76016)
    p=rng.uniform([-1.26,.8,-.39],[-.98,.8,.32],(131072,3))
    z=src.material(rng,len(p),True)
    if local:
        p=rng.uniform([-1.16,.8,.09],[-1.00,.8,.13],(len(p),3))
        r=rng.uniform(-1,-.88,len(p))
        t=rng.uniform(np.pi-.55,np.pi+.1,len(p))
        radius=(1-1e-10)*np.sqrt(1-(.985+.01*r*r)**2)
        z=np.c_[radius*np.cos(t),radius*np.sin(t),.05*r]
    n=np.c_[z[:,0],np.sqrt(1-(z[:,:2]**2).sum(1)),z[:,1]]
    v=unit(e-p)
    x=np.c_[p,n,v,z[:,2]+.8]
    return x[((n*v).sum(1)>.001)&(v[:,1]>=.05)&(np.linalg.norm(e-p,axis=1)>=.5)]
def main(local):
    tag=Path(__file__).with_name('blocks16.json')
    e=np.array(json.loads(tag.read_bytes())['tests']['base']['witness']['eye'])
    x=sample(e,local)
    ref=src.truth(x,src.L8)
    a=packed()
    model=anchors(a,16,0)
    p,_,_=src.points(e)
    sparse15.mode='log'
    direct=sparse15.sparse(p,unit(e-p),a.transpose(0,2,1).reshape(96*20,-1).T.copy(),None)
    y=evaluate(e,model)
    q=interp(e,model[0],16,y,6,0,0)
    src.candidate=lambda p,v,m,r:m.copy()
    out=dict(n=len(x),eye=e.tolist(),shader=src.sha)
    for name,c,estimate in [('direct',direct,src.estimate),('fixed',q,src.estimate),
                            ('direct32',direct,node32()),('fixed32',q,node32())]:
        ans=estimate(e,x,c,None,False)
        err=abs(ref-ans)
        i=int(err.argmax())
        out[name]=dict(peak=float(err[i]),over=int((err>1e-4).sum()),witness=x[i].tolist(),
                       truth=float(ref[i]),estimate=float(ans[i]))
    return out
if __name__=='__main__':
    print(json.dumps(dict(area=main(False),focused=main(True)),allow_nan=False,indent=1))
