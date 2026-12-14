"""CPU-only Bernstein enclosure estimate for the residual schemes. No directed rounding."""
import math,json
import numpy as np
from pathlib import Path
from quant14 import params,coords,quantize

def bound(n,fit,coeff):
    t=np.linspace(0.,1.,n+1)
    b=np.stack([math.comb(n,k)*t**k*(1-t)**(n-k) for k in range(n+1)],1)
    inv=np.linalg.inv(b)
    def convert(field):
        return (inv@field.reshape(63,n+1,127,n+1).transpose(0,2,1,3))@inv.T
    u=(np.arange(127)[:,None]+.5+t).ravel()
    v=(np.arange(63)[:,None]+.5+t).ravel()
    x,z=np.meshgrid((u/128-.5)*2.54,(v/64-.5)*1.27)
    x2=x*x;z2=z*z
    a=[np.ones_like(x),z2,x2,z2*z2,x2*z2,x2*x2,z2**3,x2*z2*z2,x2*x2*z2,x2**3]
    q=sum(y*p for y,p in zip(a,params[:,3]))
    den=convert(q)
    assert den.min()>.5
    norm2=0
    from quant14 import sample
    decoded=sample(coeff,u,v)
    for i,m in enumerate((x,1.,z)):
        ref=sum(y*p for y,p in zip(a,params[:,i]))
        est=decoded[...,i]+sum(y*p for y,p in zip(a,fit[:,i]))
        norm2=norm2+(convert((ref-q*est)*m)/den)**2
    return dict(degree=n,minDen=float(den.min()),l2BoundEstimate=float(np.sqrt(norm2.max())),
                condition=float(np.linalg.cond(b)))
def main():
    source=json.loads(Path(__file__).with_name('quant14.json').read_bytes())
    a,_,p=coords(np.arange(128)+.5,np.arange(64)+.5)
    out=dict(cells=63*127,notes=[
        'Centre-to-centre domain only. The field is (N - Q*(fit+bilinear))*[x,1,z]/Q in each cell.',
        'Bidegree <= 9 for quadratic, <= 11 for quartic. In a common Bernstein basis, positive Q coefficients give a convex combination of corresponding vector/denominator coefficient ratios.',
        'Computed in float64 via local interpolation on equidistant nodes. Degree elevation is a consistency check. No directed rounding or Metal error included.'])
    for name,n in [('residual2',9),('residual4',11)]:
        rec=source['modes'][name]
        fit=np.array(rec['fit'])
        coeff,meta=quantize(a-p[:,:,:len(fit)]@fit)
        assert meta['shaRGBA']==rec['shaRGBA']
        estimates=[bound(j,fit,coeff) for j in (n,n+1)]
        assert all(e['l2BoundEstimate']>=rec['combined']['innerL2'][-1]-1e-10 for e in estimates)
        out[name]=estimates
    print(json.dumps(out,indent=2))
if __name__=='__main__':
    main()
