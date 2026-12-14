"""Exercise W1 failure paths using modified in-memory copies of a real capture."""
import copy
import json
import sys
from pathlib import Path

from audit import inspect

original = json.loads(Path(sys.argv[1]).read_bytes())
inspect(original)
for fault in ["missing", "changed speed", "cue moved", "truncated", "wrong shaft", "wrong impact", "wrong pocket", "replay mismatch"]:
    rows = copy.deepcopy(original)
    pair = next(r for r in rows if r["id"] == "left")
    shot = pair["fixed"]
    if fault == "missing":
        rows.pop()
    elif fault == "changed speed":
        pair["speed"] += .1
    elif fault == "cue moved":
        pair["cueXZ"][0] += .01
    elif fault == "truncated":
        shot["termination"] = "interestResolved"
    elif fault == "wrong shaft":
        shot["shaftXZ"] = [-v for v in shot["shaftXZ"]]
    elif fault == "wrong impact":
        shot["impactXZ"] = list(shot["targetAtImpactXZ"])
    elif fault == "wrong pocket":
        hit = next(r["automatic"] for r in rows if r["automatic"]["directPot"])
        event = next(e for e in hit["events"] if e["kind"] == "pocket" and e["ball"] == "object")
        event["other"] = "pocket_0" if event["other"] != "pocket_0" else "pocket_1"
    elif fault == "replay mismatch":
        pair["replayMatched"] = False
    try:
        inspect(rows)
    except ValueError as exc:
        print(f"rejected {fault} ({exc})")
    else:
        raise RuntimeError("unexpected acceptance: " + fault)
