#!/bin/bash
set -euo pipefail
uid="$1"
folder="$2"
bundle=com.cuephys.lab.languages.dec13
mkdir "$folder"
xcrun simctl bootstatus "$uid" -b
original=""
finish_dark() {
    if [[ -n "$original" ]]; then
        xcrun simctl ui "$uid" appearance "$original"
        xcrun simctl ui "$uid" appearance > "$folder/after"
        cmp "$folder/after" "$folder/before"
    fi
    xcrun simctl shutdown "$uid"
}
trap finish_dark EXIT
xcrun simctl ui "$uid" appearance > "$folder/before"
case "$(cat "$folder/before")" in
    light|dark) original="$(cat "$folder/before")";;
    *) cat "$folder/before"; exit 1;;
esac
xcrun simctl ui "$uid" appearance dark
xcrun simctl ui "$uid" appearance > "$folder/current"
grep -x dark "$folder/current"
xcrun simctl get_app_container "$uid" "$bundle" app
xcrun simctl launch "$uid" "$bundle" --labTest -AppleLanguages '(en)' -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityM
sleep 3
xcrun simctl io "$uid" screenshot "$folder/training.png"
xcrun simctl terminate "$uid" "$bundle"
