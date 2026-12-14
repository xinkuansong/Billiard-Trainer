"""Conservative area-sample candidates on flat cloth. Offline geometry only."""
import numpy as np

TILES_MM = (4, 8, 16)


def envelopes(balls, lights, disk):
    # q = s/(1-s). Cover all p.y deviations from .8 with an enlarged ball.
    radius = .028575 + .00002 + .0001
    centers = balls[balls[:, 3] > 0]
    cxz = centers[:, None, :2]
    height = centers[:, 2:3]
    delta = lights[None, :, [0, 2]] - cxz
    dh = lights[None, :, 1] - .8 - height
    a = dh*dh-(radius+disk)**2
    if not (a > 0).all():
        raise ValueError('Envelope requires original shader fallback')
    q0 = (height*dh+radius*(radius+disk))/a
    r2 = radius**2-height**2+a*q0*q0
    midpoint = cxz-q0[:, :, None]*delta
    span = np.sqrt(r2[:, :, None]*(1+delta*delta/a[:, :, None]))
    return midpoint-span, midpoint+span


def tile_counts(p, affected, balls, lights, disk, indices):
    # Build a sparse 64-bit mask only for tiles reached by at least one box.
    lower, upper = envelopes(balls, lights, disk)
    origin = np.array([-1.27, -.635])
    deltas = p[:, [0, 2]]-origin
    out = {}
    for size in TILES_MM:
        step = size*.001
        dims = np.ceil(-2*origin/step).astype(int)
        def tile(points):
            return np.minimum(np.floor(points/step).astype(int), dims-1)
        lo = np.maximum(0, np.floor((lower-origin)/step).astype(int))
        hi = tile(upper-origin)
        # Each ball has eight X and eight Z intervals. Sample order is
        # panel -> x -> z, so expanding each axis then ANDing preserves IDs.
        axis_lists = []
        lane = np.arange(64)
        for axis, slots in enumerate((lane//4 % 8, lane//32*4+lane%4)):
            _, lane_index = np.unique(slots, return_index=True)
            low, high = lo[:, lane_index, axis], hi[:, lane_index, axis]
            assert np.array_equal(low[:, slots], lo[:, :, axis])
            assert np.array_equal(high[:, slots], hi[:, :, axis])
            grid = np.arange(dims[axis])[:, None, None]
            byte_masks = np.packbits((grid >= low) & (grid <= high),
                                     axis=-1, bitorder='little')[:, :, 0]
            expand = np.zeros(256, dtype=np.uint64)
            for bit, slot in enumerate(slots):
                expand |= ((np.arange(256, dtype=np.uint64) >> int(slot)) & 1) << bit
            axis_lists.append((byte_masks, expand))
        (mx, ex), (mz, ez) = axis_lists
        tx, tz = tile(deltas).T
        split_values = np.bitwise_or.reduce(ex[mx[tx]] & ez[mz[tz]], axis=1)
        masks = {}
        writes = 0
        for arm in range(len(lo)):
            for bit in range(len(lights)):
                x0, z0 = lo[arm, bit]
                x1, z1 = hi[arm, bit]
                for x in range(x0, x1+1):
                    for z in range(z0, z1+1):
                        key = (x, z)
                        masks[key] = masks.get(key, 0) | (1 << bit)
                        writes += 1
        values = np.asarray([masks.get(tuple(pt), 0) for pt in tile(deltas)], dtype=np.uint64)
        assert np.array_equal(values, split_values)
        candidate = (values[:, None] >> np.arange(64, dtype=np.uint64)) & np.uint64(1)
        missed = (affected & (candidate == 0)).sum()
        if missed:
            raise AssertionError((size, missed))
        count = candidate.sum(1)
        changed = affected.any(1)
        # Spatial sensitivity only. Neither shape assumes the GPU lane order.
        groups = {}
        for w, h in [(8, 4), (4, 8)]:
            key = (indices//600//h)*(600//w)+indices%600//w
            maximum = np.zeros(key.max()+1, dtype=count.dtype)
            union = np.zeros(key.max()+1, dtype=values.dtype)
            np.maximum.at(maximum, key, count)
            np.bitwise_or.at(union, key, values)
            union_count = np.array([int(v).bit_count() for v in union])
            groups[f'{w}x{h}'] = dict(max_mean=float(maximum[key[changed]].mean()),
                                       union_mean=float(union_count[key[changed]].mean()))
        out[size] = dict(groups=groups, axis_bytes=mx.nbytes+mz.nbytes, tiles=len(masks), box_tile_pairs=writes,
                         misses=int(missed), all_near_mean=float(count.mean()),
                         changed_mean=float(count[changed].mean()),
                         changed_p95=float(np.percentile(count[changed], 95)),
                         changed_full=int((count[changed] == 64).sum()))
    return out
