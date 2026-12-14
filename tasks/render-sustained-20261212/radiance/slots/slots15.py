"""Replay previously recorded slot payloads and identities. No graphics or physics calls."""
from pathlib import Path
import hashlib
import json
import math
import struct

if not __debug__:
    raise RuntimeError("Run with assertions enabled")
here = Path(__file__).resolve().parent
root = here.parents[3]
arc = root / "output/local-test-runs/0fd93f516fc5465eb24727bc8407c362/evidence"
keys = sorted(["cueBall"] + [f"_{k}" for k in range(1, 16)])
assert keys[15] == "cueBall"
hashes = {}


def read(p, expected):
    data = p.read_bytes()
    hashes[str(p.relative_to(root))] = digest = hashlib.sha256(data).hexdigest()
    assert digest == expected, p
    return data


def indices(bits):
    while bits:
        yield (bits & -bits).bit_length() - 1
        bits &= bits - 1


def game(name, digest):
    p = root / "build/daily-clearance-interaction-v2/W9-standard/physical-games" / (name + "-steps.json")
    steps = json.loads(read(p, digest))
    before, sparse, changes = [], [], []
    prior = None
    for i, step in enumerate(steps, 1):
        a, b = (step[k]["onTable"] for k in ("before", "after"))
        assert set(a) <= set(keys) and set(a) - set(step["potted"]) == set(b)
        assert "cueBall" in a and not step["cuePocketed"]
        if prior is not None and prior != a:
            assert prior.keys() == a.keys()
            changes.append([i, sorted(k for k in a if prior[k] != a[k])])
        prior = b
        slots = [j for j, k in enumerate(keys) if k in a]
        before.append(len(slots))
        if len(slots) <= 5:
            sparse.append([i, slots])
    return dict(before=before, sparse=sparse, betweenShots=changes)


def vec(v):
    return struct.pack("<4f", *v)


def weight(v):
    return struct.unpack_from("<f", v, 12)[0]


def check(frame):
    assert len(frame) == 16 and all(len(b) == 16 for b in frame)
    assert all(math.isfinite(x) for b in frame for x in struct.unpack("<4f", b))
    chosen = [(i, b) for i, b in enumerate(frame) if weight(b) > 0]
    bits = sum((weight(b) > 0) << i for i, b in enumerate(frame))
    # Direct mask iteration. Compare ordered raw bytes and original slot identity.
    assert [(i, frame[i]) for i in indices(bits)] == chosen
    # A separate compact copy is only a research representation.
    packed = [b for _, b in chosen] + [bytes(16)] * (16 - len(chosen))
    cap = 16 if weight(packed[5]) > 0 else 5
    assert [b for b in packed[:cap] if weight(b) > 0] == [b for _, b in chosen]
    if len(chosen) < 16:
        packed[-1] = vec([len(chosen), 0, 0, 0])
    n = 16 if weight(packed[-1]) > 0 else int(struct.unpack_from("<f", packed[-1])[0])
    assert 0 <= n <= 16 and packed[:n] == [b for _, b in chosen]
    # Downstream cone and ray traversals see ascending subsequences.
    for selector in (0, 0x5555, 0xaaaa, 0xff00, 0x8001, 0xffff):
        remapped = sum(1 << k for k, (i, _) in enumerate(chosen) if (1 << i) & selector)
        assert [packed[k] for k in indices(remapped)] == [frame[i] for i in indices(bits & selector)]
    return bits, packed


def stream(name, digest):
    d = json.loads(read(here.parents[1] / "workload" / (name + ".json"), digest))
    raw = read(root / "build/break-potting-research-20261002/diagnostics-results.json", d["sha256"])
    records = [r for r in json.loads(raw) if r.get("id") == d["segments"][0]["job"]]
    assert len(records) == 1
    mapping = {b["ball"]: b["slot"] + 1 for b in records[0]["trajectories"]}
    assert sorted(mapping.values()) == list(range(16)) and mapping["cueBall"] == 0
    assert len(d["balls"]) == 24
    segments = []
    for j, segment in enumerate(d["segments"]):
        samples, masks = [], set()
        for row in d["balls"][j*12:(j+1)*12]:
            # S12 uses source slot + 1. Reconstruct the current default order by ball key.
            assert segment["job"] == records[0]["id"]
            f = [vec(row[mapping[k]]) for k in keys]
            bits, _ = check(f)
            assert bits & 0x8000 and bits.bit_count() == len(segment["slots"] or keys)
            masks.add(bits)
            samples.append(b"".join(f))
        assert len(masks) == 1
        segments.append(dict(slots=list(indices(masks.pop())), frames=len(samples),
                             maskOnlyMissedChanges=sum(a != b for a, b in zip(samples, samples[1:]))))
    return segments


def boundaries(f):
    # A sequence of post-encoding observations, not simulated motion.
    def at(index, w):
        return f[:index] + [f[index][:12] + struct.pack("<f", w)] + f[index+1:]
    empty = [bytes(16)] * 16
    full = [f[0]] * 15 + [f[15]]
    states = [f, at(15, 0.125), at(15, 1e-8), at(15, 0), at(15, -0.), f,
              at(0, 0), f, empty, full, full[:15] + [bytes(16)], f]
    extra = list(f)
    extra[1] = f[7]
    states.extend([extra, f])
    last = None
    counts = []
    for sample in states:
        bits, packed = check(sample)
        counts.append(bits.bit_count())
        if last is not None and sample == last:
            assert bits == previous
        previous, last = bits, sample
    bits, packed = check(f)
    assert weight(packed[15]) == 0 < weight(f[15])  # Changing the bound data breaks keyed reads.
    assert weight(states[2][15]) > 0 and check(states[2])[0] != check(states[3])[0]
    assert check(states[1])[0] == bits and states[1] != f
    assert not any(weight(b) > 0 for b in f[1:5]) and weight(f[7]) > 0
    # A delayed mask skips the freshly revealed cue, even though the binding has its new value.
    stale, _ = check(states[4])
    assert 15 not in indices(stale) and 15 in indices(check(states[5])[0])
    return dict(activeCounts=counts, staleMaskMissedSlot=15, originalCueWeight=weight(f[15]),
                compactedSlot15Weight=weight(packed[15]), thresholdMissedWeight=weight(states[2][15]))


def fused_conditions():
    # Abstract one slot. Other slots may independently trigger the near branch.
    from itertools import product
    checked, need_below, cannot_force = 0, 0, 0
    for live, supported, other, below, eligible, prune, safe in product((False, True), repeat=7):
        possible = (live and supported) or other
        more = below and (not eligible or not prune or safe)
        old_mask = possible and live and (supported or more)
        close = live and supported
        new_mask = (close or other) and (close or (live and more))
        assert old_mask == new_mask
        checked += 1
        need_below += int(old_mask and not close)
        cannot_force += int(live and more and not possible)
    assert need_below and cannot_force
    return dict(booleanCases=checked, requiresExtraSlot=need_below, falseNearIfUnconditionallyMerged=cannot_force)


def main():
    shader = read(arc / "W30-W.surface", "8c41d7918fad9bff1a6a4c8d85fd4084bfd73035fca38c216dfcd9307060d2d6").decode()
    for i in range(16):
        assert shader.count(f"contactBall{i}.w>0.0") == 2 and shader.count(f"contactBall{i}.w > 0.0") == 1
    assert "uint diagnosticIndex=ctz(diagnosticRemaining)" in shader
    assert "uint shadowIndex=ctz(remainingShadowBalls)" in shader
    raw = read(arc / "balls.bin", "5565135dca68c2d150795c7190c589d2cf629cf1d430572a162a7e2590bc9db0")
    frozen = [raw[i:i+16] for i in range(0, len(raw), 16)]
    games = [game("chineseEightBall", "39751353d84229dd303a766eb5085fac6e28de8fed0fc0c485f562e00a4b59bf"),
             game("nineBall", "540d50e05875d63e748a3c3a91ad7990e859a212643cfb6ae0b424ea902133d9")]
    streams = [stream("entry", "34502f8dbbc23cf48f48a151319523b3be180ea78cfae5952c169267ebb47b07"),
               stream("rolling", "69cdd7d0860bce2168ca4c4765f0cd6ac1250e08e47a969b858a653a1f41762d")]
    counts = games[0]["before"] + games[1]["before"]
    result = dict(fusion=fused_conditions(), inputs=hashes, games=games, streams=streams, frozenSlots=list(indices(check(frozen)[0])),
                  synthetic=boundaries(frozen), shots=len(counts), atMostFive=sum(n <= 5 for n in counts),
                  oneSweep=dict(fixed=16*len(counts), active=sum(counts), fiveOrFull=sum(5 if n<=5 else 16 for n in counts)))
    print(json.dumps(result, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main()
