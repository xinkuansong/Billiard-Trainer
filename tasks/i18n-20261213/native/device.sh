#!/bin/bash
set -euo pipefail
uid="$1"
role="$2"
W="$QIUJI_TEST_WORK"
E="$QIUJI_TEST_EVIDENCE/$role"
mkdir "$E"
xcrun simctl bootstatus "$uid" -b
stop_lab_simulator() {
    xcrun simctl shutdown "$uid"
}
trap stop_lab_simulator EXIT
args=()
case "$role" in
    compact-phone-floor) args+=(-skip-testing:LanguageUITests/LanguageTests/testTablet);;
    large-pad|compact-pad|standard-pad) args+=(-only-testing:LanguageUITests/LanguageTests/testTablet);;
    *) args+=(-only-testing:LanguageUITests/LanguageTests/testReading);;
esac
xcodebuild -project "$W/Lab/CuePhysLanguages.xcodeproj" -scheme CuePhysLanguages -destination "platform=iOS Simulator,id=$uid" -derivedDataPath "$W/dd" -parallel-testing-enabled NO -collect-test-diagnostics never -resultBundlePath "$E/result.xcresult" test-without-building "${args[@]}" >"$E/test.log" 2>&1 || { tail -50 "$E/test.log"; exit 1; }
tail -15 "$E/test.log"
xcrun xcresulttool get test-results summary --path "$E/result.xcresult" > "$E/summary.json"
xcrun xcresulttool export attachments --path "$E/result.xcresult" --output-path "$E/shots"
