#!/bin/bash
set -eu
W="$QIUJI_TEST_WORK"
E="$QIUJI_TEST_EVIDENCE/$2"
cd "$W/src"
xcrun simctl bootstatus "$1" -b
udid="$1"
finish_real_capture() {
    xcrun simctl shutdown "$udid"
}
trap finish_real_capture EXIT
args=()
for t in $3; do args+=("-only-testing:CuePhysUITests/RealTests$t");done
code=0
xcodebuild -project CuePhys.xcodeproj -scheme CuePhysUITour -configuration Debug -destination "platform=iOS Simulator,id=$1" -derivedDataPath "$W/dd" -parallel-testing-enabled NO -collect-test-diagnostics never -resultBundlePath "$E/result.xcresult" test-without-building ${args[@]+"${args[@]}"} >"$E/test.log" 2>&1 || code=$?
tail -8 "$E/test.log"
xcrun xcresulttool get test-results summary --path "$E/result.xcresult" > "$E/summary.json"
xcrun xcresulttool export attachments --path "$E/result.xcresult" --output-path "$E/shots" >"$E/export.log"
exit $code
