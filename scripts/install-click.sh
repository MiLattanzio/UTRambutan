#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
serial="${1:?Usage: scripts/install-click.sh ADB_SERIAL [arm64|amd64]}"
architecture="${2:-arm64}"
case "$architecture" in arm64|amd64) ;; *) echo "Unsupported architecture: $architecture" >&2; exit 1 ;; esac
package="$(python3 -c 'import json,sys; m=json.load(open("packaging/click/manifest.json")); print(m["name"]+"_"+m["version"]+"_"+sys.argv[1]+".click")' "$architecture")"
adb -s "$serial" push "artifacts/click/$package" "/home/phablet/$package"
adb -s "$serial" shell "gdbus call --system --dest com.lomiri.click --object-path /com/lomiri/click --method com.lomiri.click.Install /home/phablet/$package"
printf 'Installato. Aprire Rambutan dal launcher Lomiri.\n'
