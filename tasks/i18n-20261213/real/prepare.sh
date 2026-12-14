#!/bin/bash
set -eu
W="$QIUJI_TEST_WORK"
E="$QIUJI_TEST_EVIDENCE"
O="$PWD/output/i18n-20261213/real"
N="$PWD/tasks/i18n-20261213/real"
printf '%s\n%s\n' "$W" "$E" > "$O/paths"
mkdir "$W/src" "$W/src/CuePhysUITests" "$W/src/CuePhysTests" "$W/src/scripts" "$W/src/scripts/training-question-bank"
cp -cR CuePhys CuePhysLiveActivity Packages Config .gitattributes project.yml "$W/src"
cp scripts/{prepare-api-plist.sh,verify_model_packaging.py,verify_pocket_pipe_table.py} "$W/src/scripts/"
cp scripts/training-question-bank/verify_grid_bank.py "$W/src/scripts/training-question-bank/"
cd "$W/src"
find CuePhys CuePhysLiveActivity Packages -name '*.swift' -type f | LC_ALL=C sort | xargs shasum -a 256 > "$E/source.sha256"
cp -cR CuePhys "$W/base"
sed -i '' 's/com\.youbilliards\.cuephys/com.cuephys.languages.real13/g' project.yml
echo 'import XCTest' > CuePhysUITests/RealTests.swift
xcodegen generate > "$E/generate.log"
echo 'zh compact-phone-floor zh-Hans' > "$E/start-1"
echo 'tw compact-phone-floor zh-Hant' > "$E/start-2"
echo 'en compact-phone-floor en' > "$E/start-3"
for step in 1 2 3; do
  bash "$N/step.sh" "$step" > "$E/step-$step.log" 2>&1
done
