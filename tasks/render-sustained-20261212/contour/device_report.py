"""Recompute A16 statistics from SHA-checked samples and raw BGRA8 images."""
import hashlib, json, math, statistics, sys, zlib
from pathlib import Path

if not __debug__:
    raise RuntimeError("assertions required")
parent = Path(sys.argv[1]).resolve()
ev = parent / "evidence"
hashes = json.loads((parent / "run.json").read_bytes())["evidence_sha256"]
folder = ev / "Lamps"
smith = "Smith.swift" in hashes
target = Path(__file__).resolve().parent
if smith: target = target.parent / "grid"
def read(f):
    p = folder / f
    data = p.read_bytes()
    assert hashlib.sha256(data).hexdigest() == hashes[str(p.relative_to(ev))]
    return data

def info(name):
    return json.loads(read(name + ".json"))

start = info("started")
end = info("done")
assert end["status"] == "complete" and start["pid"] == end["pid"]
output = dict(run=parent.name, seconds=end["time"]-start["time"], os=start["os"])
for label in ["third","first"]:
    cfg, trial, shader, scene = [info(label+s) for s in ["-config","","-shader","-start"]]
    assert all(d["pid"] == start["pid"] for d in (cfg,trial,shader,scene))
    assert cfg["w"] == 2360 and cfg["h"] == 1640 and len(scene["lights"]) == 2
    assert scene["source"] and all(h == shader["A"] for h in scene["source"])
    for arm,name in zip("AB",["W","S" if smith else "T"]):
        base = parent.parent / ("e8456009243940769697f884824492dc/evidence" if smith else "245706cf640e49adb31cd0e3018c0934/evidence")
        assert shader[arm] == hashlib.sha256((base / ("W30-"+name+".surface")).read_bytes()).hexdigest()
    rows = trial["samples"]
    assert len(rows) == 18
    pairs = dict(AA=[],AB=[],BA=[])
    times = dict(A=[],B=[])
    for i,order in enumerate(["AA","AB","BA","BA","AA","AB","AB","BA","AA"]):
        a,b = rows[i*2:i*2+2]
        for side,r in enumerate([a,b]):
            assert (r["pair"],r["side"],r["arm"]) == (i,side,order[side])
            assert len(r["ms"]) == 8 and min(r["ms"])>0 and r["thermal"]<2
            if order != "AA":
                times[r["arm"]].extend(r["ms"])
        if order == "BA":
            a,b = b,a
        pairs[order].append(100*(1-sum(b["ms"])/sum(a["ms"])))
    images = {}
    for r in trial["images"]:
        assert r["lights"] == scene["lights"]
        images[r["key"]] = r["sha"]
    assert images["before"] == images["same"] == images["restore"] == images["endA"]
    assert images["candidate"] == images["endB"]
    def pixels(key):
        sha = images[key]
        data = read(label+"-"+sha+".deflate")
        try:
            buf = zlib.decompress(data,-15)
        except zlib.error:
            buf = zlib.decompress(data)
        assert len(buf) == cfg["w"]*cfg["h"]*4 and hashlib.sha256(buf).hexdigest() == sha
        return buf
    a,b = pixels("before"),pixels("candidate")
    diff = [i for i,(x,y) in enumerate(zip(memoryview(a).cast("I"),memoryview(b).cast("I"))) if x!=y]
    peak = max((abs(a[j]-b[j]) for i in diff for j in range(4*i,4*i+4)),default=0)
    med = statistics.median
    gains = pairs["AB"]+pairs["BA"]
    noise = med(map(abs,pairs["AA"]))
    passed = med(gains)>5 and med(gains)>2*noise and min(med(pairs[k]) for k in ("AB","BA"))>0
    summary = {k:dict(median=med(v),p95=sorted(v)[math.ceil(.95*len(v))-1]) for k,v in times.items()}
    passed = passed and summary["B"]["p95"]<=summary["A"]["p95"] and peak<=3 and len(diff)<cfg["w"]*cfg["h"]*.05
    output[label] = dict(ms=summary, gain=med(gains), noise=noise, wins=sum(x>0 for x in gains),
                         passed=passed, pixels=len(diff), peak=peak, pairs=pairs, images=images,
                         thermal=sorted(set(r["thermal"] for r in rows)), cfg=cfg,shader=shader)
    print(label,summary,med(gains),noise,passed,len(diff),peak)
(target/"device.json").write_text(json.dumps(output,indent=2)+"\n")
