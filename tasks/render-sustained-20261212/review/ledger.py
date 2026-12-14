"""Read only frozen W51/W52 archives. Print JSON to stdout. No app launch."""
import json
import math
from pathlib import Path
import struct
import sys

root = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(root / "tasks/performance-audit-20261209/implementation/w52"))
from trace52 import base, prior, fmt, val, xml, read, sha


def matrix(bits):
    return struct.unpack("<16f", struct.pack("<16I", *bits))


def rotations(bits):
    m = matrix(bits)
    return [m[i] for i in (0, 1, 2, 4, 5, 6, 8, 9, 10)]


def union(spans):
    ns = edge = 0
    for a, b in sorted(spans):
        ns += max(0, b - max(a, edge))
        edge = max(edge, b)
    return round(ns / 1e6, 6)


def gpu(rows, lo, hi):
    spans = {s: [] for s in ("app", "table", "appFragment", "backboardd", "combined", "all")}
    for a, b, kind, fragment in rows:
        if a >= hi or b <= lo:
            continue
        clip = max(a, lo), min(b, hi)
        spans["all"].append(clip)
        if kind == "other":
            continue
        spans["combined"].append(clip)
        if kind == "backboardd":
            spans[kind].append(clip)
            continue
        spans["app"].append(clip)
        if fragment:
            spans["appFragment"].append(clip)
        if kind == "table":
            spans[kind].append(clip)
    return {k: union(v) for k, v in spans.items()}


def cameras(inputs, frames):
    # Independent of the model node. Match the presentation transform only.
    poses = [rotations(i["pose"]) for i in inputs]
    gap = min(math.dist(a, b) for j, a in enumerate(poses) for b in poses[j+1:])
    assert gap > 0
    matched, ratios, ages = [], [], []
    for f in frames:
        assert f["p"] == f["didP"] and sorted([f["w"], f["h"]]) == [1640, 2360]
        p = rotations(f["p"])
        error, j = min((math.dist(p, q), j) for j, q in enumerate(poses))
        i = inputs[j]
        # Require exact translation and a rotation well inside a unique match.
        ok = (error < gap / 100 and i["arrival"] <= f["will"]
              and f["p"][12:15] == i["pose"][12:15])
        matched.append(i["index"] if ok else None)
        ages.append(round((f["swapTime"] - i["sent"]) * 1000, 4) if ok else None)
        if ok:
            ratios.append(error / gap)
    repeated = sum(f["p"] == g["p"] for f, g in zip(frames, frames[1:]))
    same = sum(i is not None and i == j for i, j in zip(matched, matched[1:]))
    return dict(samePoseBits=repeated, sameAssigned=same, indices=matched, sentAgeMS=ages, unmatched=matched.count(None),
                distinct=len({i for i in matched if i and i >= 3}),
                worstRelativeError=max(ratios), minSpacing=gap)


def run(key, published):
    old = key in ("native", "direct")
    folder = ("performance-daily-wave51-20261213/" + key if old else
              "performance-daily-wave52-20261213/" + key + "/direct")
    d = root / "output" / folder
    archive = (read(prior / "identity.json")["raw"] if old else
               read(base / "identity.json")["runs"][key]["raw"])
    hashes = {}
    for name in ("state.json", "display.json", "metal-gpu-intervals.xml"):
        hashes[name] = sha(d / name)
        assert hashes[name] == archive[key + "/" + name if old else name]
    state, display = read(d / "state.json"), read(d / "display.json")
    assert state["pid"] == display["pid"] and hashes["state.json"] == display["raw"]
    assert state["msaa"] and state["rate"] == 60 and not state["closeup"]
    frames = display["frames"]
    cmds = {f["cmd"] for f in frames if f.get("cmd")}
    app_cmds = set()
    rows = []
    for r in xml(d / "metal-gpu-intervals.xml"):
        if fmt(r, "state") != "Active":
            continue
        proc = fmt(r, "process")
        kind = "backboardd" if proc.startswith("backboardd (") else "other"
        if proc.endswith(f"({state['pid']})"):
            cmd = val(r, "cmdbuffer-id")
            app_cmds.add(cmd)
            kind = "table" if cmd in cmds else "app"
        a = val(r, "start")
        rows.append((a, a + val(r, "duration"), kind, fmt(r, "channel-name") == "Fragment"))
    assert cmds <= app_cmds
    bursts, stream = [], []
    for sample in state["samples"]:
        x = sample["inputs"]
        assert len(x) == 30 and all(i["first"] and i["drag"] and i["free"] for i in x)
        stream.extend((i["index"], i["aim"], i["pose"]) for i in x)
        start = x[2]["planned"]
        active = [f for f in frames if f.get("confirmed") and start <= f["swapTime"] < start + .45]
        assert all(f["n"] == sample["n"] for f in active)
        late = [f for f in active if f["swapTime"] >= start + .100]
        lo = round((start + display["offset"]) * 1e9)
        hi = lo + 450000000
        bursts.append(dict(count=len(active), camera=cameras(x, active),
                           lateCamera=cameras(x, late), ms=gpu(rows, lo, hi), middle400ms=gpu(rows, lo+25000000, hi-25000000)))
    assert len(bursts) == 3 and sum(b["count"] for b in bursts) == published["active"]
    result = dict(source=folder, hashes=hashes, bursts=bursts, legacy=published["distinct"],
                  legacyUnassigned=published["unassigned"], swaps=published["active"])
    for field in ("distinct", "unmatched", "samePoseBits", "sameAssigned"):
        result[field] = sum(b["camera"][field] for b in bursts)
    # Keep all swaps. The first two planned inputs are separated from the train.
    for camera in ("camera", "lateCamera"):
        values = [x for b in bursts for x in b[camera]["sentAgeMS"]]
        ages = sorted(x for x in values if x is not None)
        assert min(ages) > 0
        bounds = {"total": len(values), "unknown": values.count(None)}
        for percentile in (50, 95):
            rank = math.ceil(len(values) * percentile / 100)
            low = rank - bounds["unknown"]
            bounds[percentile] = [ages[low-1] if low > 0 else 0,
                                  ages[rank-1] if rank <= len(ages) else None]
        result[camera + "AgeBoundsMS"] = bounds
    for field in ("ms", "middle400ms"):
        result[field] = {k: round(sum(b[field][k] for b in bursts), 4) for k in bursts[0][field]}
    return result, stream


if __name__ == "__main__":
    results = {}
    for name, entry in read(base / "table.json").items():
        results[name], stream = run(name, entry)
        if name == "native":
            reference = stream
        assert stream == reference and len(stream) == 90
    print(json.dumps(results, indent=2))
