#!/bin/bash
set -eu
W="$QIUJI_TEST_WORK"
E="$QIUJI_TEST_EVIDENCE"
xcodebuild -project CuePhys.xcodeproj -scheme CuePhysUITour -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath "$W/dd" -parallel-testing-enabled NO -jobs 7 ONLY_ACTIVE_ARCH=YES ARCHS=arm64 COMPILER_INDEX_STORE_ENABLE=NO DEBUG_INFORMATION_FORMAT=dwarf build-for-testing
