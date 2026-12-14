#!/bin/bash
# Run from the project root. Only the isolated host gets the capture entry.
set -euo pipefail
edition=${V028_EDITION:-w5}
[[ $edition == w5 || $edition == w6 || $edition == ghosts ]]
testname=CuePhysTests/V028CaptureTests/testCapture
if [[ ${1:-} == --lease ]]; then
    w=$2; e=$3
    [[ "$4" == "$QIUJI_SIMULATOR_UDID" ]]
    printf '%s\n' "$4" > "$e/device.txt"
    TEST_RUNNER_V028_DIRECTORY="$e" TEST_RUNNER_V028_FULL="${V028_FULL:-1}" xcodebuild test-without-building \
        -project "$w/src/CuePhys.xcodeproj" -scheme CuePhys -configuration Debug \
        -enableCodeCoverage NO -derivedDataPath "$w/dd" -parallel-testing-enabled NO \
        -destination "platform=iOS Simulator,id=$4" -collect-test-diagnostics never \
        -resultBundlePath "$e/render.xcresult" -only-testing:"$testname" > "$e/render.log" 2>&1 || {
            tail -35 "$e/render.log"; exit 1; }
    xcrun xcresulttool get test-results summary --path "$e/render.xcresult" > "$e/summary.json"
    python3 - "$e/summary.json" <<'PY'
import json,sys
s=json.load(open(sys.argv[1]))
if [s[k] for k in ('result','totalTestCount','passedTests','failedTests','skippedTests')]!=['Passed',1,1,0,0]:
    sys.exit('No accepted render test')
PY
    exit
fi
if [[ ${1:-} != --stage ]]; then
    args=(--task "v028-$edition")
    if [[ $edition == w6 && ${V028_FULL:-1} == 0 ]]; then
        args+=(--hold "Inspect perspective keyframes before exporting W6 with the same build")
    fi
    exec python3 scripts/local_test_lifecycle.py run "${args[@]}" -- /bin/bash "$0" --stage '{work}' '{evidence}'
fi
w=$2; e=$3
[[ "$w" == "$QIUJI_TEST_WORK" && "$e" == "$QIUJI_TEST_EVIDENCE" ]]
python3 -B scripts/video/v028/verify_readthrough.py
git rev-parse HEAD > "$e/revision.txt"
git status --short -- CuePhys CuePhysTests CuePhys.xcodeproj Config Packages scripts/video/v028 > "$e/changes.txt"
mkdir "$w/src"
cp -cR CuePhys CuePhysTests CuePhysUITests CuePhysLiveActivity CuePhys.xcodeproj Config Packages "$w/src/"
ln -s "$PWD/scripts" "$w/src/scripts"
sed -i '' 's/PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys/PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys.v028film/g' "$w/src/CuePhys.xcodeproj/project.pbxproj"
grep -q 'PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys.v028film;' "$w/src/CuePhys.xcodeproj/project.pbxproj"
grep -q 'V028AimingTests.swift in Sources' "$w/src/CuePhys.xcodeproj/project.pbxproj"
cp tasks/video-v028/w3/replay.json tasks/video-v028/w4/timeline.json "$e/"
{ xcodebuild -version; xcrun swiftc --version; xcrun --sdk iphonesimulator --show-sdk-build-version; } > "$e/toolchain.txt"
python3 -B scripts/video/v028/prepare_capture.py "$w/src" "$e"
(
    cd "$w/src"
    flags=(-jobs 8)
    if [[ $edition == w6 ]]; then flags+=('SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) V028_LESSON'); fi
    xcodebuild build-for-testing -project CuePhys.xcodeproj -scheme CuePhys -configuration Debug -enableCodeCoverage NO \
        -derivedDataPath "$w/dd" -destination 'generic/platform=iOS Simulator' ARCHS=arm64 "${flags[@]}" \
        -only-testing:"$testname" -resultBundlePath "$e/build.xcresult" > "$e/build.log" 2>&1 || {
            grep -m12 'error:' "$e/build.log"; exit 1; }
)
python3 scripts/simulator_fleet.py run --task "v028-$edition" --role "${V028_ROLE:-large-phone}" -- \
    /bin/bash "$0" --lease "$w" "$e" '{udid}'
if [[ $edition == w5 ]]; then
    python3 -B scripts/video/v028/verify_capture.py "$e"
else
    echo "Perspective capture: $e"
fi
