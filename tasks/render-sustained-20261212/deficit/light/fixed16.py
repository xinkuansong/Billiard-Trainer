"""Offline fixed-world anchor and dense angular blocks, run with -B from repository root."""
from pathlib import Path
import sys,json
import numpy as np
root=Path(__file__).resolve().parents[2]/'radiance'
sys.path[:0]=[str(root),str(root/'light')]
import surface15 as src
from surface15 import ext,kron,chebvander,fourier,unit
from sources import sealed

def packed():
    def load(k,t):
        return np.frombuffer(sealed(k+'.bin','711fa3b7875140018bdf672761b26499'),t)
    a,b,c,d=load('value','<f4'),load('index','<u2'),load('row','<u2').reshape(-1,2),load('range','<u2')
    v=np.zeros((96,384,20))
    j=0
    for i in range(20):
        for k,m in c[d[i]:d[i+1]]:
            v[k,b[j:m],i]=a[j:m]
            j=int(m)
    assert np.count_nonzero(v)==8192 and j==8192
    return v

def inputs():
    yield from src.inputs()
    for i,q in enumerate([[0,.885,.32],[0,.93,-.47],[0,1.02,.22],[1e-5,.96,0],[-1e-5,.97,.37],[.12,.89,0],[-.55,.918,.25],[1.75,1.075,-.7]]):
        e=np.array(q)
        yield 'axis',str(i),e,src.stress(e,617883+i)
    rng=np.random.default_rng(62316)
    for i,e in enumerate(rng.uniform([-1.9,.86,-.97],[1.9,1.15,.97],(12,3))):
        yield 'extra',str(i),e,src.stress(e,812816+i)

def knots(n,alpha):
    t=np.linspace(-1,1,n)
    return t+alpha*t*(1-t*t)

def weights(x,n,k,alpha):
    t=knots(n,alpha)
    left=np.clip(np.searchsorted(t,x)-k//2,0,n-k)
    j=left[:,None]+np.arange(k)
    B=np.zeros((len(x),n))
    for i in range(k):
        ti=t[j[:,i,None]]
        tj=t[j[:,np.arange(k)!=i]]
        B[np.arange(len(x)),left+i]=np.prod((x[:,None]-tj)/(ti-tj),axis=1)
    np.testing.assert_allclose(B.sum(1),1,atol=1e-10)
    np.testing.assert_allclose(B@t,x,atol=1e-10)
    return B.astype('f')

def anchors(a,n,alpha):
    x,z=[t.ravel() for t in np.meshgrid(knots(2*n+1,alpha),knots(n+1,alpha))]
    p=np.c_[x*ext[0],0*x+.8,z*ext[1]]
    C=kron(chebvander(x,11),chebvander(z,7))
    return p,(C@a.reshape(96,-1)).reshape(len(p),384,20).astype('f')

def evaluate(eye,model):
    p,c=model
    v=unit(eye-p)
    t=np.arccos(v[:,1])*4/np.pi-1
    f=np.arctan2(v[:,2],v[:,0])
    E=kron(chebvander(t,11),fourier(f))
    return (E[:,None,:].astype('f')@c)[:,0,:]

def interp(eye,p,n,y,k,power,alpha):
    q,_,_=src.points(eye)
    X=weights(q[:65,0]/ext[0],2*n+1,k,alpha)
    Z=weights(q[::65,2]/ext[1],n+1,k,alpha)
    a=y*(np.sum((eye-p)**2,axis=1,keepdims=True)**power).astype('f')
    a=(X@a.reshape(n+1,2*n+1,20)).reshape(n+1,-1)
    a=(Z@a).reshape(len(q),20)
    a/=np.sum((eye-q)**2,axis=1,keepdims=True)**power
    a[:,0]=np.exp(a[:,0])
    a[:,1:]*=a[:,:1]
    return a.astype(float)
def run():
    a=packed()
    src.candidate=lambda p,v,m,r:m
    tests={}
    models={(n,alpha):anchors(a,n,alpha) for n in (10,12,14,16) for alpha in (0,.15,.3)}
    for label,key,e,x in inputs():
        if label=='extra':break
        ref=src.truth(x,src.L8)
        for (n,alpha),model in models.items():
            y=evaluate(e,model)
            for k,power in [(6,0)]:
                q=interp(e,model[0],n,y,k,power,alpha)
                ans=src.estimate(e,x,q,None,False)
                err=abs(ref-ans)
                tag=f'{n}-{alpha}'
                r=tests.setdefault(tag,dict(n=0,over=0,peak=0))
                r['n']+=len(x);r['over']+=int((err>1e-4).sum())
                if err.max()>r['peak']:r.update(peak=err.max(),key=label+key,eye=e.tolist())
    print(json.dumps(tests))
if __name__=='__main__':run()
