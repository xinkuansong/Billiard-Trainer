"""Summarize queue timing for the original and two modified display paths.
Arguments are the three evidence/W32 directories in report order.
"""
import json
from pathlib import Path
from statistics import mean
import sys

def file_at(root, name):
    return json.loads((root / (name + ".json")).read_bytes())

def inspect(root, original):
    motion = file_at(root, "motion")
    ev = motion["events"]
    inputs = {x["i"]: x for x in motion["inputs"]}
    spans = [(inputs[n]["start"], inputs[n + 71]["end"]) for n in (72, 144)]
    def active(event):
        return any(a <= event["t"] <= b for a, b in spans)
    def index(kind, key):
        rows = [e for e in ev if e["k"] == kind]
        result = {e[key]: e for e in rows}
        assert len(result) == len(rows)
        return result
    display = index("on", "j")
    draw = index("gpuDraw", "seq")
    copy = index("gpuCopy", "seq")
    frames = [e for e in ev if e["k"] == "frame"]
    cur = sorted(filter(active, frames), key=lambda x:x["seq"])
    busy = [e for e in ev if e["k"] == "busy" and active(e)]
    assert all(not e["read"] for e in cur)
    assert all(draw[e["seq"]]["status"] == copy[e["seq"]]["status"] == 4 for e in cur)
    t = [display[e["j"]]["t"] for e in cur]
    poses = {tuple(e["pose"]) for e in ev if e["k"]=="will" and active(e)}
    return dict(
        pid=file_at(root, "done")["pid"], count=len(cur),
        missingOrZero=sum(x<=0 for x in t),nonIncreasing=sum(x>=y for x,y in zip(t,t[1:])),
        unknownVsOriginalFullWindow=len(poses-original),
        busyInsideGet=sum(any(f["get"]<=b["t"]<=f["acquired"] for f in frames) for b in busy),
        busyWhileTwoGPUSlotsOutstanding=sum(sum(f["t"]<=b["t"]<copy[f["seq"]]["end"] for f in frames)==2 for b in busy),
        gpuDrawCompleteBeforeAcquire=sum(f["acquired"]>draw[f["seq"]]["end"] for f in cur),
        gpuDrawOverRefresh=sum(draw[f["seq"]]["end"]-draw[f["seq"]]["t"]>1/60 for f in cur),
        encodeToGPUMeanMs=1000*mean(draw[f["seq"]]["t"]-f["encoded"] for f in cur),
        encodeToAcquireBeginMeanMs=1000*mean(f["get"]-f["encoded"] for f in cur),
        readbackPresentedTime=display[file_at(root,"pixels")["j"]]["t"]
    )

if __name__ == "__main__":
    roots = list(map(Path, sys.argv[1:]))
    assert len(roots) == 3
    ref = {tuple(e["pose"]) for e in file_at(roots[0],"motion")["events"] if e["k"]=="will" and not e["custom"]}
    print(json.dumps([inspect(root,ref) for root in roots],indent=2))
