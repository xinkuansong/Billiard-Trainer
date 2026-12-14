"""Independent W32 frame accounting. Read completed local archives only."""
from collections import defaultdict
from hashlib import sha256
import json
from math import ceil, isfinite
from pathlib import Path
from statistics import mean

ROOT = Path(__file__).resolve().parents[3]
RUNS = {
    "split": "d778f355c47947dda7205177c7e83963",
    "queued": "3b562828bd7e4debb914e898b20c112c",
    "parallel": "867df849f36741758a7399a63c55e92d",
}


def check(ok, why):
    if not ok:
        raise ValueError(why)


def index(rows, key):
    result = {r[key]: r for r in rows}
    check(len(rows) == len(result), f"duplicate {key}")
    return result


def stats(values):
    v = sorted(values)
    check(v and all(map(isfinite, v)), "empty or invalid interval")
    return dict(mean=round(mean(v), 5), p95=round(v[ceil(.95 * len(v)) - 1], 5))


def summarize(rows):
    return dict(n=len(rows),
                priorGetOverlapCount=sum(r["priorGetOverlap"] > 0 for r in rows),
                encodeDrawOver60Hz=sum(r["encodePlusDraw"] > 1000/60 for r in rows),
                ms={k: stats(r[k] for r in rows) for k in rows[0]},
                prevStillPending=sum(r["beforePreviousScreen"] > 0 for r in rows),
                drawableAfterDraw=sum(r["drawableTail"] > 0 for r in rows),
                drawAfterTarget=sum(r["drawVsTarget"] > 0 for r in rows))


def audit(raw, ref):
    events = defaultdict(list)
    for e in raw["events"]:
        events[e["k"]].append(e)
    inputs = index(raw["inputs"], "i")
    gets = index([e for e in events["get"] if e["custom"]], "j")
    shown = index([e for e in events["on"] if e["custom"]], "j")
    draw, copy = (index(events[k], "seq") for k in ("gpuDraw", "gpuCopy"))
    frames = sorted(events["frame"], key=lambda r: r["seq"])
    index(frames, "seq")
    index(frames, "j")
    totals = defaultdict(list)
    check(set(range(72, 216)).issubset(inputs), "missing input")
    result = {}
    check(len(ref) == 72, "reference size")
    for part in [1, 2]:
        segment = [inputs[72 * part + i] for i in range(72)]
        for r, base in zip(segment, ref):
            check(r["enabled"] and all(r[k] == base[k] for k in ("delta", "pose", "aim")), "input drift")
        lo, hi = segment[0]["start"], segment[-1]["end"]
        check(all(lo <= r["start"] < r["end"] <= hi for r in segment), "invalid window")
        for kind in ("before", "after"):
            state, = [s for s in events[kind] if s["n"] == part]
            check(state["first"] and state["free"] and state["foreground"] and
                  state["fps"] == 60 and state["detail"] == "full", "state drift")
        check(not any(lo <= e["t"] <= hi for e in events["failed"]), "failed frame")
        busy = sum(lo <= e["t"] <= hi for e in events["busy"])
        selected = defaultdict(list)
        for i, f in enumerate(frames):
            keys = [key for key in ("t", "tick") if lo <= f[key] <= hi]
            if not keys and not (f["t"] < lo <= f["encoded"]):
                continue
            check(i > 0 and not f["read"], "missing predecessor or pixel readback")
            prev = frames[i - 1]
            j, seq = f["j"], f["seq"]
            d, c, g = draw[seq], copy[seq], gets[j]
            check(all(e["status"] == 4 and not e["error"] for e in (d, c)), "GPU error")
            check((g["w"], g["h"], g["format"]) == (2360, 1640, 81), "surface drift")
            check(f["get"] <= g["t"] <= g["end"] <= f["acquired"], "wrong drawable")
            will, = [e for e in events["will"] if f["t"] <= e["t"] <= f["encoded"]]
            if lo <= will["t"] <= hi:
                selected["will"].append(seq)
            check(will["custom"], "wrong renderer")
            w, on, prior = will["t"], shown[j]["t"], shown[prev["j"]]["t"]
            check(0 < prior < on and prev["j"] < j, "missing or reversed presentation")
            check(not any(prior < e["t"] < on for e in shown.values()), "missing intervening frame")
            # Use the outer acquire call. Only its uncovered tail can extend this partition.
            ready = max(d["end"], f["acquired"])
            times = [f["tick"], f["t"], w, f["encoded"], d["t"], d["end"], ready, c["t"], c["end"], on]
            check(all(isfinite(t) for t in times) and times == sorted(times), f"bad timeline {seq}")
            labels = ("requestToRender", "renderToWill", "encode", "toDraw", "draw", "drawableTail",
                      "toCopy", "copy", "afterCopy")
            ms = {k: (b-a)*1000 for k, a, b in zip(labels, times, times[1:])}
            check(abs(sum(ms.values()) - (on-f["tick"])*1000) < 1e-7, "not additive")
            ms.update(requestToScreen=(on-f["tick"])*1000, willToScreen=(on-w)*1000,
                      beforePreviousScreen=(prior-c["end"])*1000, screenInterval=(on-prior)*1000,
                      acquireToScreen=(on-f["acquired"])*1000, willToAcquire=(f["acquired"]-w)*1000,
                      drawVsTarget=(d["end"]-f["target"])*1000, renderVsTarget=(f["t"]-f["target"])*1000,
                      copyVsTarget=(c["end"]-f["target"])*1000, screenVsTarget=(on-f["target"])*1000)
            ms["priorGetOverlap"] = max(0, min(d["t"], prev["acquired"]) -
                                        max(f["encoded"], prev["get"])) * 1000
            ms["encodePlusDraw"] = (f["encoded"] - f["t"] + d["end"] - d["t"]) * 1000
            for key in keys:
                selected[key].append(ms)
                totals[key].append(ms)
        check(len(selected["will"]) == sum(lo <= e["t"] <= hi for e in events["will"] if e["custom"]),
              "unpaired render callback")
        result[str(part)] = dict(busy=busy, willCount=len(selected["will"]), render=summarize(selected["t"]), tick=summarize(selected["tick"]))
    result.update(render=summarize(totals["t"]), tick=summarize(totals["tick"]))
    return result


def phase_bins(raw):
    """Group calls by time since last confirmed presentation on the original layer."""
    events = raw["events"]
    gets = sorted((e for e in events if e["k"] == "get" and not e["custom"]), key=lambda e: e["t"])
    on = index([e for e in events if e["k"] == "on" and not e["custom"]], "j")
    arms = index([e for e in events if e["k"] == "arm"], "n")
    windows = {"initial": (gets[0]["t"], min(x["t"] for x in arms.values()))}
    for n in (0, 3):
        if n in arms:
            a = [x for x in raw["inputs"] if x["i"] // 72 == n]
            windows[f"{n}-warmup"] = arms[n]["t"], a[0]["start"]
            windows[f"{n}-active"] = a[0]["start"], a[-1]["end"]
    out = {}
    for name, (lo, hi) in windows.items():
        counts = defaultdict(list)
        excluded = defaultdict(list)
        for i, g in enumerate(gets):
            t = g["t"]
            if not lo <= t < hi:
                continue
            older = [on[x["j"]]["t"] for x in gets[:i] if x["end"] <= t]
            # Restoration follows a period when the original host was detached.
            floor = arms[3]["t"] if name.startswith("3-") else 0
            last = max((v for v in older if floor < v <= t), default=None)
            if on[g["j"]]["t"] == 0:
                excluded["zero"].append(g["j"])
            elif last is None:
                excluded["noPreviousScreen"].append(g["j"])
            else:
                depth = sum(v > t for v in older)
                phase = int((t-last)*1000)
                counts[depth, phase].append((g["end"]-t)*1000)
        out[name] = dict(excluded=excluded, bins=[
            dict(pending=k, elapsedMsFloor=b, n=len(v), above5=sum(x > 5 for x in v), ms=stats(v))
            for (k, b), v in sorted(counts.items())])
    return out


def baseline(raw):
    """Count older observed resources presented after each acquisition began."""
    events = raw["events"]
    gets = sorted((e for e in events if e["k"] == "get" and not e["custom"]), key=lambda e: e["t"])
    index(gets, "j")
    check(all(a["end"] <= b["t"] for a, b in zip(gets, gets[1:])), "concurrent acquisitions")
    on = index([e for e in events if e["k"] == "on" and not e["custom"]], "j")
    q, c = index(raw["groups"], "i"), index(raw["marks"], "i")
    output = {}
    for part in (0, 3):
        segment = [e for e in raw["inputs"] if e["i"] // 72 == part]
        check(len(segment) == 72, "missing nudge")
        start, end = segment[0]["start"], segment[-1]["end"]
        arm, = [e["t"] for e in events if e["k"] == "arm" and e["n"] == part]
        check(arm < start, "missing warmup")
        for label, lo, hi in (("warmup", arm, start), ("active", start, end)):
            bins = defaultdict(list)
            zero = []
            for i, g in enumerate(gets):
                if not lo <= g["t"] < hi:
                    continue
                if on[g["j"]]["t"] == 0:
                    check(label == "warmup", "zero active presentation")
                    zero.append(g["j"])
                    continue
                check(on[g["j"]]["t"] > g["end"], "unconfirmed drawable")
                older = [on[x["j"]]["t"] for x in gets[:i]]
                count = sum(t > g["t"] for t in older)
                bins[count].append((g["end"] - g["t"])*1000)
            check(bins, "missing get")
            output[f"{part}-{label}-zero"] = zero
            output[f"{part}-{label}"] = {
                k: dict(n=len(v), getMs=stats(v), above5=sum(x > 5 for x in v))
                for k, v in bins.items()
            }

        def overlap(a, b):
            return sum(max(0, min(b, g["end"]) - max(a, g["t"])) for g in gets)*1000

        total, covered = 0, 0
        for row in segment:
            i = row["i"]
            a, b, u, v = q[i]["begin"], q[i]["end"], c[i]["commit"], c[i]["done"]
            check(row["start"] <= a <= b <= u <= v <= row["end"], "bad input pairing")
            total += ((b-a)+(v-u))*1000
            covered += overlap(a, b)+overlap(u, v)
        output[f"{part}-coverage"] = dict(
            windowMs=round((end-start)*1000, 4), getMs=round(overlap(start, end), 4),
            queryCommitMs=round(total, 4), overlapMs=round(covered, 4))
    return output


def main():
    out = {}
    for name, run in RUNS.items():
        path = ROOT / "output/local-test-runs" / run / "evidence/W32"
        check(json.loads((path/"done.json").read_bytes())["status"] == "complete", "unfinished")
        data = (path/"motion.json").read_bytes()
        raw = json.loads(data)
        if name == "split":
            by_id = index(raw["inputs"], "i")
            ref = [by_id[i] for i in range(72)]
        out[name] = dict(run=run, sha256=sha256(data).hexdigest(), **audit(raw, ref))
        suffix, build = {"split": ("", 1), "queued": ("b", 0), "parallel": ("c", 0)}[name]
        manifest = json.loads((path.parent/f"identity{build}.json").read_bytes())["changes"]
        view = "CuePhys/Core/Scene/AngleSceneView.swift"
        source = (ROOT/f"output/performance-daily-wave32{suffix}-20261212/diag-display"/view).read_bytes()
        check(sha256(source).hexdigest() == manifest[view], "probe drift")
        check(source.count(b"if Display32.shared.running && Display32.shared.view === scnView {active=true}") == 1,
              "unknown pacing override")
        out[name]["probe"] = dict(viewSHA256=manifest[view], forcesActive=True)
        config = json.loads((path/"config.json").read_bytes())
        check(config["layers"].count("CAMetalLayer") == 1, "ambiguous layer")
        out[name]["originalPhase"] = phase_bins(raw)
        if name == "split":
            out[name]["original"] = baseline(raw)
    print(json.dumps(out, indent=2, allow_nan=False))


if __name__ == "__main__":
    main()
