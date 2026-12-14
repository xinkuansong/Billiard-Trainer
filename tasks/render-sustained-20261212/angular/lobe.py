"""Offline only. At repo root run python3 -B tasks/render-sustained-20261212/angular/lobe.py.
Use all 64 diffuse weights and all directional visibilities. Only sample GGX at retained Z nodes.
Inputs are archived B3 surface records, not measurements of Y, the mixed host, or production FPS.
"""
import json
from pathlib import Path
import sys
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'factor'))
from gloss import area, buf, dot, groups, lamps, pairs, pi, root, scenes, unit, visibility

nodes = dict(four=[0, 2, 5, 7], six=[0, 1, 3, 4, 6, 7], failed_four=[0, 3, 4, 7])
limits = dict(four=.55, six=.20, failed_four=.55)


def matrix(j):
    # Interpolation through existing Z locations. A basis column reproduces its node exactly.
    v = np.vander(np.linspace(-1, 1, 8), len(j), increasing=True)
    p = v @ np.linalg.inv(v[j])
    assert np.max(abs(p @ v[j] - v)) < 1e-12
    return p


def gather(a, mode):
    # P^T @ a. Mirror pairs map to Metal float2. Negative transformed weights must not be clamped.
    w07, w16, w25, w34 = (a[:, :, [i, 7-i]] for i in range(4))
    if mode == 'four':
        b = w07 + (12*w16 + 2*w16[:, :, ::-1] - 4*w34 - 3*w34[:, :, ::-1])/35
        c = w25 + .8*(w16+w34) - .2*w16[:, :, ::-1] + .4*w34[:, :, ::-1]
        return [b, c]
    if mode == 'six':
        flip = w25[:, :, ::-1]
        return [w07-(5*w25+2*flip)/63, w16+(4*w25+flip)/9, w34+(10*w25-5*flip)/9]
    p = a @ matrix(nodes[mode]).astype(a.dtype)
    return [p[:, :, [0, 3]], p[:, :, [1, 2]]]


def guard(x, threshold):
    p, n, v, r = x[:, :3], unit(x[:, 4:7]), unit(x[:, 8:11]), x[:, 11]
    return ((abs(p[:, 0])<=1.42) & (abs(p[:, 1]-.8)<=.1) & (abs(p[:, 2])<=.8)
            & (n[:, 1]>=.985) & (r>=.75) & (r<=.90) & (v[:, 1]+2*(r-.75)>=threshold))


def terms(x, mask=None, slots=None):
    p, n, v, r = x[:, None, :3], unit(x[:, None, 4:7]), unit(x[:, None, 8:11]), x[:, None, 11]
    A = (r*r)**2
    d = lamps(True)-p
    l = unit(d)
    h = unit(l+v)
    raw = dot(n, l)
    denom = 1+(A-1)*np.maximum(0, dot(n, h))**2
    F = .012+.988*(1-np.maximum(0, dot(v, h)))**5
    K = lambda t: t+np.sqrt(A+(1-A)*t*t)
    r2 = dot(d, d)
    vis = visibility(p, l, r2, mask, slots) if mask is not None else 1
    w = (12.96944123374527/pi)*np.maximum(0, raw)*l[:, :, 1]/r2*(area/32)
    g = A/(pi*denom*denom)*F/K(np.maximum(.001, raw))
    view = K(np.maximum(.001, dot(n, v)))[:, 0]
    return (w.reshape(-1, 8, 8), (w*vis).reshape(-1, 8, 8), g.reshape(-1, 8, 8), view)


def evaluate(data, mode):
    w, a, g, view = data
    j = nodes[mode]
    # CPU reference computes all terms. Candidate estimate only sees the chosen columns of g.
    old = pairs((a*g).reshape(-1, 64))/view
    acc = np.zeros((len(g), 8, 2), g.dtype)
    for i, coeff in zip(j[:len(j)//2], gather(a, mode)):
        acc += coeff*g[:, :, [i, 7-i]]
    pred = pairs(acc.reshape(-1, 16))/view
    # The largest absolute error over any 64 independent visibilities in [0,1] is
    # max(sum positive weighted residuals, -sum negative weighted residuals).
    # This box contains nonphysical masks. It excludes floating summation roundoff.
    delta = (g[:, :, j] @ matrix(j).T - g)*w
    envelope = np.maximum(np.maximum(delta, 0).sum((1, 2)), np.maximum(-delta, 0).sum((1, 2)))/view
    return old, abs(pred-old), envelope, pred


def report(e, bound):
    return dict(points=len(e), max=float(e.max()), p99=float(np.quantile(e, .99)),
                above=int((e>1e-4).sum()), envelope_max=float(bound.max()),
                envelope_above=int((bound>1e-4).sum()))


def archive():
    xs, inputs, fallback, refs, keys = [], [], [], [], []
    for name, raw, k, _, _, y in scenes():
        i = y[:, 3]==1
        slots = np.frombuffer(buf(root/name/'balls.bin'), '<f4').reshape(-1, 4)
        mask = y[i, 7].astype(int)
        xs.append(raw[i].astype('f'))
        inputs.append(terms(xs[-1], mask, slots))
        fallback.append(groups(name, raw[i], i[i], mask, slots))
        refs.append(y[i, 12])
        keys.extend((name, int(t)) for t in k[i])
    x, fb = np.vstack(xs), np.concatenate(fallback)
    data = tuple(np.concatenate(t) for t in zip(*inputs))
    rows = {}
    for mode in nodes:
        old, e, bound, pred = evaluate(data, mode)
        ref = abs(old-np.concatenate(refs))
        assert ref.max()<1e-6
        valid = fb & guard(x, limits[mode])
        worst = np.flatnonzero(fb)[e[fb].argmax()]
        rows[mode] = dict(reference_max=float(ref.max()), all_64=report(e, bound),
                          estimated_fallback=report(e[fb], bound[fb]), worst_scene_pixel=keys[worst],
                          guarded_fallback=report(e[valid], bound[valid]),
                          guarded_per_scene={name:int(np.sum(chunk)) for name, chunk in zip(
                              dict.fromkeys(t[0] for t in keys), np.split(valid, np.cumsum(list(map(len, xs)))[:-1]))},
                          guarded_negative=int((pred[valid]<0).sum()),
                          removed_ggx_evaluations=int(valid.sum()*(8-len(nodes[mode]))*8))
    return rows


def stress():
    # Independent directions. Intentionally includes low eyes and nonplanar normals.
    n = 32768
    rng = np.random.default_rng(101119)
    x = np.zeros((n, 12), 'f')
    x[:, :3] = rng.uniform([-1.42, .75, -.80], [1.42, .9, .8], (n, 3))
    normal, v = rng.normal(size=(2, n, 3))
    normal[:, 1] = abs(normal[:, 1])
    v[:, 1] = rng.uniform(.0005, .6, n)
    a = rng.uniform(size=n)*np.pi*2
    b = np.sqrt(rng.uniform(.0, .03, n))
    x[:, 4:7] = unit(normal)
    x[::2, 4:7] = np.c_[np.cos(a)*b, np.sqrt(1-b*b), np.sin(a)*b][::2]
    x[:, 8:11] = unit(v)
    x[:, 11] = rng.uniform(.75, .9, n)
    return x


def boundary(threshold):
    # New pressure set at the threshold, near the lowest roughness and largest admitted y.
    n = 32768
    rng = np.random.default_rng(893211)
    x = np.zeros((n, 12), 'f')
    x[:, :3] = rng.uniform([-1.42, .9, -.8], [1.42, .9, .8], (n, 3))
    r = rng.uniform(.75, .9, n)
    r[:n//2] = .75
    x[:, 11] = r
    for k, y in [(4, np.full(n, .985001)), (8, threshold+1e-5-2*(r-.75))]:
        az = rng.uniform(0, 2*np.pi, n)
        x[:, k:k+3] = np.c_[np.cos(az)*np.sqrt(1-y*y), y, np.sin(az)*np.sqrt(1-y*y)]
    assert guard(x, threshold).all()
    return x


def synthetic():
    rows = {}
    x = stress()
    data = terms(x)
    for mode in ['four', 'six']:
        old, e, b, _ = evaluate(data, mode)
        t = guard(x, limits[mode])
        edge = boundary(limits[mode])
        _, ee, eb, _ = evaluate(terms(edge), mode)
        rows[mode] = dict(no_guard=report(e, b), counterexample=x[e.argmax()].tolist(),
                          guarded=report(e[t], b[t]), boundary=report(ee, eb),
                          worst_boundary_envelope=edge[eb.argmax()].tolist())
    return rows


if __name__ == '__main__':
    # Cross-check the hand-written transposed formulas against Lagrange interpolation.
    eye = np.eye(8).reshape(1, 8, 8)
    for mode, j in nodes.items():
        coeffs = np.stack(gather(eye, mode), 2)[0]
        p = np.c_[coeffs[:, :, 0], coeffs[:, ::-1, 1]]
        assert abs(p-matrix(j)).max()<1e-12
    print(json.dumps(dict(nodes=nodes, limits=limits, archive=archive(), synthetic=synthetic()),
                     indent=2, allow_nan=False))
