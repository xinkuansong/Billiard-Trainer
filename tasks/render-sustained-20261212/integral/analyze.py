"""Read existing sealed artifacts only. Recompute GPU comparisons and camera reuse limits."""
from pathlib import Path
from statistics import mean, median
from collections import Counter, OrderedDict
from itertools import groupby
import hashlib
import json

if not __debug__:
    raise RuntimeError("assertions required")
here = Path(__file__).resolve().parent
runs = Path("output/local-test-runs")
mac = runs / "ebffee573e61491fa5bcc3a20ba81b78"
live = runs / "be710c2709dd41da8b32561096a58dee"


def read(run, name):
    buf = (run / "evidence" / name).read_bytes()
    hashes = json.loads((run / "run.json").read_bytes())["evidence_sha256"]
    assert hashlib.sha256(buf).hexdigest() == hashes[name]
    return json.loads(buf)


def motion(key):
    result = read(mac, key + ".json")
    frames = result["frames"]
    assert all(f["a"] == f["back"] for f in frames)
    stats = dict(frames=len(frames), device=result["gpu"],
                 pixels=max(f["diff"]["changedPixels"] for f in frames),
                 peak=max(f["diff"]["maximumChannelDifference"] for f in frames))
    if key.split("-")[1] not in ("yaw", "spread", "roll"):
        return stats
    rows = read(mac, key + "-time.json")
    assert len(rows) == 18 and len(frames) == 12
    stats["thermal"] = dict(Counter(r["thermal"] for r in rows))
    for field in ["gpu", "wall", "encode"]:
        deltas = dict(AA=[], AB=[], BA=[])
        for i, order in enumerate(["AA","AB","BA","AB","AA","BA","AB","BA","AA"]):
            pair = rows[2*i:2*i+2]
            for r, arm in zip(pair, order.lower()):
                assert r["pair"] == i and r["aa"] == (order == "AA")
                assert r["first"] == frames[0][arm] and r["tail"] == frames[-1][arm]
                assert len(r[field]) == 12 and min(r[field]) > 0
            if order != "AA":
                assert [r["arm"] for r in pair] == ([0,1] if order == "AB" else [1,0])
            a,b = [mean(r[field]) for r in (pair[::-1] if order == "BA" else pair)]
            deltas[order].append(100 * (1 - b/a))
        gains = deltas["AB"] + deltas["BA"]
        costs = {}
        for arm in [0,1]:
            times = sorted(x for r in rows if r["arm"] == arm and not r["aa"] for x in r[field])
            assert len(times) == 72
            costs["AB"[arm]] = dict(median=median(times),p95=times[68])
        stats[field] = dict(ms=costs,gain=median(gains), noise=median(map(abs,deltas["AA"])),
                            ab=median(deltas["AB"]), ba=median(deltas["BA"]),
                            positive=sum(d > 0 for d in gains), pairs=deltas)
    g = stats["gpu"]
    stats["pass"] = (g["gain"] >= 5 and g["gain"] > 2*g["noise"] and
                     min(g["ab"], g["ba"]) > 0 and stats["wall"]["gain"] >= 0)
    return stats


def reuse(tag):
    events = read(live, tag + "/motion.json")["events"]
    def rows(k):
        return sorted([r for r in events if r["k"] == k], key=lambda x:x["t"])
    wills, gets = rows("will"), rows("get")
    ons = {r["j"]:r for r in rows("on")}
    assert len(wills) == len(gets) == len(ons) == len(rows("on"))
    assert set(ons) == {g["j"] for g in gets}
    for i,(w,g) in enumerate(zip(wills,gets)):
        assert w["t"] <= g["t"] <= g["end"] <= ons[g["j"]]["callback"]
        assert i+1 == len(wills) or g["t"] < wills[i+1]["t"]
        assert not w["custom"] and not g["custom"] and len(w["pose"]) == 16
    output = {}
    for n,label in enumerate(["first","third"]):
        inputs = sorted([r for r in events if r["k"]=="input" and r["n"]==n], key=lambda x:x["i"])
        assert len(inputs) == 72
        t0,t1 = inputs[0]["wake"], next(r["t"] for r in rows("release") if r["n"]==n)
        selected = [(w,ons[g["j"]]) for w,g in zip(wills,gets) if t0<=w["t"]<t1]
        runs = [list(group) for _,group in groupby(selected,key=lambda x:x[0]["pose"])]
        sizes = [len(run) for run in runs]
        hits = [sum(max(0,count-d) for count in sizes) for d in (1,2,3)]
        # One published static layer per run. Count only frames AFTER the first
        # presentation callback, not command completion or an implied GPU fence.
        ready = sum(w["t"] >= run[0][1]["callback"] for run in runs for w,_ in run[1:])
        assert ready <= hits[0]
        # Alternative upper bound for revisiting older poses on a reversing gesture.
        # Immediate readiness, zero overhead, no invalidation except eviction.
        lru = {}
        for length in [1,2,4,8,16,32]:
            entries = OrderedDict()
            seen = 0
            for w,_ in selected:
                pose = tuple(w["pose"])
                seen += int(pose in entries)
                entries[pose] = True
                entries.move_to_end(pose)
                if len(entries) > length:
                    entries.popitem(last=False)
            lru[length] = seen
        assert lru[1] == hits[0]
        repeats = lambda name: sum(a[name]==b[name] for a,b in zip(inputs,inputs[1:]))
        output[label] = dict(idealLRU=lru, adjacentAimRepeats=repeats("aim"), frames=len(selected), runs=dict(Counter(sizes)), hits=hits,
                             afterCallback=ready, distinctPoses=len({tuple(r["pose"]) for r in inputs}), adjacentInputRepeats=repeats("pose"),
                             mainCPUms=sum(x["cpu"] for x in inputs),
                             elapsedMs=(t1-t0)*1000)
    return output


res = {route+"-"+key:motion(route+"-"+key) for route in ["W30","B3"]
       for key in ["yaw","roll","spread","fade","edge","high","empty"]}
camera = {tag:reuse(tag) for tag in ("A1","B1","B2","A2")}
for label in ["first","third"]:
    bs = [camera[tag][label] for tag in ("B1","B2")]
    count = sum(t["frames"] for t in bs)
    hits = [sum(t["hits"][i] for t in bs) for i in range(3)] + [sum(t["afterCallback"] for t in bs)]
    camera[label] = dict(count=count, hits=hits, rates=[n/count for n in hits],
                         requiredShare=[(1-55/75)*count/n if n else None for n in hits])
    print(label, camera[label])
for k,v in res.items():
    if "pass" in v:
        print(k,v["thermal"],*[round(v["gpu"][field],3) for field in ["gain","noise","ab","ba"]],
              round(v["wall"]["gain"],3),v["pass"])
(here / "report.json").write_text(json.dumps(dict(scene=res, camera=camera),indent=2)+"\n")
