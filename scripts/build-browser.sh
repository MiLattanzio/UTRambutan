#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
architecture="${1:-arm64}"
case "$architecture" in arm64|amd64) ;; *) echo "Usage: $0 [arm64|amd64]" >&2; exit 1 ;; esac
framework_image="${CLICK_BUILD_IMAGE:-clickable/amd64-ut24.04-2.x-$architecture:latest}"
image="${RAMBUTAN_BROWSER_BUILD_IMAGE:-utrambutan-browser-qt5-build:$architecture-ut24.04}"
if ! docker image inspect "$image" >/dev/null 2>&1; then
  docker build --build-arg "CLICK_BUILD_IMAGE=$framework_image" -t "$image" tools/Rambutan.Browser
fi
output="artifacts/native-browser/$architecture"
mkdir -p "$output"
docker run --rm --user "$(id -u):$(id -g)" -e "RAMBUTAN_CLICK_ARCH=$architecture" \
  --mount "type=bind,src=$PWD,dst=/work" --workdir /work --entrypoint sh "$image" -c '
  set -eu
  output="artifacts/native-browser/$RAMBUTAN_CLICK_ARCH"
  /usr/lib/qt5/bin/qmllint tools/Rambutan.Browser/Browser.qml tools/Rambutan.Browser/FilePicker.qml \
    > "$output/qmllint.log" 2>&1
  if [ "$RAMBUTAN_CLICK_ARCH" = arm64 ]; then
    cmake -S tools/Rambutan.Browser -B "$output/build-qt5" \
      -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=aarch64 \
      -DCMAKE_CXX_COMPILER=aarch64-linux-gnu-g++ \
      -DCMAKE_PREFIX_PATH=/usr/lib/aarch64-linux-gnu/cmake \
      -DCMAKE_FIND_ROOT_PATH=/usr/aarch64-linux-gnu \
      -DCMAKE_FIND_ROOT_PATH_MODE_PROGRAM=NEVER
  else
    cmake -S tools/Rambutan.Browser -B "$output/build-qt5" \
      -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_COMPILER=g++ \
      -DCMAKE_PREFIX_PATH=/usr/lib/x86_64-linux-gnu/cmake
  fi
  cmake --build "$output/build-qt5" --parallel 2
  dpkg-query -W "qtbase5-dev:$RAMBUTAN_CLICK_ARCH" "qtwebengine5-dev:$RAMBUTAN_CLICK_ARCH" > "$output/qt-versions.txt"
  if [ "$RAMBUTAN_CLICK_ARCH" = amd64 ]; then "$output/build-qt5/browser-policy-tests"; fi
  '
cp "$output/build-qt5/rambutan-browser" "$output/"
cp "$output/build-qt5/rambutan-file-picker" "$output/"
