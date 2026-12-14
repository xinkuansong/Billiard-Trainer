#!/bin/bash
# Run from the project root after checking the requested core device and available disk.
set -euo pipefail
if [[ "${1:-}" != --leased ]]; then
    exec python3 scripts/simulator_fleet.py run --task v028-w1 --role "${1:-notch-phone}" -- \
        python3 scripts/local_test_lifecycle.py run --task v028-w1 -- \
        /bin/bash "$0" --leased '{work}' '{evidence}' '{udid}'
fi
work="$2"
evidence="$3"
device="$4"
[[ "$device" == "$QIUJI_SIMULATOR_UDID" && "$work" == "$QIUJI_TEST_WORK" && "$evidence" == "$QIUJI_TEST_EVIDENCE" ]]
mkdir "$work/src"
cp -cR CuePhys CuePhysTests CuePhysUITests CuePhysLiveActivity CuePhys.xcodeproj Config Packages "$work/src/"
ln -s "$PWD/scripts" "$work/src/scripts"
cd "$work/src"
sed -i '' 's/PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys/PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys.v028study/g' CuePhys.xcodeproj/project.pbxproj
grep -q 'PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys.v028study;' CuePhys.xcodeproj/project.pbxproj
grep -q 'V028AimingTests.swift in Sources' CuePhys.xcodeproj/project.pbxproj
grep -q 'BlueprintName = "CuePhysTests"' CuePhys.xcodeproj/xcshareddata/xcschemes/CuePhys.xcscheme
shasum -a 256 CuePhysTests/V028AimingTests.swift CuePhys/Core/Physics/{ShotPredictor,EventDrivenEngine,TrajectoryRecorder,EngineNumerics,BTPhysicsConstants}.swift \
    CuePhys/Core/Scene/{AngleSceneCalculator,TrajectoryRenderer}.swift CuePhys/Features/AngleTraining/{AimingMethodsGeometry,AimingCorrectionMath}.swift \
    CuePhys/Core/Training/TrainingQuestionBank.swift > "$evidence/sources.sha256"
result="$evidence/tests.xcresult"
xcodebuild test -project CuePhys.xcodeproj -scheme CuePhys -configuration Debug \
    -destination "platform=iOS Simulator,id=$device" -collect-test-diagnostics never -jobs 6 -parallel-testing-enabled NO -enableCodeCoverage NO \
    -derivedDataPath "$work/dd" -resultBundlePath "$result" -only-testing:CuePhysTests/V028AimingTests \
    > "$evidence/build.log" 2>&1 || { tail -25 "$evidence/build.log"; exit 1; }
xcrun xcresulttool get test-results summary --path "$result" > "$evidence/summary.json"
python3 - "$evidence/summary.json" <<'PY'
import json, sys
from pathlib import Path
s = json.loads(Path(sys.argv[1]).read_text())
if s['passedTests'] != 2 or s['totalTestCount'] != 2 or s['skippedTests'] or s['failedTests']:
    sys.exit('Expected two passing W1 tests without skips')
PY
xcrun xcresulttool export attachments --path "$result" --output-path "$evidence/attachments"
/bin/bash scripts/video/v028/export-w1.sh "$evidence/attachments" "$evidence"
