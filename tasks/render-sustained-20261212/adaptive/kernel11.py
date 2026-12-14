"""CPU diagnostics. Run from repo root using python3 -B tasks/render-sustained-20261212/adaptive/kernel11.py.
Compare homogeneous GGX, the combined kernel fit, and a separate squared penumbra test.
No GPU scheduling, shader fast math, display or timing emulation.
"""
import json
import sys
from pathlib import Path
import numpy as np
from numpy.polynomial import Polynomial

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'factor'))
from gloss import area, buf, dot, groups, lamps, pairs, pi, root, scenes, unit, visibility


# Frozen constants in ascending powers of q. The last four values encode the denominator.
coef = np.array([-1.58730904478e-7, 3.06283632584e-5, .00795652847937, -.0244569299716,
                 .0329653680073, .0137000734508, .223297779137, .138657471723, 1], 'f')


def fit():
    # Fit only the combined analytic function, independently of all archived scenes.
    q = np.linspace(.02, 1, 20001)
    x = q-.5
    y = q*q*(.012+.988*(1-np.sqrt(q))**5)
    V = np.vander(x, 5, True)
    U = np.vander(x, 4, True)
    M = np.c_[V/y[:, None], -U[:, 1:]]
    w = np.ones_like(x)
    for i in range(9):
        p = np.linalg.lstsq(M*w[:, None], w, rcond=None)[0]
        r, s = V@p[:5], 1+U[:, 1:]@p[5:]
        err = abs(r/s/y-1)
        w *= np.sqrt(err/err.max()+.001)
        w /= w.max()
    P = Polynomial(p[:5])(Polynomial([-.5, 1]))
    Q = Polynomial(np.r_[1, p[5:]])(Polynomial([-.5, 1]))
    z = np.r_[P.coef, Q.coef]/Q.coef[-1]
    assert np.allclose(z, coef, rtol=2e-5, atol=1e-11)
    return z


def kernel_range():
    # With u=sqrt(q), extrema of the real ratio are roots of A'B-AB' plus endpoints.
    u = Polynomial([0, 1])
    A = Polynomial(coef[:5].astype(float))(u*u)
    B = Polynomial(coef[5:].astype(float))(u*u)*(u**4)*(.012+.988*(1-u)**5)
    roots = (A.deriv()*B-A*B.deriv()).roots()
    critical = np.r_[np.sqrt(.02), [x.real for x in roots if abs(x.imag)<1e-7 and np.sqrt(.02)<x.real<1], 1]
    peak = np.max(abs(A(critical)/B(critical)-1))
    q = np.linspace(.02, 1, 200001, dtype='f')
    y = q.astype(float)**2*(.012+.988*(1-np.sqrt(q.astype(float)))**5)
    fp = np.polyval(coef[4::-1], q)/np.polyval(coef[:4:-1], q)
    # Minimum light elevation from the most distant archived 64-slot centre.
    angle = np.arctan2(2.1, np.hypot(2.2225+1.42, 1.11125+.8))
    qmin = .5*(1-np.cos(angle-np.arcsin(.1)))
    assert qmin>.02 and np.min(coef[5:])>0
    return dict(fitted=fit().tolist(), fp32=coef.tolist(), relative_stationary_max=peak,
                fp32_grid_max=np.max(abs(fp/y-1)), stationary_q=(critical**2).tolist(),
                q_min_geometry=qmin, homogeneous_den_min=qmin*.75**4)


def evaluate(x, near, mask=None, slots=None):
    p, n, v, r = x[:, None, :3], unit(x[:, None, 4:7]), unit(x[:, None, 8:11]), x[:, None, 11]
    A = (r*r)**2
    d = lamps(near)-p
    l = unit(d)
    h = unit(l+v)
    raw = dot(n, l)
    N = dot(n, v)
    denom = 1+(A-1)*np.maximum(0, dot(n, h))**2
    F = .012+.988*(1-np.maximum(0, dot(v, h)))**5
    K = lambda t: t+np.sqrt(A+(1-A)*t*t)
    r2 = dot(d, d)
    vis = visibility(p, l, r2, mask, slots) if mask is not None and near else 1
    w = (12.96944123374527/pi)*np.maximum(0, raw)*l[:, :, 1]/r2*(area/(32 if near else 4))
    light = K(np.maximum(.001, raw))
    view = K(np.maximum(.001, N))[:, 0]
    D = A/(pi*denom*denom)
    old = pairs(w*vis*D*F/light)/view
    q = .5*(1+v[:, :, 0]*l[:, :, 0]+v[:, :, 1]*l[:, :, 1]+v[:, :, 2]*l[:, :, 2])
    t = np.maximum(0, N+raw)
    g = q+(.25*(A-1))*t*t
    scale = A/pi
    P, Q = np.polyval(coef[4::-1], q), np.polyval(coef[:4:-1], q)
    exact = q*q*(.012+.988*(1-np.sqrt(q))**5)
    merged = pairs((w*vis*exact)*scale/(g*g*light))/view
    pred = pairs((w*vis*P)*scale/(g*g*light*Q))/view
    # Envelope over independent visibilities, excluding final accumulation rounding.
    delta = ((w*P*scale/(g*g*light*Q)).astype(float)-(w*D*F/light).astype(float))/view[:, None]
    env = np.maximum(np.maximum(delta, 0).sum(1), np.maximum(-delta, 0).sum(1))
    return np.c_[old, q.min(1), abs(old-merged), abs(old-pred), env]


def guard(x):
    return ((abs(x[:, 0])<=1.42) & (abs(x[:, 2])<=.8) & (x[:, 1]<=.9)
            & (unit(x[:, 8:11])[:, 1]>=-.1) & (x[:, 11]>=.75) & (x[:, 11]<=.9))


def cone(p, mask, slots):
    # Estimate diagnosticGlobalQuality using the original two panel support planes.
    assert ((p[:, 1]>=0) & (p[:, 1]<=.90) & (abs(p[:, 0])<=2.54) & (abs(p[:, 2])<=1.27)).all()
    H = 3-p[:, 1]
    q = np.sqrt(area/(32*pi))
    keep = np.zeros(len(p), bool)
    for i, (x, z, h, w) in enumerate(slots.astype(float)):
        if w<=0:
            continue
        assert abs(x)<=2.54 and abs(z)<=1.27 and np.float32(.028575)<=h<=2.2
        dy = .8+h-p[:, 1]
        rad = .028576+q*np.clip((dy+.028576)/(H-q), 0, 1)+64*2**-23*np.hypot(3, .635)
        for s in (-1, 1):
            hit = (mask & (1 << i)) != 0
            for d, mid, half in [(x-p[:, 0], -p[:, 0], .875*2.54), (z-p[:, 2], s*.635-p[:, 2], .75*.635)]:
                a, b = mid-half, mid+half
                hit &= (dy*a-H*d<=rad*np.hypot(a, H)) & (H*d-dy*b<=rad*np.hypot(b, H))
            keep |= hit
    return keep


def count(safe):
    q = safe.reshape(-1, 4, 2)
    return np.array([q.size, (q!=0).sum(), q.size//2, (q!=0).all(2).sum(),
                     len(q), (q==-1).all((1, 2)).sum(), (q==1).all((1, 2)).sum()])


def shadow(raw, mask, slots):
    # Cone only decides whether to enter a loop. Every active slot in the mask remains.
    ix = cone(raw[:, :3], mask, slots)
    p = raw[ix, None, :3].astype('f')
    d = lamps(True)-p
    r2, l = dot(d, d), unit(d)
    acc = []
    for i, (x, z, h, w) in enumerate(slots):
        k = (mask[ix] & (1 << i)) != 0
        if w<=0 or not k.any():
            continue
        c = np.array([x, .8+h, z], 'f')-p[k]
        t = dot(l[k], c)
        tt = t*t
        width = np.maximum(1e-6, np.sqrt(np.float32(area/(32*pi)))*t/np.sqrt(r2[k]))
        d2 = np.maximum(0, dot(c, c)-tt)
        inside = (t>0) & (tt<r2[k])
        lo, hi = .028575-width, .028575+width
        dist = np.sqrt(d2)
        true = np.where(~inside | (dist>=hi), 1, np.where(dist<=lo, -1, 0))
        safe = np.where(~inside | (d2>hi*hi+1e-9), 1, np.where((lo>0) & (d2<lo*lo-1e-9), -1, 0))
        assert np.all((true==safe) | (safe==0))
        # Second row deliberately optimistic. Drop all columns for which every ray is
        # proven clear. This is not the exact dispatched J mask.
        full = safe.reshape(-1, 8, 8)
        acc.append([count(safe), count(full[(full!=1).any(2)])])
    return np.sum(acc, axis=0), int(ix.sum())


def stats(t):
    return dict(points=len(t), q_min=float(t[:, 1].min()), red_max=float(t[:, 0].max()),
                exact_max=float(t[:, 2].max()), fit_max=float(t[:, 3].max()),
                fit_p99=float(np.quantile(t[:, 3], .99)), over=int((t[:, 3]>1e-4).sum()),
                independent_visibility_envelope=float(t[:, 4].max()))


def archive():
    out, shadows, rows = {}, [], []
    cone_points = 0
    for name, raw, k, bed, _, y in scenes():
        near = y[:, 3]==1
        slots = np.frombuffer(buf(root/name/'balls.bin'), '<f4').reshape(-1, 4)
        mask = y[:, 7].astype(int)
        fb = groups(name, raw, near, mask, slots)
        assert guard(raw.astype('f')).all()
        counts, active = shadow(raw[near], mask[near], slots)
        shadows.append(counts)
        cone_points += active
        parts = []
        for j in [0, 1]:
            i = near==j
            data = evaluate(raw[i].astype('f'), j, mask[i], slots)
            parts.append(np.c_[data, fb[i], near[i], abs(data[:, 0]-y[i, 12])])
        row = np.vstack(parts)
        rows.append(row)
        out[name] = stats(row)
    a = np.vstack(rows)
    out.update(all=stats(a), fallback=stats(a[a[:, 5]>0]), fallback64=stats(a[(a[:, 5]*a[:, 6])>0]),
               reference_max=a[:, 7].max(), rays=int((8+56*a[:, 6]).sum()))
    assert out['reference_max']<1e-6
    keys = ['rays', 'classified', 'pairs', 'classified_pairs', 'columns', 'full_columns', 'clear_columns']
    out['penumbra'] = dict(estimated_cone_points=cone_points, **{
        title:dict(zip(keys, counts.tolist())) for title, counts in zip(
            ['after_cone', 'optimistic_no_clear_columns'], np.sum(shadows, axis=0))})
    return out


def pressure(N,seed,vy,r):
    rng=np.random.default_rng(seed)
    x=np.zeros((N,12),'f')
    x[:,:3]=rng.uniform([-1.42,.75,-.8],[1.42,.9,.8],(N,3))
    x[::2,1]=.9
    v=rng.uniform(-np.pi,np.pi,N)
    x[:,8:11]=np.column_stack((np.cos(v)*np.sqrt(1-vy*vy),np.full(N,vy),np.sin(v)*np.sqrt(1-vy*vy)))
    n=rng.normal(size=(N,3))
    n[:,1]=abs(n[:,1])
    n[1::3]=[0,1,0]
    n[::3]=unit(x[::3,8:11]+unit(lamps(0)[rng.integers(8,size=len(n[::3]))]-x[::3,:3]))
    x[:,4:7]=unit(n)
    x[:,11]=r
    return x

def stress():
    rows = []
    for vy, r in [(-.1, .75), (0, .75), (-.35, .75), (.3, .38)]:
        x = pressure(32768, 5112, vy, r)
        for near in [False, True]:
            t = evaluate(x, near)
            rows.append(dict(vy=vy, rough=r, near=near, **stats(t), worst=x[t[:, 3].argmax()].tolist()))
    # A raised sphere can have width > radius. Squaring a negative lower endpoint
    # would misclassify this centre-line ray as fully blocked.
    R = .028575
    width = np.sqrt(area/(32*pi))*.5/2.2
    u = (width-R)/(2*width)
    assert 0<u<1
    return dict(pressure=rows, unsafe_square=dict(radius=R, width=width, dist=0,
                original_block=1-u*u*(3-2*u), wrong_block=1))


if __name__ == '__main__':
    print(json.dumps(dict(kernel=kernel_range(), archive=archive(), synthetic=stress()), indent=2, allow_nan=False))
