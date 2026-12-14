#!/bin/bash
# Root invocation. Cache survives local work reclamation. Separate XCTest hosts validate resume.
set -euo pipefail
if [[ ${1:-} == --lease ]]; then
    w=$2
    e=$3
    device=$4
    [[ "$device" == "$QIUJI_SIMULATOR_UDID" ]]
    for phase in Seed Resume Matrix Replay; do
        if [[ "$phase" == Replay ]]; then
            python3 -B scripts/video/v028/matrix.py "$e" --select > "$e/scan.log"
        fi
        xcodebuild test-without-building -project "$w/src/CuePhys.xcodeproj" -scheme CuePhys \
            -configuration Debug -enableCodeCoverage NO -derivedDataPath "$w/dd" \
            -destination "platform=iOS Simulator,id=$device" -parallel-testing-enabled NO \
            -collect-test-diagnostics never -resultBundlePath "$e/$phase.xcresult" \
            -only-testing:"CuePhysTests/V028MatrixTests/test$phase" > "$e/$phase.log" 2>&1 || {
                tail -30 "$e/$phase.log"; exit 1; }
        xcrun xcresulttool get test-results summary --path "$e/$phase.xcresult" > "$e/$phase.summary.json"
        python3 - "$e/$phase.summary.json" <<'PY'
import json,sys
s=json.load(open(sys.argv[1]))
if (s['result'],s['totalTestCount'],s['passedTests'],s['failedTests'],s['skippedTests'])!=('Passed',1,1,0,0):
    sys.exit('Expected one passing native test per stage')
PY
    done
    exit 0
fi
if [[ ${1:-} != --prepared ]]; then
    exec python3 scripts/local_test_lifecycle.py run --task v028-w3 -- /bin/bash "$0" --prepared '{work}' '{evidence}'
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
{ xcodebuild -version; xcrun swiftc --version; xcrun --sdk iphonesimulator --show-sdk-build-version; uname -m; echo 'Debug iOS Simulator arm64'; } > "$e/toolchain.txt"
python3 - "$e" "$root" <<'PY'
import sys,hashlib,json
from pathlib import Path
e,root=map(Path,sys.argv[1:])
code=Path('scripts/video/v028')
files=[code/name for name in ('V028DistanceTests.swift','V028MatrixTests.swift','run-w3.sh')]
for name in ('CuePhys','CuePhysLiveActivity','CuePhysTests','CuePhysUITests','Config','Packages','CuePhys.xcodeproj'):
    files.extend(p for p in Path(name).rglob('*') if p.is_file() and
                 p.suffix in ('.swift','.m','.mm','.h','.c','.cpp','.metal','.xcconfig','.pbxproj','.xcscheme','.plist','.entitlements','.resolved'))
def sha(b): return hashlib.sha256(b).hexdigest()
manifest=''.join(f'{sha(p.read_bytes())}  {p}\n' for p in sorted(files))
(e/'sources.sha256').write_text(manifest)
build=sha(manifest.encode()+(e/'toolchain.txt').read_bytes())
cache=root/'output/v028-w3/cache'/build
cache.mkdir(parents=True,exist_ok=True)
(e/'location.txt').write_text(str(cache)+'\n')
target=Path('CuePhysTests/V028AimingTests.swift')
# Instrument only the isolated W3 copy. Exact coordinate equality is checked in
# matrix.py per pair and again for selected replays, never by loosening tolerance.
base=files[0].read_text()
checks="""        XCTAssertEqual(hit.time,obs.time)
        XCTAssertEqual(hit.other.name,obs.ball)
        XCTAssertEqual(xz(b.position),xz(obs.center))
        if let center = obs.targetCenter { XCTAssertEqual(xz(hit.other.position),xz(center)) }"""
if base.count(checks)!=1:
    sys.exit('The W2 snapshot contract changed')
base=base.replace(checks,'        row["snapshot"] = snapshotEvidence(p,hit,obs)')
target.write_text(base+'\n'+files[1].read_text()+f'\nprivate let v028SourceID = "{build}"\nprivate let v028Storage = {json.dumps(str(cache),ensure_ascii=False)}\n')
(e/'compiled.swift').write_bytes(target.read_bytes())
PY
xcodebuild build-for-testing -project CuePhys.xcodeproj -scheme CuePhys -configuration Debug -enableCodeCoverage NO \
    -derivedDataPath "$w/dd" -destination 'generic/platform=iOS Simulator' ARCHS=arm64 -jobs 8 \
    -only-testing:CuePhysTests/V028MatrixTests -resultBundlePath "$e/build.xcresult" > "$e/build.log" 2>&1 || {
        grep 'error:' "$e/build.log" | head -20; exit 1; }
cd "$root"
python3 scripts/simulator_fleet.py run --task v028-w3 --role "${V028_ROLE:-notch-phone}" -- \
    /bin/bash "$0" --lease "$w" "$e" '{udid}'
cache=$(cat "$e/location.txt")
cp "$cache"/{seed,resume,progress,matrix,picks,replay}.json "$e/"
