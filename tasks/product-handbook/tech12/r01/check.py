"""Read-only reconciliation of R01 after applying the approved write inventory patch.
Run from the project root. The release gate remains authoritative for route drift.
"""
from pathlib import Path
import runpy

here = Path(__file__).resolve().parent
prior = here.parents[1] / "resolution"
verify = runpy.run_path("scripts/verify_v47_ui_baseline.py")
paths = verify["WRITE_SURFACES"].read_text().splitlines()
actual = verify["current_write_surface_files"]()
assert paths == actual and len(set(actual)) == len(paths)
assert "CuePhysTests/BTShotHUDBarRenderTests.swift" in paths
assert "CuePhysUITests/V29W6HistoryKindUITests.swift" in paths
assert "CuePhysTests/V29W6HistoryStatisticsKindTests.swift" not in paths
assert verify["verify_write_surfaces"]() == len(paths)
before = (prior / "engineering/current-write.txt").read_text().splitlines()
print("write surfaces", len(paths), "pre-patch scanner", len(before))
print("newly detected", sorted(set(paths) - set(before)))
print("screenshots", verify["verify_screenshots"]())
base = verify["parse_hash_manifest"](verify["ROUTE_SIGNATURES"])
previous = verify["parse_hash_manifest"](prior / "engineering/current-route.sha256")
current = verify["current_route_signatures"]()
print("route signatures", len(base), "->",len(current))
print("changed", sum(current[k]!=base[k] for k in base.keys() & current.keys()))
print("added",sorted(current.keys()-base.keys()))
print("removed",sorted(base.keys()-current.keys()))
print("changed since independent review", sorted(p for p in previous.keys()|current.keys() if previous.get(p)!=current.get(p)))
try:
    count = verify["verify_routes"]()
except SystemExit as error:
    print("verify_routes exit",error.code)
    raise
else:
    print("verify_routes PASS",count)
