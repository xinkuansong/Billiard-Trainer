"""Post-hoc work estimate for current-frame W/M/J selection, no GPU, no new raster.
Run from the repository root with python3 -B. Projection and flat 3 mm integrals
are the stored tenth-batch evidence. Neither model sees actual covered fragments.
"""
from pathlib import Path
import json
import sys

import numpy as np

here = Path(__file__).resolve().parent
old = here.parent / 'angular'
sys.path.insert(0, str(old))
from projection10 import density, stream

# Effective areas at nominal height. The 48.5 mm radius is a rounded scale
# from the old 64-direction active slot footprint. It is NOT a ball radius.
COLUMN = .0485
CONE = .078
ROUTES = [
    ('low-rail', 'motion', 'low'), ('normal-rail', 'cross', 'normal5'),
    ('low-moving', 'cross', 'low16'), ('normal-moving', 'motion', 'moving'),
    ('low-near', 'holdout', 'near'), ('low-far', 'holdout', 'far'),
    ('low-open', 'boundary', 'open'), ('low-tight', 'boundary', 'tight')
]


def load(name):
    return json.loads((old / (name+'.json')).read_bytes())


def pair_weights(xz, radius):
    """O(n²). Include offscreen neighbours. A Swift loop can skip pairs
    farther than max(mask_i,mask_j)+radius before taking a square root.
    """
    d = np.linalg.norm(xz[:, None]-xz[None, :], axis=2)
    mask = .028575+.05715/(2.2-.05715)*(np.linalg.norm(xz, axis=1)+3.093134633)
    # Unit diagonal accounts for the ball itself. Linear feather of the original
    # mask, then approximate the equal-disk intersection to discount duplicate
    # visits to the same column. This is a proxy for work, never a shadow test.
    m = np.clip((mask[None, :]+radius-d)/(2*radius), 0, 1).sum(1)
    x = np.minimum(1, d/(2*radius))
    c = ((1-x)*(1-x/3-x*x/3)).sum(1)
    assert (c >= 1).all() and (m >= c-1e-12).all()
    return m, c


def estimate(key, i):
    view, variant = key.split('-')
    xz = stream(variant, i)
    a = density(view == 'low', xz, i)
    m, c = pair_weights(xz, COLUMN)
    f = float(a.sum())
    t = float(a@(m/c))
    # Existing area gate of 1; J only if the predicted M load exceeds twice J.
    # Additional smooth weights would be a different policy.
    pick = 'W' if t <= 1 else ('J' if t > 2*f else 'M')
    m0, c0 = pair_weights(xz, CONE)
    return dict(F=f, T=t, route=pick, ratio=t/f if f else None,
                sumCone=f*np.pi*CONE**2,
                W=float(a@(m0/c0))*np.pi*CONE**2,
                M=t*np.pi*COLUMN**2, J=f*np.pi*COLUMN**2,
                M_withoutDiscount=float(a@m0)*.38*np.pi*CONE**2)


def reference(rows, flat):
    f = sum(x['F'] for x in rows)
    actual = dict(sumCone=[x['add'] for x in flat], W=[x['allSlots'] for x in flat],
                  M=[x['allSlots']-x['skipSlots'] for x in flat],
                  J=[x['slotColumns'] for x in flat])
    actual['M_withoutDiscount'] = actual['M']
    result = {}
    for k, data in actual.items():
        estimated = np.array([row[k] for row in rows])
        error = abs(estimated-data)
        result[k] = dict(flatMean=float(np.mean(data)), predictedMean=float(estimated.mean()),
                         meanAbsoluteError=float(error.mean()), maxAbsoluteError=float(error.max()),
                         worstIndex=int(error.argmax()))
    result['equivalentColumnRadius'] = float(np.sqrt(sum(actual['J'])/(np.pi*f)))
    result['equivalentConeRadius'] = float(np.sqrt(sum(actual['sumCone'])/(np.pi*f)))
    result['missedByCenter'] = [i for i, row in enumerate(rows) if row['F'] == 0 and actual['J'][i] > 0]
    result['actualRatioWhenDefined'] = [m/j if j else None for m, j in zip(actual['M'], actual['J'])]
    return result


def timings(job, sequence):
    raw = load(job)
    data = raw['metrics'][sequence]
    return dict(job=raw['job'], name=sequence, threshold=data['threshold'],
                tests={k: dict(median=v['median'], signal=v['signal'])
                       for k, v in data['tests'].items() if k in ('M-W', 'J-W', 'T-W')})


def main():
    stored = load('footprint')
    flat = load('overlap')['0.003']
    result = dict(units='F,T in m^-2. W,M,J in screen-fractions times 64 directions per pixel. No timing model.',
                  calibration='Old data only. Radius rounded from old per-stream column areas. Thresholds exploratory.',
                  columnRadius=COLUMN, coneRadius=CONE,
                  guard='W for empty, invalid, unsupported projections or any active slot off the bed.',
                  choice='T<=1: W. Otherwise T>2F: J. Otherwise M.',
                  limitation='No depth, material or group divergence. Projection is tested at centers. The selector must never prune rays.',
                  cases={})
    for key, job, sequence in ROUTES:
        rows = [estimate(key, i) for i in range(12)]
        assert np.allclose(stored[key], [r['F'] for r in rows], rtol=1e-6, atol=1e-9)
        ratio = [r['ratio'] for r in rows if r['ratio'] is not None]
        item = result['cases'][key] = dict(path=''.join(r['route'] for r in rows),
              Fmean=float(np.mean([r['F'] for r in rows])),
              Tmean=float(np.mean([r['T'] for r in rows])),
              ratioRange=[min(ratio), max(ratio)], previous=[timings(job, sequence)], frames=rows)
        if sequence in flat:
            item['flat3mm'] = reference(rows, flat[sequence])
        if sequence in ('open', 'tight'):
            item['previous'].append(timings('incidence', sequence))
    # A zero center weight doesn't prove zero contribution. This old frame
    # has a positive 3 mm integral outside the accepted set of center points.
    assert result['cases']['low-far']['frames'][2]['F'] == 0
    assert flat['far'][2]['slotColumns'] > 0
    result['counterexample'] = dict(case='low-far', index=2, F=0, slotColumns=flat['far'][2]['slotColumns'])
    (here/'pressure.json').write_text(json.dumps(result, indent=2, allow_nan=False)+'\n')


if __name__ == '__main__':
    if not __debug__:
        raise RuntimeError('requires assertions')
    main()
