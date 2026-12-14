"""CPU mathematical audit. Run at repo root with python3 -B; results to stdout."""
import json
import sys
from pathlib import Path
import numpy as np

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/'region'))
import joint13 as j
from gloss import dot, unit, area, pi, lamps
R = .028575
K = np.float32(np.sqrt(np.float32(area/(32*pi))))
L = lamps(True)
assert np.all(L[:,2].reshape(8,8) == L[:8,2])
assert np.array_equal(L[:4,2],-L[7:3:-1,2])


def masks(p,c):
    """Two quadratic bounds on each of eight lamp sections; z is world lamp Z."""
    x,y,z = c.T[:,:,None]
    h = 3-p[:,1:2]
    a = L[::8,0]-p[:,0:1]
    b = x*a+y*h-z*p[:,2:3]
    m = a*a+h*h+p[:,2:3]**2
    c2 = dot(c,c)[:,None]
    # Expand near-tangent radii to cover the minimum width and rounding.
    def poly(r,s):
        u = c2-r*r
        t = 1+K*K/(h*h) if s==1 else 1.
        A = u-t*z*z
        B = -2*(u*p[:,2:3]+z*(t*b+s*r*K))
        C = u*m-b*(t*b+2*s*r*K)
        w = L[4:8,2]
        even = A[:,:,None]*(w*w)+C[:,:,None]
        odd = B[:,:,None]*w
        return np.concatenate([(even-odd)[:,:,::-1],even+odd],axis=2).reshape(-1,64)
    outer = poly(R+1e-5,1)
    inner = poly(R-1e-5,-1)
    proj = (b[:,:,None]+z[:,:,None]*L[:8,2]).reshape(-1,64)
    assert (c2<.20**2).all() and (h>=2.19).all()
    clear = (proj < -1e-6) | (outer>1e-6)
    full = (proj > 1e-6) & (inner < -1e-6)
    assert not np.any(full&clear)
    return full,~(full|clear)


def shape(t):
    return t.reshape(-1,32,2).any(2)


def test(args):
    p,n,v,r,balls,mask,eye = args
    d = L-p[:,None]
    r2,l = dot(d,d),unit(d)
    truth = j.visibility(p[:,None],l,r2,mask,balls)
    dark = np.zeros_like(truth,bool)
    possible = np.zeros_like(dark)
    hit = np.zeros_like(truth,int)
    darkest = np.ones_like(truth)
    partial = []
    jobs = pairs = 0
    for k,(x,z,h,w) in enumerate(balls):
        idx = np.flatnonzero((mask & (1<<k))!=0)
        if not len(idx) or w<=0:
            continue
        c = np.array([x,.8+h,z],'f')-p[idx]
        f,u = masks(p[idx].astype('f'),c.astype('f'))
        alpha = min(1.,w/.85)
        if alpha==1:
            dark[idx] |= f
        possible[idx] |= f|u
        jobs += u.size
        pairs += int(shape(u).sum())
        partial.append((idx,c,alpha,f,u))
        # Independent audit of every classified ray, including masked overlaps.
        ray = j.synthetic_vis(p[idx,None],l[idx],r2[idx],c+p[idx])
        assert np.all(ray[f]==0) and np.all(ray[~(u|f)]==1)
        hit[idx] += ray<1
        darkest[idx] = np.minimum(darkest[idx],1-alpha*(1-ray))
    # Re-evaluate only uncertain rays outside the opaque union, in slot order.
    got = (~dark).astype(float)
    uncertain = evals = 0
    for idx,c,alpha,f,u in partial:
        uncertain += int(u.sum())
        if alpha!=1:
            row,col = np.nonzero(f & ~dark[idx])
            got[idx[row],col] *= 1-alpha
        row,col = np.nonzero(u & ~dark[idx])
        evals += len(row)
        pos = idx[row]
        t = dot(c[row],l[pos,col])
        width = np.maximum(1e-6,K*t/np.sqrt(r2[pos,col]))
        dist = np.sqrt(np.maximum(0,dot(c[row],c[row])-t*t))
        lo,hi = R-width,R+width
        a = np.clip((dist-lo)/(hi-lo),0,1)
        got[pos,col] *= np.where((t>0)&(t*t<r2[pos,col]),1-alpha*(1-a*a*(3-2*a)),1)
    assert np.allclose(got,truth,rtol=0,atol=2e-7)
    # Use the cheaper side only if it requires fewer two-lane pairs.
    loss,lit = shape(got<1),shape(got>0)
    direct = shape(~dark).sum(1)<shape(possible).sum(1)
    ideal = np.minimum(lit.sum(1),loss.sum(1))
    coeff = np.where(direct[:,None],got,1-got)
    def light(ids,dirs):
        a = r[ids]**4
        ray = l[ids,dirs]
        g = unit(ray+v[ids])
        m = dot(n[ids],ray)
        nv = np.maximum(.001,dot(n[ids],v[ids]))
        D = a/pi/(1+(a-1)*np.maximum(0,dot(n[ids],g))**2)**2
        F = .012+.988*(1-np.maximum(0,dot(g,v[ids])))**5
        smith = lambda s: s+np.sqrt(a+(1-a)*s*s)
        w = 12.96944123374527/pi*(area/32)*np.maximum(0,m)*ray[:,1]/r2[ids,dirs]
        return w,w*D*F/smith(np.maximum(.001,m))/smith(nv)
    i,k = np.nonzero(coeff>0)
    W,S = [np.bincount(i,weights=val*coeff[i,k],minlength=len(p)) for val in light(i,k)]
    w,s = [val.reshape(-1,64) for val in light(*np.indices(got.shape).reshape(2,-1))]
    # Use the original 64-ray denominator (not the 8-ray field).
    x,y,z = p.T
    def fitted(C):
        U = j.basis(x,z,3)@C
        return dot(U[:,:3]*np.c_[x,np.ones_like(x),z],n)/U[:,3]
    disc = fitted(j.discrete)
    A = r**4
    nv = np.maximum(.001,dot(n,v))
    total = j.H['evalField'](j.H['sample'](p,eye,64),n,r)/(nv+np.sqrt(A+(1-A)*nv*nv))
    diffuse = fitted(j.continuous)*np.clip(np.where(direct,W/disc,1-W/disc),0,1)
    spec = np.where(direct,S,np.maximum(0,total-S))
    reference = dot(n,j.exact(x,z,y))*(w*truth).sum(1)/w.sum(1)
    err = abs(diffuse-reference)
    gloss = abs(spec-(s*truth).sum(1))
    contrast = abs((w*(darkest-truth)).sum(1)*dot(n,j.exact(x,z,y))/w.sum(1))
    assert np.isfinite(err+gloss).all() and max(err.max(),gloss.max())<1e-4
    return dict(points=len(p),slot_rays=jobs,uncertain=uncertain,after_union=evals,
                uncertain_pairs=pairs,overlap=int((hit>1).sum()),penumbra=int(((truth>0)&(truth<1)).sum()),
                zero_loss=int((truth==1).all(1).sum()),all_dark=int((truth==0).all(1).sum()),
                direct=int(direct.sum()),ideal_pairs=int(ideal.sum()),loss_pairs=int(loss.sum()),used_pairs=int(shape(coeff>0).sum()),
                peak_negative_minimum=float(contrast.max()),peak_visibility=float(abs(got-truth).max()),peak_diffuse=float(err.max()),
                peak_spec=float(gloss.max()),over=int(((err>1e-4)|(gloss>1e-4)).sum()))


def boundary():
    # Isolate both tangencies with a horizontal offset orthogonal to the selected ray.
    rng = np.random.default_rng(1612)
    q = 24000
    p = rng.uniform([-1.27,.799981,-.635],[1.27,.800019,.635],(q,3))
    k = rng.integers(0,64,q)
    d = (L[k]-p)
    scale = rng.uniform(.02858,.070,q)/d[:,1]
    shift = unit(np.c_[d[:,2],np.zeros(q),-d[:,0]])
    offset = R+rng.choice([-1.,1.],q)*K*scale+rng.uniform(-2e-5,2e-5,q)
    c = scale[:,None]*d+offset[:,None]*shift
    valid = (dot(c,c)<.2**2)&(abs((p+c)[:,0])<1.24)&(abs((p+c)[:,2])<.605)
    p,c,k = p[valid],c[valid],k[valid]
    f,u = masks(p.astype('f'),c.astype('f'))
    row = np.arange(len(p))
    for dtype in (np.float32,np.float64):
        delta = (L[None]-p[:,None].astype(dtype))
        l = unit(delta)
        t = dot(l,c[:,None].astype(dtype))
        width = np.maximum(1e-6,K*t/np.sqrt(dot(delta,delta)))
        dist = np.sqrt(np.maximum(0,dot(c.astype(dtype),c.astype(dtype))[:,None]-t*t))
        assert ((t>0) & (dist<=R-width))[f].all()
        assert ((t<=0) | (dist>=R+width))[~(f|u)].all()
    return dict(points=len(row),rays=int(f.size),target_uncertain=int(u[row,k].sum()),
                full=int(f.sum()),clear=int((~(u|f)).sum()),uncertain=int(u.sum()))


def main():
    groups = {}
    for name,args in j.measured():
        p,n,v,r,b,m,e = args
        if not len(p):
            continue
        group = ('legacy' if not name.startswith(('fp_','low_')) else
                 'dense' if (b[:,3]>0).sum()>5 else 'sparse')
        groups.setdefault(group,[]).append(test(args))
        if name.endswith('sixteen_moment'):
            b = b.copy()
            b[::2,3] = np.linspace(.05,.79,8)
            groups.setdefault('fade',[]).append(test((p,n,v,r,b,m,e)))
    out = {}
    for key,rows in groups.items():
        out[key] = {k:(max if k.startswith('peak') else sum)(z[k] for z in rows) for k in rows[0]}
    parent = json.loads((j.task/'region/joint13.json').read_bytes())['summary']['archive']
    for key,old in [('points','points'),('loss_pairs','original_pairs')]:
        assert sum(val[key] for k,val in out.items() if k!='fade')==parent[old]
    out["boundary"] = boundary()
    print(json.dumps(out,indent=2,allow_nan=False))


if __name__=='__main__':
    main()
