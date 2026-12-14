"""CPU-only. From the repo root run python3 -B tasks/render-sustained-20261212/factor/gloss.py.
Use the archived B3 surface inputs and masks. No texture, raster, fast-math or timing emulation.
"""
import json
from pathlib import Path
import sys
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'deep'))
from inputs import scenes, buf

pi = 3.14159265
area = 6.45159980621338
root = Path('output/render-lowdim-20261113/pixel-lowk-r3')
eyes = {r['id']: np.array(r['eye']) for r in json.loads((root/'pixel-fixtures.json').read_text())['records']}


def dot(x, y):
    return (x*y).sum(-1)


def unit(x):
    return x*(1/np.sqrt(dot(x, x)))[..., None]


def lamps(near):
    """Y.metal lines 534-539. X columns, increasing Z in pairs, as in quadrature/make.py."""
    f = np.float32
    nx, nz = (8, 4) if near else (2, 2)
    return np.array([(f(2.54)*((2*i+1)/nx-1), 3, f(s*.635)+f(.635)*((2*j+1)/nz-1))
                     for i in range(nx) for s in (-1, 1) for j in range(nz)], dtype='f')


def visibility(p, l, r2, mask, balls):
    """Apply the archive mask to the exact ball slots, in order. No cone shortcut needed."""
    vis = np.ones_like(r2)
    for j, (x, z, h, w) in enumerate(balls):
        active = (mask & (1 << j)) != 0
        if w <= 0 or not active.any():
            continue
        c = np.array([x, .8+h, z], 'f') - p[active]
        t = dot(c, l[active])
        width = np.maximum(1e-6, np.sqrt(np.float32(area/(32*pi)))*t/np.sqrt(r2[active]))
        d = np.sqrt(np.maximum(0, dot(c, c)-t*t))
        lo, hi = .028575-width, .028575+width
        s = np.clip((d-lo)/(hi-lo), 0, 1)
        block = 1-s*s*(3-2*s)
        vis[active] *= np.where((t>0) & (t*t<r2[active]), 1-min(1, w/.85)*block, 1)
    return vis


def pairs(a):
    # Explicit paired reduction, no fast-math reassociation.
    s = np.zeros((len(a), 2), a.dtype)
    for i in range(0, a.shape[1], 2):
        s += a[:, i:i+2]
    return s.sum(1)


def compare(x, near, mask=None, balls=None):
    p, n, v, rough = x[:, None, :3], unit(x[:, None, 4:7]), unit(x[:, None, 8:11]), x[:, None, 11]
    u = np.maximum(.01, rough*rough)
    A = u*u
    d = lamps(near)-p
    r2 = dot(d, d)
    l = unit(d)
    h = unit(v+l)
    m0 = dot(n, l)
    m = np.maximum(.001, m0)
    nv = np.maximum(.001, dot(n, v))
    den = np.maximum(0, dot(n, h))**2*(A-1)+1
    F = .012+.988*(1-np.maximum(0, dot(v, h)))**5
    weight = (12.96944123374527/pi)*np.maximum(0, m0)*np.maximum(0, l[:, :, 1])/r2*(area/(32 if near else 4))
    vis = visibility(p, l, r2, mask, balls) if near and mask is not None else 1
    K = lambda t: t+np.sqrt(A+(1-A)*t*t)
    scale = (A/pi/K(nv))[:, 0]
    D = A/(pi*den*den)
    old = pairs(weight*vis*D*F/K(m))/K(nv)[:, 0]
    merged = pairs(weight*vis*F/(den*den*K(m)))*scale

    # Scaled secant x = k*(u+(1-u)*m), one Newton step to estimate sqrt(A+(1-A)*m*m).
    # Reciprocal of the new light-side denominator is 2*x/Q. Pull 2*A/pi/K(nv) outside.
    k = .86+.14*u
    c, b = k*u, k*(1-u)
    q0, q1, q2 = c*c+A, 2*c*(1+b), b*b+2*b+1-A
    Q = (q2*m+q1)*m+q0
    ratio = 2*(c+b*m)*K(m)/Q
    assert Q.min() > 0
    approx = pairs(weight*vis*F*(c+b*m)/(den*den*Q))*(2*scale)
    # Unoccluded sum of absolute directional discrepancies, separate from rounding of reduction.
    envelope = (abs(1-ratio.astype(float))*(weight*D*F/K(m)/K(nv))).sum(1)
    return old, abs(merged-old), abs(approx-old), envelope


def groups(name, raw, near, mask, slots):
    """Estimate the Y fallback subset separately. Double precision planes, diagnostic input slots."""
    p, n, v, r = raw[:, :3], unit(raw[:, 4:7]), unit(raw[:, 8:11]), raw[:, 11]
    ok = ((abs(p[:, 1]-.8)<2e-5) & (abs(p[:, 0])<=1.27) & (abs(p[:, 2])<=.635)
          & (n[:, 1]>=.985) & (abs(r-.8)<=.05) & (v[:, 1]>=.05) & (dot(n, v)>.001)
          & (np.linalg.norm(p-eyes[name], axis=1)>=.5) & (1-n[:, 1]+4*(r-.8)**2<=.015))
    ix = np.flatnonzero(ok & near)
    a = p[ix]
    H = 3-a[:, 1]
    q = np.sqrt(area/(32*pi))
    for slot, (x, z, h, w) in enumerate(slots.astype(float)):
        if w<=0:
            continue
        assert abs(x)<=2.54 and abs(z)<=1.27 and np.float32(.028575)<=h<=2.2
        y = .8+h-a[:, 1]
        rad = .028576+q*np.clip((y+.028576)/(H-q), 0, 1)+64*2**-23*np.hypot(3, .635)
        for s in (-1, 1):
            inside = (mask[ix] & (1 << slot)) != 0
            for d, center, extent in [(x-a[:, 0], -a[:, 0], .875*2.54), (z-a[:, 2], s*.635-a[:, 2], .75*.635)]:
                lo, hi = center-extent, center+extent
                inside &= (y*lo-H*d<=rad*np.hypot(lo, H)) & (H*d-y*hi<=rad*np.hypot(hi, H))
            ok[ix[inside]] = False
    return ~ok


def summarize(rows):
    near, r, old, ref, exact, rational, env = rows[:, 1:].T
    return dict(points=len(rows), rays=int(len(rows)*8+56*near.sum()), roughness=[r.min(), r.max()],
                red_max=old.max(), reference_delta_max=ref.max(), merged_delta_max=exact.max(),
                rational_delta_p99=np.quantile(rational, .99), rational_delta_max=rational.max(),
                unoccluded_envelope_max=env.max())


def archive():
    result, rows = {}, []
    peak = 0
    for name, raw, index, bed, balls, y in scenes():
        slots = np.frombuffer(buf(root/name/'balls.bin'), '<f4').reshape(-1, 4)
        mask = y[:, 7].astype(int)
        near = y[:, 3]==1
        fallback = groups(name, raw, near, mask, slots)
        assert np.all((raw[:, 11]>=.75) & (raw[:, 11]<=1))
        parts = []
        for flag in (False, True):
            ix = np.flatnonzero(near==flag)
            old, exact, rational, env = compare(raw[ix].astype('f'), flag, mask[ix], slots)
            parts.append(np.c_[fallback[ix], near[ix], raw[ix, 11], old, abs(old-y[ix, 12]), exact, rational, env])
            if rational.max()>peak:
                peak = rational.max()
                i = ix[rational.argmax()]
                result['worst'] = dict(scene=name, sample=int(i), pixel=int(index[i]), near=flag,
                                       estimated_fallback=bool(fallback[i]), input=raw[i].tolist())
        result[name] = summarize(np.vstack(parts))
        rows.extend(parts)
    a = np.vstack(rows)
    result['all'] = summarize(a)
    result['estimated_fallback'] = summarize(a[a[:, 0]==1])
    result['estimated_fallback_64'] = summarize(a[(a[:, 0]==1) & (a[:, 1]==1)])
    assert result['all']['reference_delta_max'] < 1e-6
    return result


def bounds():
    # For 0<=m<=1 the ratio (u+(1-u)*m)/sqrt(A+(1-A)*m*m) lies between 1 and
    # sqrt(2/(1+u)), extremum at m=u/(1+u). k*sqrt(2/(1+u)) decreases with u.
    # For z=x/sqrt(...), relative loss <= (z-1)^2/(1+z*z) for every direction.
    u = .75**2
    k = .86+.14*u
    t = [k, k*np.sqrt(2/(1+u))]
    loss = max((z-1)**2/(1+z*z) for z in t)
    return dict(real_relative_loss_bound=loss, sufficient_red_for_1e_4=1e-4/loss)


def stress():
    # The synthetic samples are independent of the archive. Include an out-of-domain smooth surface.
    rng = np.random.default_rng(92319)
    x = np.zeros((32768, 12), 'f')
    x[:, :3] = rng.uniform([-1.42, .75, -.8], [1.42, .9, .8], (len(x), 3))
    n, v = rng.normal(size=(2, len(x), 3))
    n[:, 1] = abs(n[:, 1])
    v[:, 1] = rng.uniform(.001, .3, len(x))
    x[:, 4:7], x[:, 8:11] = unit(n), unit(v)
    x[::2, 4:7] = [0, 1, 0]
    rows = {}
    for r in [.75, .48]:
        x[:, 11] = r
        for near in [False, True]:
            old, exact, rational, env = compare(x, near)
            rows[f'r{r}_directions{64 if near else 8}'] = dict(
                points=len(x), red_max=float(old.max()), rational_delta_max=float(rational.max()),
                over_1e_4=int((rational>1e-4).sum()), argmax=x[rational.argmax()].tolist())
    return rows


if __name__ == '__main__':
    print(json.dumps(dict(archive=archive(), domain=bounds(), synthetic=stress()), indent=2, allow_nan=False))
