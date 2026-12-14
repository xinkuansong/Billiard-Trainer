#!/bin/bash
set -eu
W="$QIUJI_TEST_WORK"
E="$QIUJI_TEST_EVIDENCE"
R=$(cd "$W/../../../.." && pwd)
N="$R/tasks/i18n-20261213/real"
read -r tag role language tests < "$E/start-$1"
mkdir "$E/$tag"
sed "s/LANGUAGE_CODE/$language/" "$N/RealTests.swift" > CuePhysUITests/RealTests.swift
python3 "$N/apply.py" "$language" "$W" "$E/$tag"
cp CuePhysUITests/RealTests.swift "$E/$tag/"
bash "$N/build.sh" >"$E/$tag/build.log" 2>&1 || { tail -10 "$E/$tag/build.log"; exit 1; }
cd "$R"
for attempt in {1..60}; do
    code=0
    python3 scripts/simulator_fleet.py run --role "$role" --task "real-i18n-$tag" -- bash "$N/capture.sh" '{udid}' "$tag" "$tests" > "$E/$tag/fleet.log" 2>&1 || code=$?
    cat "$E/$tag/fleet.log"
    if [ -f "$E/$tag/test.log" ] || ! grep -q 'Device is already in use' "$E/$tag/fleet.log"; then exit "$code"; fi
    sleep 5
done
exit "$code"
