#!/bin/bash
set -eu -o pipefail
cd "$(dirname "$0")/../.."
T=tasks/i18n-20261213
O=output/i18n-20261213
mkdir -p "$O"
HOST="$(dirname "$(xcrun --find swiftc)")/../lib/swift/host"
xcrun swiftc -I "$HOST" -L "$HOST" -Xlinker -rpath -Xlinker "$HOST" "$T/strings.swift" -o "$O/strings"
find CuePhys CuePhysLiveActivity Packages -type f -name '*.swift' -not -path '*/.build/*' -print0 | xargs -0 "$O/strings" > "$O/swift.jsonl" 2>"$O/parser.log"
test ! -s "$O/parser.log" || { cat "$O/parser.log"; exit 1; }
python3 "$T/inventory.py"
