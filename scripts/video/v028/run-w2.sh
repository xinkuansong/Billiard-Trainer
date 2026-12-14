#!/bin/bash
# Run at repository root. Only compile the sampler inside the cloned study target.
set -euo pipefail
if [[ "${1:-}" != --prepared ]]; then
    exec python3 scripts/local_test_lifecycle.py run --task v028-w2 -- /bin/bash "$0" --prepared '{work}' '{evidence}'
fi
w=$2
e=$3
root=$PWD
[[ "$w" == "$QIUJI_TEST_WORK" && "$e" == "$QIUJI_TEST_EVIDENCE" ]]
if [[ ! -d "$w/src" ]]; then
    mkdir "$w/src"
    cp -cR CuePhys CuePhysTests CuePhysUITests CuePhysLiveActivity CuePhys.xcodeproj Config Packages "$w/src/"
    ln -s "$PWD/scripts" "$w/src/scripts"
    sed -i '' 's/PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys/PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys.v028study/g' "$w/src/CuePhys.xcodeproj/project.pbxproj"
fi
cd "$w/src"
grep -q 'PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys.v028study;' CuePhys.xcodeproj/project.pbxproj
grep -q 'V028AimingTests.swift in Sources' CuePhys.xcodeproj/project.pbxproj
test ! -L CuePhysTests/V028AimingTests.swift
cp scripts/video/v028/V028DistanceTests.swift CuePhysTests/V028AimingTests.swift
shasum -a 256 scripts/video/v028/V028DistanceTests.swift CuePhys/Core/Physics/*.swift \
    CuePhys/Core/Scene/{AngleSceneCalculator,CueStick,TrajectoryRenderer}.swift \
    CuePhys/Features/AngleTraining/{AimingMethodsGeometry,AimingCorrectionMath}.swift \
    CuePhys/Core/Training/TrainingQuestionBank.swift > "$e/sources.sha256"
fingerprint=$(shasum -a 256 "$e/sources.sha256" | cut -d' ' -f1)
printf '\nprivate let v028SourceID = "%s"\n' "$fingerprint" >> CuePhysTests/V028AimingTests.swift
opts=(-project "$w/src/CuePhys.xcodeproj" -scheme CuePhys -configuration Debug -enableCodeCoverage NO -derivedDataPath "$w/dd" -only-testing:CuePhysTests/V028DistanceTests)
xcodebuild build-for-testing "${opts[@]}" -destination 'generic/platform=iOS Simulator' ARCHS=arm64 -jobs 6 \
    -resultBundlePath "$e/build.xcresult" > "$e/build.log" 2>&1 || { grep 'error:' "$e/build.log" | head -20; exit 1; }
cd "$root"
python3 scripts/simulator_fleet.py run --task v028-w2 --role "${V028_ROLE:-notch-phone}" -- \
    xcodebuild test-without-building "${opts[@]}" -destination 'platform=iOS Simulator,id={udid}' \
    -parallel-testing-enabled NO -collect-test-diagnostics never -resultBundlePath "$e/tests.xcresult" \
    > "$e/tests.log" 2>&1 || { tail -25 "$e/tests.log"; exit 1; }
xcrun xcresulttool get test-results summary --path "$e/tests.xcresult" > "$e/summary.json"
xcrun xcresulttool export attachments --path "$e/tests.xcresult" --output-path "$e/attachments"
python3 - "$e" <<'PY'
import json, sys
from pathlib import Path
e = Path(sys.argv[1])
s = json.loads((e/'summary.json').read_text())
if s['passedTests'] != 2 or s['totalTestCount'] != 2 or s['skippedTests'] or s['failedTests']:
    sys.exit('Expected two passing W2 tests without skips')
src = e/'attachments'
items = [a for t in json.loads((src/'manifest.json').read_text()) if 'V028DistanceTests/' in t['testIdentifier']
         for a in t['attachments'] if a['suggestedHumanReadableName'].startswith('W2')]
if len(items) != 2:
    sys.exit('Missing W2 attachments')
for item in items:
    path = src/item['exportedFileName']
    if path.parent != src or path.is_symlink():
        sys.exit('Unexpected path')
    raw = path.read_bytes()
    name = 'W2.json' if 'stats' in json.loads(raw) else 'boundaries.json'
    with (e/name).open('xb') as f:
        f.write(raw)
PY
shasum -a 256 -c "$e/sources.sha256" > "$e/check.log"
