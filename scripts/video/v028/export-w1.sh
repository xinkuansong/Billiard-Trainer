#!/bin/bash
# Usage: bash scripts/video/v028/export-w1.sh <xcresulttool-attachments-directory> <new-output-directory>
set -euo pipefail
mkdir -p "$2"
python3 - "$1" "$2" <<'PY'
import json
import sys
from pathlib import Path
src, dest = map(Path, sys.argv[1:])
items = [a for t in json.loads((src / "manifest.json").read_text())
         if "V028AimingTests/test_sameInput_fixedVersusAuto_replaysFinalChoice" in t["testIdentifier"]
         for a in t["attachments"] if a["suggestedHumanReadableName"].startswith("V028-W1")]
if len(items) != 1:
    sys.exit("Expected exactly one V028-W1 attachment")
name = items[0]["exportedFileName"]
if Path(name).name != name or (src / name).is_symlink():
    sys.exit("Unexpected attachment path")
with (dest / "W1.json").open("xb") as f:
    f.write((src / name).read_bytes())
PY
python3 -B scripts/video/v028/audit.py "$2/W1.json" > "$2/RESULTS.md"
python3 -B scripts/video/v028/review.py "$2/W1.json" > "$2/review.html"
python3 -B scripts/video/v028/check_evidence.py "$2/W1.json"
