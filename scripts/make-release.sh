#!/bin/bash
# 配布用の zip を作る: ./scripts/make-release.sh → dist/CDPlayer-<version>.zip
# - 個人の証明書が入らないようにアドホック署名にする
# - Apple シリコンと Intel の両方で動くユニバーサルバイナリにする
set -euo pipefail
cd "$(dirname "$0")/.."

CODESIGN_IDENTITY=- UNIVERSAL=1 ./build-app.sh

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" build/CDPlayer.app/Contents/Info.plist)
mkdir -p dist
ZIP="dist/CDPlayer-${VERSION}.zip"
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent build/CDPlayer.app "$ZIP"
echo "できたで: $ZIP ($(du -h "$ZIP" | cut -f1))"
