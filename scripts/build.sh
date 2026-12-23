#!/bin/bash
# Builds the Release app twice into out/: with @hot-updater/react-native as
# published (original.app), and with patches/off-main-sessions.patch (fixed.app).
set -euo pipefail
cd "$(dirname "$0")/.."
lib=node_modules/@hot-updater/react-native
patch_file=$PWD/patches/off-main-sessions.patch
mkdir -p out

build() {
  xcodebuild -workspace ios/HotUpdaterSessionRepro.xcworkspace \
    -scheme HotUpdaterSessionRepro -configuration Release \
    -sdk iphonesimulator -destination "generic/platform=iOS Simulator" \
    -derivedDataPath build ARCHS=arm64 ${JOBS:+-jobs "$JOBS"} -quiet build
  rm -rf "out/$1.app"
  cp -R build/Build/Products/Release-iphonesimulator/HotUpdaterSessionRepro.app "out/$1.app"
}

build original
patch -p1 -d "$lib" < "$patch_file"
trap 'patch -R -p1 -d "$lib" < "$patch_file"' EXIT
build fixed
