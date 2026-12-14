"""Twelfth-batch CPU-only estimate. Run from the repo root with python3 -B.
Only new work is quadrature on frozen inputs. Never call the grid or GPU driver.
S predicts a fraction of full-screen ray × ball tests; C is a dispatch heuristic.
"""
from pathlib import Path
import json
import sys
import numpy as np

here = Path(__file__).resolve().parent
old = here.parent/'adaptive'
sys.path.insert(0, str(here.parent/'angular'))
from projection10 import density

BED = np.array([1.27, .635])
HALF = np.array([.085, .056])
FRACTION = .38
CAP = .005
GATE = .030
CAP_GATE = .025


def load(name):
    return json.loads((old/(name+'.json')).read_bytes())


def cone_limits():
    """Interpret the constant rectangle via the original four cone planes.
    For one axis and source limit l relative to the ball, the expanded plane
    cuts the bed at the positive root of
      (H-h)d - h*l = r*sqrt(H^2+(d+l)^2).
    This calculation describes the chosen scale. It is not a hard cull.
    """
    H, h = 2.2, .028575
    k = np.sqrt(6.45159980621338/(32*np.pi))
    r = h+1e-6+k*(2*h+1e-6)/(H-k)+64*2**-23*np.sqrt(9+.635**2)
    w = (H-h)**2-r*r
    e = np.array([2.222499966621399, 1.1112499833106995])
    def side(l):
        return (((H-h)*h+r*r)*l+r*H*np.sqrt(w+l*l))/w
    return dict(centerHalf=side(e).tolist(), cornerHalf=((side(e-BED)+side(e+BED))/2).tolist(),
                cornerOffset=((side(e+BED)-side(e-BED))/2).tolist())


def quadrature(xz, frame, low, order):
    # Sum over original support rectangles. Divide by rectangle multiplicity
    # to count each slot at a union point once. The expected per-column slot
    # count is additive across balls and must not get that division.
    center = 1.02*xz
    radius = .028575+.05715/(2.2-.05715)*(np.linalg.norm(xz, axis=1)+3.093134633)
    nodes, weights = np.polynomial.legendre.leggauss(order)
    offsets = np.stack(np.meshgrid(nodes, nodes), -1).reshape(-1, 2)*HALF
    q = (center[:, None]+offsets).reshape(-1, 2)
    w = np.tile(np.outer(weights, weights).ravel()*HALF.prod(), len(xz))
    w *= density(low, q, frame)*(abs(q) < BED).all(1)
    n = (abs(q[:, None]-center) < HALF).all(2).sum(1)
    m = (((q[:, None]-xz)**2).sum(2) < radius**2).sum(1)
    assert (n > 0).all() and (m > 0).all()
    by_ball = (w*(m/n-FRACTION)).reshape(len(xz), -1).sum(1)
    return dict(score=float(by_ball.sum()), capped=float(np.minimum(CAP, by_ball).sum()),
                union=float(w@(1/n)), multi=float(w@((m > 1)/n)),
                allSlots=float(w@(m/n)), slotColumns=float(w.sum()*FRACTION),
                noNeighbor=float(w.sum()*(1-FRACTION)), accepted=int((w > 0).sum()))


def decide(values, threshold):
    bits = np.array(values) >= threshold
    return dict(forward=''.join('R' if b else 'W' for b in bits),
                forwardSwitches=int(np.count_nonzero(np.diff(bits))), rCount=int(bits.sum()))


def segment(meta, xs):
    rows = []
    for frame, balls in enumerate(xs):
        p = np.array(balls)
        p = p[p[:, 3] > 0]
        assert len(p) <= 16 and np.isfinite(p).all()
        assert np.all(abs(p[:, 2]-.028575) < 1e-5) and np.all(abs(p[:, :2]) <= BED)
        estimate = lambda order: quadrature(p[:, :2], frame, meta['low'], order)
        row = estimate(2)
        row['one'] = estimate(1)['score']
        row['nine'] = estimate(3)['score']
        rows.append(row)
    mean = {k: float(np.mean([r[k] for r in rows])) for k in rows[0]}
    ref = meta['0.003']
    assert abs(ref['slotReduction']-ref['allSlots']+ref['slotColumns']) < 1e-12
    return dict(low=meta['low'], fixedRvsW=meta['gain'], reference3mm=ref,
                estimate=mean, error=mean['score']-ref['slotReduction'],
                direct=decide([r['score'] for r in rows], GATE),
                conservative=decide([r['capped'] for r in rows], CAP_GATE),
                frames=rows)


def main():
    cases = {}
    reference = load('cost11')
    for key, meta in reference.items():
        case, phase = key.rsplit('-', 1)
        batch = load(case)
        stream = load(batch['stream'])
        start = 12 if phase == 'second' else 0
        entry = segment(meta, stream['balls'][start:start+12])
        test = batch['metrics'][phase]['tests']['R-W']
        assert abs(test['gain']-entry['fixedRvsW']) < 1e-12
        entry.update(stream=batch['stream'], start=start, fixedSignal=test['signal'],
                     fixedStrong=test['strong'])
        cases[key] = entry
    errors = {}
    for name in ['one', 'score', 'nine', 'noNeighbor']:
        e = np.array([r['estimate'][name]-r['reference3mm']['slotReduction'] for r in cases.values()])
        errors[name] = dict(meanAbsolute=float(abs(e).mean()), maximumAbsolute=float(abs(e).max()))
    output = dict(
        units='Fraction of width*height*64 slot tests. Reference is a bed model, not measured GPU invocations.',
        interpretation='Current camera and frame only. Existing projections, motion and 3 mm reference. No depth, material, SIMD or dispatch cost. Historical segment gains are not gains of the proposed selector.',
        constants=dict(half=HALF.tolist(), centerScale=1.02, retainedColumnFraction=FRACTION,
                       directGate=GATE, perBallCap=CAP, cappedGate=CAP_GATE),
        conditions='W for invalid projections, nonfinite or airborne slots, unsupported bed or light layout. No pruning or changes to shading based on the score.',
        scope='Retrospective thresholds. Four points per ball. One and nine points are CPU sensitivity checks. Cap only used for dispatch.',
        cone=cone_limits(), segmentErrors=errors, cases=cases)
    (here/'benefit.json').write_text(json.dumps(output, indent=2, allow_nan=False)+'\n')


if __name__ == '__main__':
    if not __debug__:
        raise RuntimeError('requires assertions')
    main()
