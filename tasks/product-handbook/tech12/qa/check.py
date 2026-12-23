"""Read-only current source and historical manifest comparison. Run at repository root."""
import csv
import hashlib
import json
import re
import runpy
from pathlib import Path

here = Path(__file__).resolve().parent
root = here.parents[3]
assert Path.cwd() == root
route = runpy.run_path(str(root / "scripts/verify_v47_ui_baseline.py"))
current = route["current_route_signatures"]()
recorded = route["parse_hash_manifest"](root / "tasks/product-handbook/resolution/engineering/current-route.sha256")
baseline = route["parse_hash_manifest"](route["ROUTE_SIGNATURES"])
pbx = (root / "CuePhys.xcodeproj/project.pbxproj").read_text()
hosts = []
with (here / "hosts.tsv").open() as stream:
    for row in csv.DictReader(stream, delimiter="\t"):
        files = list((root / "CuePhys").rglob(row["view"] + ".swift"))
        assert len(files) == 1, row["view"]
        path = files[0]
        rel = str(path.relative_to(root))
        contents = path.read_text()
        lines = [n for n, line in enumerate(contents.splitlines(), 1) if row["anchor"] in line]
        assert lines, row["view"]
        assert f"/* {path.name} in Sources */," in pbx, rel
        hosts.append(dict(row, path=rel, anchor_lines=lines,
                          sha256=hashlib.sha256(path.read_bytes()).hexdigest(),
                          previous_route_signature=recorded.get(rel),
                          current_route_signature=current.get(rel),
                          route_window_equal_to_previous=recorded.get(rel) == current.get(rel)))
assert len(hosts) == 13
selectors = []
for selector in (here / "selectors.txt").read_text().splitlines():
    target, suite, method = selector.split("/")
    matches = []
    for path in (root / target).rglob("*.swift"):
        contents = path.read_text()
        # Match a top-level class or extension up to its closing brace, not a neighbouring suite.
        for block in re.finditer(rf"(?:class|extension) {suite}\b.*?\n}}", contents, re.S):
            declaration = re.search(rf"\bfunc {method}\(", block.group())
            if declaration:
                line = contents.count("\n", 0, block.start() + declaration.start()) + 1
                matches.append((str(path.relative_to(root)), line))
    assert len(matches) == 1, (selector, matches)
    selectors.append(dict(selector=selector, path=matches[0][0], line=matches[0][1]))
print(json.dumps({
    "scope": "static source inspection only",
    "hosts": hosts,
    "selectors": selectors,
    "route_signature_counts": {"baseline":len(baseline), "previous_review":len(recorded), "current":len(current)},
    "changed_since_previous_review": sorted(p for p in recorded.keys() | current.keys() if recorded.get(p) != current.get(p)),
    "different_from_baseline": sorted(p for p in baseline.keys() | current.keys() if baseline.get(p) != current.get(p))
}, ensure_ascii=False, indent=2))
