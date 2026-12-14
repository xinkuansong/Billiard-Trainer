#!/bin/bash
# Run without arguments for new calibration. Reuse only that held build for later passes.
set -euo pipefail
export V028_EDITION=w6
if [[ $# == 0 ]]; then
    V028_FULL=0 exec bash scripts/video/v028/run-w5.sh
fi
[[ "$1" =~ ^[a-f0-9]{32}$ && "$2" =~ ^(proof|film)[0-9]+$ ]]
d="$PWD/output/local-test-runs/$1"
w="$d/work"
e="$d/evidence/$2"
python3 - "$d/run.json" <<'PY'
import sys,json
r=json.load(open(sys.argv[1]))
assert r['task']=='v028-w6' and r['state']!='running'
PY
mkdir "$e"
cp "$d"/evidence/{replay.json,timeline.json,toolchain.txt} "$e/"
cmp tasks/video-v028/w4/timeline.json "$e/timeline.json"
cmp tasks/video-v028/w3/replay.json "$e/replay.json"
export V028_FULL=0
if [[ "$2" == film* ]]; then
    export V028_FULL=1
    cmp scripts/video/v028/PerspectiveLesson.swift "$w/approved-source.swift"
    cmp "$w/src/CuePhysTests/V028AimingTests.swift" "$w/approved-build.swift"
else
    python3 -B scripts/video/v028/prepare_capture.py "$w/src" "$e"
    xcrun swiftc -frontend -parse -D V028_LESSON "$e/compiled.swift"
    ( cd "$w/src"
      xcodebuild build-for-testing -project CuePhys.xcodeproj -scheme CuePhys -configuration Debug -enableCodeCoverage NO \
        -derivedDataPath "$w/dd" -destination 'generic/platform=iOS Simulator' ARCHS=arm64 -jobs 8 \
        'SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) V028_LESSON' \
        -only-testing:CuePhysTests/V028CaptureTests/testCapture -resultBundlePath "$e/build.xcresult" > "$e/build.log" 2>&1 || {
            grep -m12 'error:' "$e/build.log"; exit 1; } )
fi
python3 scripts/simulator_fleet.py run --task v028-w6 --role "${V028_ROLE:-large-phone}" -- \
    bash scripts/video/v028/run-w5.sh --lease "$w" "$e" '{udid}'
if [[ $V028_FULL == 0 ]]; then
    cp scripts/video/v028/PerspectiveLesson.swift "$w/approved-source.swift"
    cp "$e/compiled.swift" "$w/approved-build.swift"
fi
