"""Read-only analysis of archived receiver and area-light samples. No rendering."""
import hashlib
import json
from pathlib import Path

import numpy as np

from footprint import tile_counts

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
RAW = ROOT / 'output/render-lowdim-20261113/pixel-lowk-r3'
REF = ROOT / 'output/render-activity-20261113/b3'
X = 2.5399999618530273
Z = 0.6349999904632568
LIGHT = np.array([(X*((i+.5)/4-1), 3., Z*(side+(j+.5)/2-1))
                  for side in (-1, 1) for i in range(8) for j in range(4)])
RADIUS = np.sqrt(6.45159980621338/(32*3.14159265))
CUTS = (0., 1e-6, 1e-5, 1e-4)


def histogram(v):
    return np.bincount(v, minlength=3)[:2].tolist() + [int((v >= 2).sum())]


def error(a):
    return (dict(zip(('p50', 'p95', 'p99', 'max'), np.percentile(a, [50, 95, 99, 100]).tolist()))
            if a.size else None)


def replay(p, n, mask, balls):
    # The two panels have equal area and gain. All common factors cancel.
    delta = LIGHT[None] - p[:, None]
    r2 = (delta*delta).sum(2)
    l = delta / np.sqrt(r2[:, :, None])
    w = np.maximum(0., (n[:, None]*l).sum(2))*l[:, :, 1]/r2
    by_panel = w.reshape(-1, 2, 32).sum(2)
    denom = w.sum(1)
    assert (by_panel > 0).all()
    vis = np.ones_like(w)
    approx = np.ones_like(by_panel)
    count = np.zeros((len(p), len(CUTS)), dtype=int)
    for index, (x, z, height, alpha) in enumerate(balls):
        rows = (mask & (1 << index)) != 0
        if alpha <= 0 or not rows.any():
            continue
        center = [x, .8+height, z] - p[rows]
        t = (center[:, None]*l[rows]).sum(2)
        d = np.sqrt(np.maximum(0., (center*center).sum(1)[:, None] - t*t))
        f = np.maximum(1e-6, RADIUS*t/np.sqrt(r2[rows]))
        u = np.clip((d-(.028575-f))/(2*f), 0., 1.)
        loss = (1-u*u*(3-2*u))*min(1., alpha/.85)*((t > 0) & (t*t < r2[rows]))
        # Count each ball in isolation. This is not a runtime selection rule.
        weighted = w[rows]*loss
        count[rows] += (weighted.sum(1)/denom[rows])[:, None] > CUTS
        vis[rows] *= 1-loss
        approx[rows] *= 1-weighted.reshape(-1, 2, 32).sum(2)/by_panel[rows]
    exact = (w*vis).sum(1)/denom
    scalar = (by_panel*approx).sum(1)/denom
    return exact, np.abs(scalar-exact), count, vis < 1.


def analyze(name, x, y, balls, indices):
    p = x[:, :3]
    n = x[:, 4:7]
    n /= np.linalg.norm(n, axis=1)[:, None]
    bed = ((np.abs(p[:, 1]-.8) < 2e-5) & (np.abs(p[:, 0]) <= 1.27)
           & (np.abs(p[:, 2]) <= .635) & (n[:, 1] >= .97))
    # A linear unoccluded cosine response in n is possible when no corner clips.
    a = (([0., 3., 0.]-p)*n).sum(1)
    b = abs(n[:, 0])*X+abs(n[:, 2])*Z
    c = a[:, None] + n[:, 2:3]*[-Z, Z]
    front = c > b[:, None]+1e-5
    back = c < -b[:, None]-1e-5
    mixed = ~(front | back)
    near = bed & (y[:, 3] == 1)
    changed = (y[near, :3] != y[near, 4:7]).any(1)
    stored = 1. * y[near, 4]/y[near, 0]
    mask = y[near, 7].astype(int)
    bits = np.array([int(v).bit_count() for v in mask])
    ids = np.flatnonzero(near)
    exact, gap, count, affected = [np.concatenate(group) for group in zip(*(
        replay(p[idx], n[idx], mask[k:k+512], balls)
        for k in range(0, len(ids), 512) for idx in [ids[k:k+512]]))]
    multi = count[:, 2] >= 2
    assert np.all(count[:, 0] <= bits)
    support = affected.sum(1)
    active = support > 0
    assert (active | ~changed).all()
    assert np.max(abs(exact-stored)) < 1e-6
    out = dict(scene=name, active_balls=int((balls[:, 3]>0).sum()), affected_count=int(active.sum()),
               affected_mean=float(support[active].mean()),
               affected_p95=float(np.percentile(support[active], 95)),
               tiles_mm=tile_counts(p[near], affected, balls, LIGHT, RADIUS, indices[near]), samples=len(p), outside=int((~bed).sum()),
               outside_front_both=int(front[~bed].all(1).sum()),
               outside_back_both=int(back[~bed].all(1).sum()),
               outside_mixed_panels_0_1_2=histogram(mixed[~bed].sum(1)),
               near=len(ids), archived_changed=int(changed.sum()),
               candidate_bits_near=histogram(bits), candidate_bits_changed=histogram(bits[changed]),
               contributors_changed={str(t): histogram(count[changed, i]) for i, t in enumerate(CUTS)},
               contributors_near=histogram(count[:, 2]),
               replay_error=error(abs(exact-stored)),
               scalar_error_multi=error(gap[multi]), scalar_error_all=error(gap))
    return out


def main():
    old = json.loads((HERE.parent/'architecture/scale_signal.json').read_bytes())
    fixtures = RAW/'pixel-fixtures.json'
    balls = {r['id']: r['packedBalls'] for r in json.loads(fixtures.read_bytes())['records']}
    inputs = {}
    def record(path):
        key = str(path.relative_to(ROOT))
        inputs[key] = hashlib.sha256(path.read_bytes()).hexdigest()
        return key
    record(fixtures)
    record(REF/'aa.metal')
    result = []
    for row in old['scenes']:
        name = row['scene']
        frames = []
        for path, width in [(RAW/name/'samples.bin', 12),
                            (REF/'benchmark-results'/name/'aa/reference-diagnostic.bin', 16),
                            (RAW/name/'balls.bin', 4)]:
            key = record(path)
            if width != 4:
                assert old['inputs'][key] == inputs[key]
            frames.append(np.fromfile(path, '<f4').reshape(-1, width).astype(float))
        assert len(frames[0]) == len(frames[1]) == row['visible']
        assert np.array_equal(frames[2], np.asarray(balls[name], dtype='<f4'))
        path = RAW/name/'pixel-indices.npy'
        key = record(path)
        assert old['inputs'][key] == inputs[key]
        indices = np.load(path, allow_pickle=False).astype(int)
        assert len(indices) == len(frames[0]) and np.all(np.diff(indices)>0)
        assert 0 <= indices.min() <= indices.max() < 600*400
        result.append(analyze(name, *frames, indices))
    totals = {}
    for k in ('samples', 'outside', 'outside_front_both', 'outside_back_both',
              'outside_mixed_panels_0_1_2', 'near', 'archived_changed', 'affected_count',
              'candidate_bits_changed'):
        totals[k] = np.sum([r[k] for r in result], axis=0).tolist()
    totals['contributors_changed'] = {
        str(t): np.sum([r['contributors_changed'][str(t)] for r in result], axis=0).tolist()
        for t in CUTS}
    totals['affected_mean'] = sum(r['affected_count']*r['affected_mean']
                                  for r in result)/totals['affected_count']
    totals['tiles_mm'] = {
        k: dict(mean=sum(r['affected_count']*r['tiles_mm'][k]['changed_mean']
                         for r in result)/totals['affected_count'],
                groups={shape: {
                    metric: sum(r['affected_count']*r['tiles_mm'][k]['groups'][shape][metric]
                                for r in result)/totals['affected_count']
                    for metric in ('max_mean', 'union_mean')} for shape in ('8x4', '4x8')},
                full=sum(r['tiles_mm'][k]['changed_full'] for r in result),
                misses=sum(r['tiles_mm'][k]['misses'] for r in result))
        for k in result[0]['tiles_mm']}
    print(json.dumps(dict(numpy=np.__version__, totals=totals, scenes=result, inputs=inputs), indent=2))


if __name__ == '__main__':
    main()
