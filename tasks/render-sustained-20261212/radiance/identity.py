"""Independent direct-light identity and extreme low-eye inputs for G."""
import sys,json
from pathlib import Path
import numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'deep'))
from inputs import scenes

def dot(x,y):return (x*y).sum(-1)
def unit(x):return x/np.sqrt(dot(x,x))[:,None]
def evaluate(q,separate,clamp=True):
    p,n,v,r=q[:,:3],q[:,3:6],q[:,6:9],q[:,9]
    a=r**4;u=dot(n,v);nv=np.maximum(.001,u);d=nv+np.sqrt(a+(1-a)*nv**2)
    total=np.zeros(len(p),q.dtype)
    for sg in [-1,1]:
        for x in [-1,1]:
            for z in [-1,1]:
                if separate:
                    x0=x*1.27-p[:,0];y0=3-p[:,1];z0=(sg+.5*z)*.635-p[:,2]
                    r2=z0*z0+y0*y0+x0*x0
                    ir=1/np.sqrt(r2)
                    m=(z0*n[:,2]+y0*n[:,1]+x0*n[:,0])*ir
                    h2=2*(1+(z0*v[:,2]+y0*v[:,1]+x0*v[:,0])*ir)
                    nh=(u+m)/np.sqrt(h2)
                    if clamp:nh=np.maximum(nh,0)
                    f=1-.5*np.sqrt(h2)
                    total+=m*ir*(.012+.988*f**5)/(r2*(1+(a-1)*nh**2)**2*(m+np.sqrt(a+(1-a)*m**2)))
                else:
                    delta=np.array([1.2699999809265137*x,3,.6349999904632568*(sg+.5*z)])-p
                    l=unit(delta);h=unit(l+v)
                    m=dot(n,l);nl=np.maximum(.001,m)
                    nh=np.maximum(0,dot(n,h));vh=np.maximum(0,dot(v,h))
                    D=a/(np.pi*(1+(a-1)*nh*nh)**2)
                    G=2*nv/d*2*nl/(nl+np.sqrt(a+(1-a)*nl**2))
                    F=.012+.988*(1-vh)**5
                    total+=(12.96944123374527/np.pi)*np.maximum(0,m)*l[:,1]/dot(delta,delta)*(6.45159980621338/4)*D*G*F/(4*nv*nl)
    if separate:total*=(12.96944123374527/np.pi)*(6.45159980621338/4)*(3-p[:,1])*a/(np.pi*d)
    return total
def test(q):
    f=evaluate(q,False)
    diff=np.abs(evaluate(q.astype('f'),True)-f)
    assert np.isfinite(diff).all()
    return dict(n=len(f),maxFloat=float(diff.max(initial=0)),over1e5=int((diff>1e-5).sum()),negativeNV=int((dot(q[:,3:6],q[:,6:9])<0).sum()),
                maxDouble=float(abs(evaluate(q,True)-f).max(initial=0)))
out={}
for name,raw,idx,bed,balls,y in scenes():
    p,n,v,r=raw[:,:3],unit(raw[:,4:7]),unit(raw[:,8:11]),raw[:,11]
    active=(y[:,3]==0)&(n[:,1]>=.94)&(v[:,1]>=0)&(r>=.5)&(abs(p[:,0])<=1.4)&(abs(p[:,2])<=.78)&(abs(p[:,1]-.8)<=.1)
    assert not y[active,7].any()
    out[name]=dict(far=int((y[:,3]==0).sum()),all=len(raw),**test(np.c_[p,n,v,r][active]))
rng=np.random.default_rng(15142)
t=rng.uniform([-.001,-.001,-1,-1,.94,0,.5],[.001,.001,1,1,1,.08,1],(65536,7))
b,c,f,g,ny,vy,r=t.T
def direction(y,a):
    x=np.sqrt(1-y*y)
    return np.c_[x*np.cos(a),y,x*np.sin(a)]
q=np.c_[np.sign(f)*(1.399-abs(b)),.898+c,np.sign(g)*(.779-abs(c)),direction(ny,f*np.pi),direction(vy,g*np.pi),r]
out['grazing']=test(q)
err=abs(evaluate(q,True,False)-evaluate(q,False))
out['missingClamp']=dict(count=int((err>1e-7).sum()),max=float(err.max()),q=q[err.argmax()].tolist())
assert err.max()>0
(here/'identity.json').write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
print(out)
