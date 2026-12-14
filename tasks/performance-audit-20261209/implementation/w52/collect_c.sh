#!/bin/bash
# One signed package. Never rerun an existing capture or modify a reference.
set -eu
here=$(dirname "$0")
w51="$here/../w51"
out="$1"
app="$out/equal"
ref="$2"
device="$3"
test ! -d "$app/direct"
test -f "$app/summary.json"
python3 -B -u "$here/device_c.py" "$device" "$app" install
python3 -B -u "$here/device_c.py" "$device" "$app" direct
python3 -B -u "$w51/export.py" "$app/direct" >"$app/direct/export.log" 2>&1
python3 -B -u "$w51/export.py" "$app/direct" display-surface-queue metal-gpu-intervals metal-command-buffer-completed >>"$app/direct/export.log" 2>&1
python3 -B "$w51/link.py" "$app/direct" >"$app/direct/join.log" 2>&1
python3 -B "$w51/display.py" "$app/direct" >"$app/direct/display.log" 2>&1
python3 -B "$here/profile.py" "$app" "$app" equal >"$out/cprofile.log"
for check in poses onset requests; do
    python3 -B "$here/$check.py" "$ref" "$out/trial" "$out/handoff" "$app" >"$out/$check.log"
done
python3 -B "$here/windows.py" "$app" "$ref" c > "$out/cwindows.log"
python3 -B "$here/read.py" "$app" "$ref" c >"$out/cread.log" 2>&1
