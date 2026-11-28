#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
architecture="${1:-arm64}"
case "$architecture" in
  arm64) rid=linux-arm64 ;;
  amd64) rid=linux-x64 ;;
  *) echo "Usage: $0 [arm64|amd64]" >&2; exit 1 ;;
esac
publish_dir="artifacts/$rid"
native_tools="artifacts/native-tools/$architecture"
native_browser="artifacts/native-browser/$architecture"
review_dir="artifacts/click/$architecture"
mkdir -p "$review_dir"
export NUGET_PACKAGES="${NUGET_PACKAGES:-$PWD/.nuget/packages}"
# Avalonia's incremental cross-publish can reuse the assembly before XAML weaving.
# Rebuild serially, then publish that exact output without compiling it again.
dotnet build src/Rambutan.App/Rambutan.App.csproj -t:Rebuild -c Release -r "$rid" \
  -p:SelfContained=true -p:PublishAot=false -p:PublishTrimmed=false -p:PublishSingleFile=false \
  -p:RestoreLockedMode=true -m:1
dotnet publish src/Rambutan.App/Rambutan.App.csproj -c Release -r "$rid" --no-build --no-restore \
  --self-contained true -p:PublishAot=false -p:PublishTrimmed=false -p:PublishSingleFile=false \
  -p:RestoreLockedMode=true -m:1 -o "$publish_dir"
python3 - "$publish_dir/Rambutan.App.dll" <<'CHECK'
from pathlib import Path
import sys
if b'CompiledAvaloniaXaml' not in Path(sys.argv[1]).read_bytes():
    raise SystemExit('Assembly has no compiled AXAML; refusing to package it.')
CHECK
python3 scripts/prepare-native.py "$architecture"
scripts/build-browser.sh "$architecture"
mkdir -p "$native_tools/browser"
cp "$native_browser/rambutan-browser" "$native_tools/browser/"
cp "$native_browser/rambutan-file-picker" "$native_tools/browser/"
if [[ "${RAMBUTAN_BROWSER_INPUT_TEST:-0}" == 1 ]]; then
  cp "$native_browser/build-qt5/rambutan-browser-input-test" "$native_tools/browser/rambutan-browser"
fi
mkdir -p artifacts/click
stage_dir="$(mktemp -d "$PWD/artifacts/click/stage.$architecture.XXXXXX")"
mkdir -p "$stage_dir/app"
cp -a "$publish_dir/." "$stage_dir/app/"
cp -a "$native_tools" "$stage_dir/app/tools"
cp packaging/click/* "$stage_dir/"
python3 - "$stage_dir/manifest.json" "$architecture" <<'MANIFEST'
import json, sys
from pathlib import Path
path = Path(sys.argv[1])
manifest = json.loads(path.read_text())
manifest["architecture"] = sys.argv[2]
path.write_text(json.dumps(manifest, indent=2) + "\n")
MANIFEST
python3 scripts/verify-click-architecture.py "$stage_dir" "$architecture" | tee "$review_dir/architecture.txt"
printf '%s\n' "$stage_dir" > "$review_dir/stage-path.txt"
chmod +x "$stage_dir/launch.sh" "$stage_dir/app/Rambutan.App"
if ! desktop-file-validate "$stage_dir/rambutan.desktop" > "$review_dir/desktop-validation.txt" 2>&1; then
  # Click requires a package-relative icon; newer desktop-file-utils calls that
  # a future error. Keep this one known format mismatch, reject any other error.
  python3 - "$review_dir/desktop-validation.txt" <<'CHECK'
from pathlib import Path
import sys
lines = Path(sys.argv[1]).read_text().splitlines()
if not lines or any('is an icon name with an extension' not in line for line in lines):
    raise SystemExit('Desktop validation failed; see ' + sys.argv[1])
CHECK
fi
image="${CLICK_BUILD_IMAGE:-clickable/amd64-ut24.04-2.x-$architecture:latest}"
docker image inspect "$image" --format '{{.Id}} {{json .RepoDigests}}' > "$review_dir/build-image.txt"
docker run --rm --user "$(id -u):$(id -g)" \
  --mount "type=bind,src=$PWD/artifacts/click,dst=/work" --workdir /work \
  --entrypoint click "$image" build --no-validate "${stage_dir##*/}"
package="$(python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["name"]+"_"+m["version"]+"_"+m["architecture"]+".click")' "$stage_dir/manifest.json")"
sha256sum "artifacts/click/$package" | tee "$review_dir/SHA256SUMS"
set +e
docker run --rm --user "$(id -u):$(id -g)" \
  --mount "type=bind,src=$PWD/artifacts/click,dst=/work,readonly" --workdir /work \
  --entrypoint click-review "$image" "$package" > "$review_dir/review.txt" 2>&1
review_status=$?
set -e
printf '%s\n' "$review_status" > "$review_dir/review-exit-code.txt"
cat "$review_dir/review.txt"
printf 'Click: artifacts/click/%s\nReview exit code: %s\n' "$package" "$review_status"
exit "$review_status"
