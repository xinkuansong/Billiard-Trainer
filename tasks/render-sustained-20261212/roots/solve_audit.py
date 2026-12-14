"""Recompute whole-solve pairs from the retained log without rerunning XCTest."""
import hashlib
import json
import math
from pathlib import Path
from statistics import median

if not __debug__:
    raise RuntimeError("assertions required")
here = Path(__file__).resolve().parent
ev = Path("output/local-test-runs/d2736f346f584a87ac470b11b89169b7/evidence")
def read(path):
    return json.loads(path.read_bytes())
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

run = read(ev.parent / "run.json")
assert run["exit_code"] == 0
summary = read(ev / "summary.json")
assert (summary["passedTests"], summary["failedTests"], summary["skippedTests"]) == (1,0,0)
selector = "ArcEndpointSolveTests/testWholeSolveForHeldAim"
assert selector in (ev / "tests.json").read_text()
cmd = read(ev / "cmd.json")
assert any("SWIFT_OPTIMIZATION_LEVEL=-O -only-testing:CuePhysTests/"+selector in arg for arg in cmd["cmd"])
for name, key in [("baseline.json","baseline"), ("candidate.swift.txt","candidate")]:
    assert sha(ev / name) == cmd[key]
assert cmd["fixture"] == sha(Path("tasks/performance-audit-20261209/implementation/w35/solve-test.swift.txt"))
for name in ["SOLVE.md","solver.py"]:
    assert sha(here / name) == sha(ev / name)
base = read(ev / "baseline.json")
for rel, h in read(here.parent / "load/data.json")["source"]["checked"].items():
    if "/Physics/" in rel:
        assert base[rel]["sha256"] == h
caller = "CuePhys/Core/Physics/CollisionDetector.swift"
test = "CuePhysTests/PhysicsPerformanceTests.swift"
assert set(cmd["changes"]) == {caller, test}
assert sha(ev / "diagnostic.swift.txt") == cmd["changes"][caller]["sha256"]
assert sha(Path(test)) == base[test]["sha256"]
assert hashlib.sha256(Path(test).read_bytes()+b"\n"+(ev / "test.swift.txt").read_bytes()).hexdigest() == cmd["changes"][test]["sha256"]
assert "Pocket pipe table: geometry and binary checksums match" in (ev / "command.log").read_text()

rows = []
for line in (ev / "test.log").read_text().splitlines():
    if "ArcCompare pair " not in line:
        continue
    i, noise, j, first, cpu0, cpu1, wall0, wall1, calls, size, same = line.split("ArcCompare pair ")[1].split()
    i, j = int(i), int(j)
    assert i == len(rows) and noise == str(i%5==0).lower()
    assert j == (i//5 if i%5==0 else i-i//5-1)
    assert first == str((j+j//8)%2==0).lower()
    assert same == "true" and min(map(int,[cpu0,cpu1,wall0,wall1,calls,size])) > 0
    group = "aa" if i%5==0 else ("ab" if first=="true" else "ba")
    rows.append(dict(group=group,step=j%8,cpu=[int(cpu0),int(cpu1)],wall=[int(wall0),int(wall1)],
                     calls=int(calls),size=int(size)))
assert len(rows) == 40
out = dict(run=run["id"], log=sha(ev/"test.log"), baseline=cmd["baseline"], candidate=cmd["candidate"])
for metric in ["cpu","wall"]:
    groups = {k:[] for k in ("aa","ab","ba")}
    times = [[],[]]
    for r in rows:
        a,b = r[metric]
        groups[r["group"]].append(100*(1-b/a))
        if r["group"] != "aa":
            times[0].append(a/1e6)
            times[1].append(b/1e6)
    assert [len(x) for x in groups.values()] == [8,16,16]
    ratios = groups["ab"]+groups["ba"]
    limit = max(5,2*median(map(abs, groups["aa"])))
    out[metric] = dict(medianMS=list(map(median,times)),
        p95MS=[sorted(x)[math.ceil(.95*len(x))-1] for x in times],
        saving=median(ratios), positive=sum(x>0 for x in ratios), aaAbs=median(map(abs,groups["aa"])),
        ab=median(groups["ab"]),ba=median(groups["ba"]))
    if metric == "cpu":
        out[metric].update(gate=limit,passed=median(ratios)>limit and min(out[metric]["ab"],out[metric]["ba"])>0)
out["rowsNS"] = rows
print(json.dumps(out, indent=2))
