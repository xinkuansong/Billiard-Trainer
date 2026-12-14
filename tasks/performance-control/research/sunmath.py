"""Numerical crosscheck of SUN with real soft shadows, independent of device tests.
Run from the repository root. This does not emulate fast math or SceneKit.
"""
from pathlib import Path
import sys,json,hashlib
import numpy as np
if not __debug__:raise RuntimeError("Assertions required")
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parents[1]/'render-sustained-20261212/clear21'))
from check21 import scenes,unit,dot,pi,area,guard,arc
from gloss import buf,root
from kernel11 import cone
def shadow(d,sphere,p):
    # Exact inputs to each of the 64 filters in both formulations.
    length2=dot(d,d)
    ray=d/np.sqrt(length2)[...,None]
    offset=sphere[:,None,[0,2,1]]-p
    offset[:,:,1]=(.8+sphere[:,2])[:,None]-p[:,:,1]
    t=dot(offset,ray)
    filt=np.maximum(1e-6,np.sqrt(np.asarray(area/(32*pi),dtype=d.dtype))*t/np.sqrt(length2))
    radial=np.sqrt(np.maximum(0.,dot(offset,offset)-t*t))
    q=np.clip((radial-(.028575-filt))/((.028575+filt)-(.028575-filt)),0,1)
    opacity=np.minimum(1.,sphere[:,3:4]/.85)
    return np.where((t>0)&(t*t<length2),1-opacity*(1-q*q*(3-2*q)),1)
def run(raw,ball):
    p=raw[:,None,:3];v=unit(raw[:,None,8:11]);n=unit(raw[:,None,4:7])
    nv=np.maximum(.001,dot(n,v))
    a2=np.maximum(.01,raw[:,None,11]**2)**2
    tint=np.asarray([1,.985,.96],dtype=raw.dtype)
    samples=np.array([(2.54*(2*(x+.5)/8-1),3,.635*side+.635*(2*(z+.5)/4-1))
                    for side in [-1,1] for x in range(8)for z in range(4)],dtype=raw.dtype)
    d=samples-p
    V=shadow(d,ball,p)
    r=dot(d,d)
    ray=d/np.sqrt(r)[...,None]
    half=unit(ray+v)
    nl=dot(n,ray)
    assert nl.min()>.001 and (V>=0).all() and (V<=1).all()
    # Parent path: all three channels independently, including the denominator clamp.
    nh=np.maximum(0,dot(n,half));vh=np.maximum(0,dot(v,half))
    den=nh*nh*(a2-1)+1
    D=a2/(pi*den*den)
    G=(2*nv/(nv+np.sqrt(a2+(1-a2)*nv*nv)))*(2*nl/(nl+np.sqrt(a2+(1-a2)*nl*nl)))
    F=.012+.988*(1-vh)**5
    W=tint*(12.96944123374527/pi)*nl[...,None]*ray[:,:,1,None]/r[...,None]*(area/32)
    assert W.min()>1e-6
    accum=lambda x:np.cumsum(x,axis=1)[:,-1]
    oldRatio=accum(W*V[...,None])/np.maximum(accum(W),1e-6)
    oldE=arc(raw,False)[:,None]*tint*oldRatio
    oldS=accum(W*V[...,None]*D[...,None]*G[...,None]*F[...,None]/(4*nv*nl)[...,None])
    # Candidate: one scalar visibility-weighted sum, neutral sum and specular sum.
    x,H,z=d.transpose(2,0,1)
    inv=1/np.sqrt(r)
    contract=lambda t:(t[:,:,0]*x+t[:,:,1]*H+t[:,:,2]*z)*inv
    nl,vl,vv=contract(n),contract(v),dot(v,v)
    ih=1/np.sqrt(1+vv+2*vl)
    nh=np.maximum(0,(nl+dot(n,v))*ih)
    u=1-np.maximum(0,(vl+vv)*ih);u2=u*u
    F=.012+.988*u2*u2*u
    den=1+(a2-1)*nh*nh
    smith=lambda y:y+np.sqrt(a2+(1-a2)*y*y)
    w=nl*inv/r
    newRatio=(accum(w*V)/accum(w))[:,None]
    newE=arc(raw,True)[:,None]*tint*newRatio
    k=(12.96944123374527/pi)*(area/32)*H[:,0:1]*a2/(pi*smith(nv))
    newS=tint*(k*accum(w*V*F/(den*den*smith(nl)))[:,None])
    return dict(ratio=float(abs(newRatio-oldRatio).max()),diffuse=float(abs(newE-oldE).max()),
              specular=float(abs(newS-oldS).max()),minWeight=float(W.min()),
              shaded=int((V.min(1)<1).sum()),partial=int(((V>0)&(V<1)).any(1).sum()))
def assess(x,bs):
    record={'n':len(x)}
    if len(x)==0:return record
    for dtype in ('f8','f4'):
        parts=[run(x[j:j+1024].astype(dtype),bs[j:j+1024].astype(dtype))for j in range(0,len(x),1024)]
        record[dtype]={k:(sum if k in ('shaded','partial')else min if k=='minWeight' else max)(p[k] for p in parts) for k in parts[0]}
    return record
def main():
    data={}
    for name,x,idx,bed,_,y in scenes():
        slots=np.frombuffer(buf(root/name/'balls.bin'),'<f4').reshape(-1,4)
        mask=y[:,7].astype(np.int64)
        take=guard(x)&(y[:,3]==1)&(mask>0)&((mask&(mask-1))==0)
        sel=x[take]
        m=mask[take]
        active=cone(sel[:,:3],m,slots)
        ball=slots[np.log2(m[active]).astype(int)]
        assert (ball[:,3]>0).all()
        data[name]=assess(sel[active],ball)
        data[name]['archived']=len(x)
    # Synthetic cases: nearly grazing view, ball-height changes, distant
    # receivers, opacity ramp and roughness extremes. Not a coverage estimate.
    rng=np.random.default_rng(20261214)
    n=32768
    x=rng.standard_normal((n,12))
    x[:,0]=rng.uniform(-2.54,2.54,n)
    x[:,1]=rng.uniform(0,.9,n)
    x[::2,1]=.8
    x[:,2]=rng.uniform(-1.27,1.27,n)
    x[:,5]=5
    x[:,9]=10**rng.uniform(-8,0,n)
    x[:,11]=rng.uniform(.5,1,n)
    x[::3,11]=.5
    x[1::3,11]=1
    b=np.c_[x[:,0]+rng.uniform(-.05,.05,n),x[:,2]+rng.uniform(-.05,.05,n),
            rng.uniform(.028575,.4,n),rng.uniform(0,.85,n)]
    b[::2,2]=.028575
    b[::3,3]=.85
    keep=guard(x)&(abs(b[:,0])<=2.54)&(abs(b[:,1])<=1.27)
    data['synthetic']=assess(x[keep],b[keep])
    result=dict(formulaSHA=hashlib.sha256((here/'sun.metal').read_bytes()).hexdigest(),records=data)
    print(json.dumps(result,indent=2))
if __name__=='__main__':main()
