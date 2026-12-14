#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
N="$PWD/tasks/i18n-20261213/native"
O="$PWD/output/i18n-20261213/native"
if [[ ${1:-} != inner ]]; then
    exec python3 scripts/local_test_lifecycle.py run --task language-lab -- bash "$N/run.sh" inner "$@"
fi
shift
W="$QIUJI_TEST_WORK"
E="$QIUJI_TEST_EVIDENCE"
echo "$W $E"
python3 "$N/prepare.py" "$W/Lab" > "$E/inputs.log"
xcodebuild -project "$W/Lab/CuePhysLanguages.xcodeproj" -scheme CuePhysLanguages -destination 'generic/platform=iOS Simulator' -derivedDataPath "$W/dd" -parallel-testing-enabled NO build-for-testing >"$E/build.log" 2>&1 || { tail -65 "$E/build.log"; exit 1; }
tail -3 "$E/build.log"
P="$W/dd/Build/Products/Debug-iphonesimulator/CuePhysLanguages.app"
for tag in en zh-Hans zh-Hant; do plutil -lint "$P/$tag.lproj/Localizable.strings"; done
ditto -c -k --keepParent "$P" "$E/CuePhysLanguages-simulator.zip"
for role in "$@"; do
    python3 scripts/simulator_fleet.py run --task "language-$role" --role "$role" -- bash "$N/device.sh" '{udid}' "$role"
done
