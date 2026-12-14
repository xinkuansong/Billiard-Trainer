"""Offline quantization screen of the W compressed branch. Run from repo root."""
import re, json
import numpy as np
from material14 import ev, manifest, texture, sha

# Use the source polynomial only. Double precision, ideal bilinear, no hardware rounding.
body=(ev/'W.metal').read_text().split('float3 compressed(')[1].split('fragment float4')[0]
lines=re.findall(r'float4\(([^)]+)\)\*\(([^)]+)\)',body)
assert [x[1] for x in lines]==['1.f','z','x','z*z','x*z','x*x','z*z*z','x*z*z','x*x*z','x*x*x']
params=np.array([[float(z.strip('f')) for z in x.split(',')] for x,_ in lines])
assert params.shape==(10,4)

def field(px,pz):
    x,z=px*px,pz*pz
    terms=[np.ones_like(x),z,x,z*z,x*z,x*x,z*z*z,x*z*z,x*x*z,x*x*x]
    v=sum(t[...,None]*p for t,p in zip(terms,params))
    assert v[...,3].min()>0
    return v[...,:3]/v[...,3:],np.stack((px,np.ones_like(px),pz),-1),np.stack(terms[:6],-1)

def quantize(a):
    mn=a.min((0,1)); mx=a.max((0,1))
    # Channels G and B use the nearest sRGB-decoded value. Alpha linear.
    grid=np.arange(256)/255
    srgb=np.where(grid<=.04045,grid/12.92,((grid+.055)/1.055)**2.4)
    quant=np.zeros_like(a)
    data=np.empty((64,128,4),'u1')
    data[:,:,0]=texture(136,0)[:,:,0]
    for k,i in enumerate((1,3,2)):
        values=mn[k]+(mx[k]-mn[k])*(grid if i==3 else srgb)
        code=np.searchsorted((values[:-1]+values[1:])*.5,a[...,k])
        data[...,i]=code
        quant[...,k]=values[code]
    assert data.nbytes==32768 and np.array_equal(data[...,0],texture(136,0)[...,0])
    return quant,dict(minimum=mn.tolist(),maximum=mx.tolist(),shaRGBA=sha(data.tobytes()))

def coords(u,v):
    x,z=np.meshgrid((u/128-.5)*2.54,(v/64-.5)*1.27)
    return field(x,z)

def axis(t,n):
    a=np.clip(t-.5,0,n-1)
    i=np.floor(a).astype(int)
    return i,np.minimum(i+1,n-1),(a-i)[:,None]

def sample(a,u,v):
    i,j,s=axis(u,128)
    p,q,t=axis(v,64)
    line=a[:,i]*(1-s)+a[:,j]*s
    return line[p]*(1-t[:,None,:])+line[q]*t[:,None,:]

def main():
    u,v=np.arange(1025)/8,np.arange(513)/8
    ref,m,poly=coords(u,v)
    a,mc,pc=coords(np.arange(128)+.5,np.arange(64)+.5)
    expected=ref*m
    inner=np.s_[4:-4,4:-4]
    out=dict(source=manifest["W.metal"],samples=int(u.size*v.size),
             notes=["W compressed branch before color, shadow and AO. No horizon or derivatives.",
                    "R = original sRGB AO bytes. G/B = sRGB X/Z components and A = linear Y, each with a constant affine decode.",
                    "Direct stores the complete vector. Folded stores the vector before [px,1,pz]. Residual subtracts least squares basis 1,z²,x² then optional z⁴,x²z²,x⁴ before quantization, adds back at the pixel.",
                    "Ideal bilinear, clamp, float64. 1/8 texel grid including endpoints. Inner excludes outer half texel in each axis.",
                    "absY = absolute irradiance error for n=up. L2 = vector norm, a conservative bound for each unit normal at that point. Percentiles p50,p99,max. No GPU measurements."],modes={})
    for name,k in [('direct',-1),('folded',0),('residual2',3),('residual4',6)]:
        if k>0:
            fit=np.linalg.lstsq(pc[:,:,:k].reshape(-1,k),a.reshape(-1,3),rcond=None)[0]
            residual=a-pc[:,:,:k]@fit
        else:
            residual=a*mc if k<0 else a
        decoded,meta=quantize(residual)
        def restore(x):
            vec=sample(x,u,v)
            if k>0: vec+=poly[:,:,:k]@fit
            return vec if k<0 else vec*m
        exact=restore(residual)
        recovered=restore(decoded)
        for label,d in (('filter',exact-expected),('quantization',recovered-exact),('combined',recovered-expected)):
            y=np.abs(d[...,1]); norm=np.linalg.norm(d,axis=2)
            def stats(a):return np.percentile(a,[50,99,100]).round(10).tolist()
            meta[label]=dict(absY=stats(y),L2=stats(norm),innerAbsY=stats(y[inner]),innerL2=stats(norm[inner]))
        if k>0: meta['fit']=fit.tolist()
        out['modes'][name]=meta
    print(json.dumps(out,indent=2))

if __name__=='__main__':
    main()
