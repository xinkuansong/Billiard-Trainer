#!/bin/bash
# Run from the project root. Keep the isolated build and all evidence under the lifecycle manager.
set -eu
N="$PWD/tasks/i18n-20261213/real"
O="$PWD/output/i18n-20261213/real"
mkdir -p "$O"
if [[ -f "$O/paths" ]];then
  mv "$O" "$O-$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$O"
fi
python3 scripts/local_test_lifecycle.py run --task i18n-real-pages -- bash "$N/prepare.sh"
for tag in zh tw en;do python3 "$N/collect.py" "$tag" "$tag";done
python3 "$N/gallery.py"
xcrun swift -swift-version 6 "$N/check.swift" "$O/index.html"
