"""Column rejection and the 64-ray unblocked diffuse denominator. Run from
the repository root with python3 -B. Input hashes checked by factor/penumbra.
No Metal execution. The old five fixtures have measured normals. The separate
five-ball projection has nominal flat normals and includes hidden points.
"""
from pathlib import Path
import json
import sys
import numpy as np

here = Path(__file__).resolve().parent
sys.path[:0] = [str(here.parent / q) for q in ['factor', 'visibility', 'share', 'quadrature']]
import rational
from penumbra import five, archives, lights, R, K, terms, smooth
from shadow import read
import io

GAIN = 12.96944123374527 / 3.14159265 * (6.45159980621338 / 32)
CONDITIONS = dict(
    samples=64, gainPerSample=GAIN, panelHeight=3., nominalY=.8,
    planeTolerance=.00002, xMax=1.27, zMax=.635,
    field='Use existing H domain, shadowPossible and diagnosticGlobalQuality',
    front='n.y*(3-p.y)-dot(n.xz,p.xz)>dot(abs(n.xz),float2(2.54,1.27))+.0001',
    basis='1,z,x,z*z,x*z,x*x[,z*z*z,x*z*z,x*x*z,x*x*x], x=p.x² z=p.z²',
    red='dot(v.xyz,float3(p.x,1,p.z)*n)/v.w, v=sum(coeff* basis)',
    fallback='Use exact directional light outside the admitted domain'
)


def discrete(x, z, y=.8):
    ray = lights-np.stack((x, x*0+y, z), axis=1)[:, None]
    return (GAIN*(3-y)*ray / (ray*ray).sum(2, keepdims=True)**2).sum(1)


def fit(d):
    x, z = rational.grid(53)
    t = discrete(x, z)
    b = rational.basis(x, z, d)
    lhs = np.zeros((len(x), 3, b.shape[1], 4))
    for k, r in enumerate([x, np.ones_like(x), z]):
        lhs[:, k, :, k] = b*r[:, None]
    lhs[:, :, :, 3] = -b[:, None, :]*t[:, :, None]
    y = np.linalg.lstsq(np.delete(lhs.reshape(3*len(x), -1), 3, axis=1),
                        t.flatten(), rcond=None)[0]
    return np.insert(y, 3, 1).reshape(-1, 4).astype('f')


def approx(c, x, z):
    b = rational.basis(x.astype('f'), z.astype('f'), 2 if len(c) == 6 else 3)
    v = b@c
    return v[:, :3]*np.c_[x, x*0+1, z]/v[:, 3:]


def verify(c, d):
    x, z = rational.grid(313)
    t = approx(c, x, z)
    peaks = {}
    for y in [.79998, .8, .80002]:
        ref = np.vstack([discrete(x[k], z[k], y) for k in np.array_split(np.arange(len(x)), 32)])
        peaks[str(y)] = float(np.linalg.norm(t-ref, axis=1).max())
    assert max(peaks.values()) < 7e-5
    return dict(coeff=c.tolist(), lowerQ=rational.lower_bound(c, d), grid313=peaks)

def columns(p, c, dtype):
    # Relax projection distance s but keep the finite Z span of the emitter.
    # min_{s>=0} q + J*s² - 2*B*s + max(0,b-t*s)².
    # The derivative at b/t determines whether the closest Z is the endpoint.
    p = p.astype(dtype)
    d = c.astype(dtype)-p
    dx = np.unique(lights[:, 0]).astype(dtype)-p[:, 0:1]
    H = 3-p[:, 1:2]
    r = dtype(.028675)
    k = dtype(.253329)
    J = H*H+dx*dx-k*k
    B = d[:, 0:1]*dx+d[:, 1:2]*H+r*k
    q = d[:, 0:1]**2+d[:, 1:2]**2-r*r
    b = abs(d[:, 2:3])
    t = dtype(1.111251)-np.sign(d[:, 2:3])*p[:, 2:3]
    active = b*J > t*B
    free = q*J <= B*B+1e-7
    bounded = (q+active*b*b)*(J+active*t*t) <= np.maximum(0, B+active*b*t)**2+1e-7
    return free, bounded


def fixtures():
    from penumbra import SOURCE
    from model import scenes, unit
    root = Path('output/render-lowdim-20261113/pixel-lowk-r3')
    eyes = {r['id']: np.array(r['eye']) for r in json.loads(read(root/'pixel-fixtures.json'))['records']}
    p, n, balls, mask = five()
    c = np.frombuffer((SOURCE/'evidence/camera.bin').read_bytes(), '<f4').reshape(-1, 4).astype(float)
    v = (p-c[3, :3])@c[:3, :3].T
    i = ((1-v[:, 0]*c[4, 0]/v[:, 2])*1180).astype(int)
    j = ((1+v[:, 1]*c[5, 1]/v[:, 2])*820).astype(int)
    idx = i+2360*j
    assert len(np.unique(idx)) == len(idx)
    yield 'fiveNominal', p, n, balls, mask, c[3, :3], np.full(len(p), .8), idx, 2360
    for name, raw, idx, bed, balls, y in scenes():
        p, n = raw[:, :3], unit(raw[:, 4:7])
        x, h, z = p.T
        ok = (abs(h-.8) < .00002)&(abs(x) <= 1.27)&(abs(z) <= .635)&(n[:, 1] >= .97)&(y[:, 3] == 1)
        yield (name, p[ok], n[ok], balls, y[ok, 7].astype(int), eyes[name],
               raw[ok, 11], idx[ok].astype(int), 600)


def scan(p, n, balls, mask, eye, rough, idx, width, fits):
    from model import clear, unit
    delta = eye-p
    v = unit(delta)
    domain = ((n[:, 1] >= .985)&(abs(rough-.8) <= .05)&
              (1-n[:, 1]+4*(rough-.8)**2 <= .015)&(v[:, 1] >= .05)&
              ((n*v).sum(1) > .001)&(np.linalg.norm(delta, axis=1) >= .5))
    cone = np.zeros(len(p), bool)
    for slot, ball in enumerate(balls):
        selected = (mask & (1 << slot)) != 0
        if ball[3] > 0 and selected.any():
            cone[selected] |= ~clear(p[selected], [ball])
    ids = idx[cone]//width//4*(width//8)+idx[cone]%width//8
    _, group = np.unique(ids, return_inverse=True)
    out = dict(near=len(p), cone=int(cone.sum()), domain=int((cone&domain).sum()))
    chunks = []
    for k in np.array_split(np.flatnonzero(cone), 1+out['cone']//1024):
        chunks.append(chunk(p[k], n[k], balls, mask[k], fits))
    columns64, data = [np.vstack(arrays) for arrays in zip(*chunks)]
    out['counts'] = {}
    for i, key in enumerate(['free', 'bounded', 'bounded32', 'actual']):
        chosen = columns64[:, i]
        union = np.zeros((group.max()+1, 8), bool)
        # If H is not valid, the fallback keeps all columns.
        needs = chosen | ~domain[cone, None]
        np.logical_or.at(union, group, needs)
        out['counts'][key] = dict(raysIfAllEligible=int(chosen.sum()*8),
                                  raysWithFallback=int(needs.sum()*8),
                                  groupRaysWithFallback=int(union.sum()*8))
    out['groupBaseline'] = int((group.max()+1)*64)
    out['overlapRays'] = int(data[:, 0].sum())
    out['allDark'] = int(data[:, 1].sum())
    out['eligibleErrors'] = {}
    for i, key in enumerate(['YasDen', '2', '3', 'fade2', 'nearestOnly']):
        e = data[domain[cone], i+2]
        if len(e):
            out['eligibleErrors'][key] = dict(peak=float(e.max()), over=int((e > 1e-4).sum()),
                     p=p[cone&domain][int(e.argmax())].tolist())
    return out


def chunk(p, n, balls, mask, fits):
    ray = lights-p[:, None]
    w = GAIN*ray[:, :, 1]*np.maximum(0, (ray*n[:, None]).sum(2))/(ray*ray).sum(2)**2
    t = np.ones_like(w)
    fade = t.copy()
    nearest = t.copy()
    best = np.full(len(p), np.inf)
    hits = np.zeros_like(w, 'u1')
    flags = np.zeros((len(p), 4, 8), bool)
    for slot, (x, z, h, opacity) in enumerate(balls):
        sel = (mask & (1 << slot)) != 0
        if opacity <= 0 or not sel.any():
            continue
        c = np.array([x, .8+h, z])
        q = p[sel]
        free, bounded = columns(q, c, np.float64)
        _, single = columns(q, c, np.float32)
        s, d, width = terms(q, c)
        block = np.where((s > 0)&(s < 1), min(1, opacity/.85)*(1-smooth((d-R)/width)), 0.)
        actual = (block > 0).reshape(-1, 2, 8, 4).any((1, 3))
        assert not (actual & ~(free & bounded & single)).any()
        flags[sel] |= np.stack([free, bounded, single, actual], axis=1)
        hits[sel] += block > 0
        t[sel] *= 1-block
        fade[sel] *= 1-(.35+.2*(slot % 3))*block
        ds = ((c-q)**2).sum(1)
        use = ds < best[sel]
        nearest[sel] = np.where(use[:, None], 1-block, nearest[sel])
        best[sel] = np.minimum(ds, best[sel])
    # Preserve full darkness. The unblocked 64-ray denominator differs from Y.
    x, _, z = p.T
    red = lambda c: (approx(c, x, z)*n).sum(1)
    y = red(fits['Y'])
    def exact(a):
        return y*(w*a).sum(1)/w.sum(1)
    def error(a, key):
        ratio = np.clip(1-(w*(1-a)).sum(1)/red(fits[key]), 0, 1)
        return abs(y*np.where(a.any(1), ratio, 0)-exact(a))
    return flags, np.c_[(hits > 1).sum(1), ~t.any(1), error(t, 'Y'), error(t, '2'),
                        error(t, '3'), error(fade, '2'), abs(exact(t)-exact(nearest))]

if __name__ == '__main__':
    if not __debug__:
        raise RuntimeError('requires assertions')
    fits = {str(d): fit(d) for d in (2, 3)}
    out = {k: verify(c, int(k)) for k, c in fits.items()}
    out['conditions'] = CONDITIONS
    fits['Y'] = np.array(json.loads((here.parent/'visibility/rational.json').read_text())['3']['coeff'], 'f')
    out['fixtures'] = {name: scan(*data, fits) for name, *data in fixtures()}
    (here/'block.json').write_text(json.dumps(out, indent=2, allow_nan=False)+'\n')

