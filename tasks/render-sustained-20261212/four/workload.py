"""Offline workload mix from the recorded sessions. No estimate of energy or app FPS."""
from collections import Counter
from hashlib import sha256
import json
from math import isfinite
from pathlib import Path
from statistics import mean

BASE = Path(__file__).resolve().parents[3] / "output/render-regression-20261126/wireless"
GAME = "full-game-01"


def check(ok, reason):
    if not ok:
        raise ValueError(reason)


def read_run(run):
    root = BASE / run
    hashes = {}

    def read(file):
        data = (root/file).read_bytes()
        hashes[file] = sha256(data).hexdigest()
        return data

    meta = json.loads(read("metadata.json"))
    check(not meta["streamErrors"] and not meta["qualityOrFrameRateChanged"], "collection changed")
    check(meta["pid"] == meta["pidAfter"] == 693, "unexpected process")
    zero = meta["startHostUnix"]
    if run == GAME:
        zero = json.loads(read("operation-cue.json"))["beginInstructionHostUnix"]
        duration = json.loads(read("user-completed.json"))["hostUnix"] - zero
        windows = {"session": (0, duration), "first180": (0, 180), "middle": (60, 150),
                   "tail": (210, 320), "transition": (180, 210)}
    else:
        windows = {"selected": {"aim-02": (19, 59.8), "shots-01": (2, 47.8)}[run]}
    rows = [json.loads(x) for x in read("samples.jsonl").splitlines()]
    check(Counter(x["kind"] for x in rows) == meta["counts"], "row count")
    gpu, cpu = [], []
    for x in rows:
        v = x["value"]
        t = x["hostUnix"]-zero
        if x["kind"] == "graphics" and x["hostUnix"]-meta["startHostUnix"] > 1:
            load, screen = v["Device Utilization %"], v["CoreAnimationFramesPerSecond"]
            check(0 <= load <= 100 and isfinite(screen) and screen >= 0, "invalid graphics")
            gpu.append((t, load, screen, v["XRVideoCardRunTimeStamp"]))
        elif x["kind"] == "cpu" and "Processes" in v:
            a = meta["processAttributes"]
            values = v["Processes"][str(meta["pid"])]
            check(len(a) == len(values) == len(set(a)), "columns")
            d = dict(zip(a, values))
            check(d["pid"] == meta["pid"] and d["name"] == "CuePhys", "wrong app")
            cpu.append((t, d["cpuTotalSystem"]+d["cpuTotalUser"], v["EndMachAbsTime"]))
    check(all(b[0] > a[0] and b[3] > a[3] for a, b in zip(gpu, gpu[1:])), "graphics clock")
    check(all(b[0] > a[0] and b[1] >= a[1] and b[2] > a[2] for a, b in zip(cpu, cpu[1:])), "CPU clock")
    summary = {"sha256": hashes, "windows": {}}
    for key, (lo, hi) in windows.items():
        g = [r for r in gpu if lo <= r[0] < hi]
        c = [r for r in cpu if lo <= r[0] < hi]
        check(g and len(c) >= 2, "missing samples")
        cpu_seconds = (c[-1][1] - c[0][1]) / 1e9
        elapsed = (c[-1][2] - c[0][2]) * meta["machTimeInfo"][1] / meta["machTimeInfo"][2] / 1e9
        total = sum(x[1] for x in g)
        check(total > 0 and elapsed > 0, "empty workload")
        out = dict(hostBounds=[lo, hi], appCPUSeconds=round(cpu_seconds, 4),
                   cpuSampleSpanSeconds=round(elapsed, 4), cpuPercentOneCore=round(100*cpu_seconds/elapsed, 2),
                   nGraphics=len(g), meanDeviceGPUPercent=round(total/len(g), 3),
                   meanScreenUpdates=round(mean(x[2] for x in g), 3), sumDeviceGPUSamples=total,
                   highGPU=sum(x[1]>=90 for x in g), highGPUAnd58=sum(x[1]>=90 and x[2]>=58 for x in g))
        # Ratios use equally spaced graphics samples, not charging or energy counters.
        gaps = [b[3]-a[3] for a,b in zip(g,g[1:])]
        out["graphicsMaxToMinGapRatio"] = round(max(gaps)/min(gaps), 4)
        out["atLeastScreenUpdates"] = {}
        for rate in (50, 55, 58, 60):
            subset = [r for r in g if r[2] >= rate]
            out["atLeastScreenUpdates"][rate] = dict(n=len(subset),
                shareOfDeviceGPUSampleSum=round(sum(x[1] for x in subset)/total, 5))
        summary["windows"][key] = out
    return summary


if __name__ == "__main__":
    print(json.dumps({r: read_run(r) for r in [GAME, "aim-02", "shots-01"]}, indent=2, allow_nan=False))
