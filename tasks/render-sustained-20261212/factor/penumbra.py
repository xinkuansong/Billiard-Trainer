"""Continuous filtered shadow, double precision oracle. Run from the repository root with python3 -B.

Keep the original ray, interval, equal-area filter, slot order and opacity product.
Only replace (distance-R)/width inside smoothstep. This tests the transmission
ratio before multiplication by the incident light. No GPU or timing inference.
"""
from pathlib import Path
import hashlib
import json
import sys
import numpy as np

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent / 'share'))
from shadow import K, R, audit, lights, rows, terms

CAP = .27
SOURCE = Path('output/local-test-runs/ebffee573e61491fa5bcc3a20ba81b78')


def coordinate(d2, width, short=False):
    """Padé-type interpolation at x=0, ±1/2, ±1. d2 is squared ray distance.

    Valid for the 64-direction bed domain only. A contributing ray satisfies
    s <= (h+R+1e-6)/(H-K). For h<=R+.0001 and H>=2.19998 this implies
    width/R < .261. Capping .27 affects only already-clear rays. An elevated
    ball may violate this restriction and must use the original calculation.
    """
    b = np.minimum(CAP, width / R)
    u = b*b
    D = d2/(R*R)-1
    if short:
        return 2*D/(b*(4+D-u))
    Q = 16+12*D-5*u+(D-u)*(D-.25*u)
    return D*(8+4*D-2.5*u)/(b*Q)


def bounds():
    # For x=(distance-R)/width the exact difference q-x is
    # -b^4 g(x)/Q, g=x(x²-1)(x²-1/4). For each sign s=±1,
    # bQ(q-s)=(D-u-2sb)[(4-sb)D+(16-5u+u²/4)/(2+sb)].
    # The second factor stays positive for D>=-1. The first preserves
    # both endpoints. For |x|<=1, D>=b²-2b, Q>10.
    u = CAP**2
    qmin = lambda d: 16+12*d-5*u-9*u*u/64
    assert qmin(-1) > 3.63 and qmin(u-2*CAP) > 10
    assert (16-5*u)/(2+CAP) > 4+CAP
    g = lambda y: np.sqrt(y)*(1-y)*abs(y-.25)
    ymax = np.roots([20, -15, 1])
    ymax2 = np.roots([28, -17, 1])
    assert g(ymax).max() < .114 and ((1-ymax2)*g(ymax2)).max() < .0451
    # smoothstep(-1,1,x) has slope .75(1-x²) and |second derivative|<=1.5.
    e = .75*CAP**4*.0451/10+.75*(CAP**4*.114/10)**2
    bmax = K*(2*R+.0001+1e-6)/(2.19998-K)/R
    assert bmax < CAP and e < 1.8e-5
    return dict(maxContributingWidthOverR=bmax, cap=CAP, singleOpaqueFactor=e,
                productRule='sum of singleOpaqueFactor times each opacity, before rounding')


def five():
    # Same nominal projection as third/A.py, including regions hidden by geometry.
    digests = json.loads((SOURCE/'run.json').read_bytes())['evidence_sha256']
    def load(name):
        data = (SOURCE/'evidence'/name).read_bytes()
        assert hashlib.sha256(data).hexdigest() == digests[name]
        return np.frombuffer(data, '<f4').reshape(-1, 4).astype(float)
    c = load('camera.bin')
    balls = load('balls.bin')
    assert (balls[:, 3] > 0).sum() == 5
    u = (2*np.arange(.5, 2360)/2360-1)/c[4, 0]
    v = (1-2*np.arange(.5, 1640)[:, None]/1640)/c[5, 1]
    d = lambda j: u*c[0, j]+v*c[1, j]-c[2, j]
    t = (.8-c[3, 1])/d(1)
    x, z = (c[3, j]+d(j)*t for j in (0, 2))
    bed = (t > 0) & (abs(x) <= 1.27) & (abs(z) <= .635)
    x, z = x[bed], z[bed]
    mask = np.zeros(len(x), 'u4')
    for j, (a, b, h, opacity) in enumerate(balls):
        if opacity > 0:
            top = h+R
            radius = R+top/(2.2-top)*(np.hypot(a, b)+3.0931346330254206)
            mask[(x-a)**2+(z-b)**2 <= radius**2] |= 1 << j
    sel = mask != 0
    p = np.c_[x[sel], np.full(sel.sum(), .8), z[sel]]
    return p, np.tile([0., 1., 0.], (len(p), 1)), balls, mask[sel]


def archives():
    for name in audit['inputs']:
        if not name.endswith('/samples.bin'):
            continue
        root = Path(name).parent
        a = rows(name, 12)
        p, n = a[:, :3], a[:, 4:7].copy()
        n /= np.linalg.norm(n, axis=1)[:, None]
        y = rows(next(k for k in audit['inputs']
                      if k.endswith(root.name+'/aa/reference-diagnostic.bin')), 16)
        sel = ((abs(p[:, 1]-.8) < .00002) & (abs(p[:, 0]) <= 1.27)
               & (abs(p[:, 2]) <= .635) & (n[:, 1] >= .97) & (y[:, 3] == 1))
        yield root.name, p[sel], n[sel], rows(root/'balls.bin', 4), y[sel, 7].astype(int)


def smooth(x):
    z = .5+.5*np.clip(x, -1., 1.)
    return z*z*(3-2*z)


def evaluate(p, n, balls, mask, fade=False, short=False):
    ray = lights-p[:, None]
    w = np.maximum(0, (ray*n[:, None]).sum(2))*ray[:, :, 1]/(ray*ray).sum(2)**2
    old = np.ones_like(w)
    new = old.copy()
    hits = np.zeros(w.shape, 'u1')
    for j, (a, z, h, opacity) in enumerate(balls):
        sel = (mask & (1 << j)) != 0
        if opacity <= 0 or not sel.any():
            continue
        center = np.array([a, .8+h, z])
        assert (center[1]-p[sel, 1] <= R+.0001).all()
        s, dist, width = terms(p[sel], center)
        valid = (s > 0) & (s < 1)
        alpha = min(1, opacity/.85)*(.35+.2*(j % 3) if fade else 1.)
        def transmission(x):
            return np.where(valid, 1-alpha*(1-smooth(x)), 1)
        original = transmission((dist-R)/width)
        candidate = transmission(coordinate(dist**2, width, short))
        old[sel] *= original
        new[sel] *= candidate
        hits[sel] += original < 1
    e = abs(old-new)
    ratio = abs((w*(old-new)).sum(1))/w.sum(1)
    return np.c_[ratio, e.max(1), (hits > 1).sum(1), np.where(hits > 1, e, 0).max(1),
                 ((old == 0) != (new == 0)).sum(1), ((old == 1) != (new == 1)).sum(1), p]


def summary(result):
    k = result[:, 0].argmax()
    return dict(points=len(result), weightedRatioPeak=result[k, 0],
                worstPoint=result[k, 6:].tolist(), ratioOver1em4=int((result[:, 0] > 1e-4).sum()),
                productPeak=result[:, 1].max(), overlapRays=int(result[:, 2].sum()),
                overlapProductPeak=result[:, 3].max(), darkFlips=int(result[:, 4].sum()),
                clearFlips=int(result[:, 5].sum()))


def compare(p, n, balls, mask, **kwargs):
    return np.vstack([evaluate(p[k], n[k], balls, mask[k], **kwargs)
                      for k in np.array_split(np.arange(len(p)), 1+len(p)//1024)])


def lifted():
    p = np.array([[0., .8, 0.]])
    u = lights[0]-p[0]
    lateral = np.cross(u, [0., 1., 0.])
    c = p[0]+.05*u+(R+.009)*lateral/np.linalg.norm(lateral)
    s, dist, width = (t[0, 0] for t in terms(p, c))
    ref = smooth((dist-R)/width)
    wrong = smooth(coordinate(dist**2, width))
    assert 0 < s < 1 and ref < wrong == 1
    return dict(p=p[0].tolist(), center=c.tolist(), light=lights[0].tolist(),
                reference=ref, withoutHeightGate=wrong)


if __name__ == '__main__':
    if not __debug__:
        raise RuntimeError('requires assertions')
    output = dict(bounds=bounds(), unsafeLiftedExample=lifted(), input=SOURCE.name)
    bed = five()
    old = list(archives())
    for label, options in [('rational', {}), ('short', dict(short=True)), ('fade', dict(fade=True))]:
        perScene = {name: compare(*data, **options) for name, *data in old}
        archived = summary(np.vstack(list(perScene.values())))
        nominal = summary(compare(*bed, **options))
        assert nominal['points'] == 129832 and archived['points'] == 45157
        assert archived['overlapRays'] == 12225
        for rec in (archived, nominal):
            assert rec['clearFlips'] == rec['darkFlips'] == 0
            assert (rec['ratioOver1em4'] > 0) == (label == 'short')
        output[label] = dict(fiveNominalFlat=nominal, archiveMicroNormals=archived,
                             scenes={k: summary(r) for k, r in perScene.items()})
    (here/'penumbra.json').write_text(json.dumps(output, indent=2, allow_nan=False)+'\n')
