#!/bin/bash
# CD Player.app を作る: ./build-app.sh  → build/CDPlayer.app
set -euo pipefail
cd "$(dirname "$0")"

# 公開するときは自分のドメインに変える(例: io.github.<ユーザー名>.cdplayer)。
# 変えるとアクセシビリティの許可は別アプリ扱いになるので、もう一度許可する。
BUNDLE_ID="${BUNDLE_ID:-com.heyyo.cdplayer}"
VERSION="1.0.0"
BUILD_NUMBER="3"

# UNIVERSAL=1 で Apple シリコンと Intel の両方で動くバイナリを作る(配布用)
if [ "${UNIVERSAL:-0}" = "1" ]; then
  swift build -c release --arch arm64 --arch x86_64
  BIN=.build/out/Products/Release/CDPlayer
  [ -f "$BIN" ] || BIN=.build/apple/Products/Release/CDPlayer
else
  swift build -c release
  BIN=.build/release/CDPlayer
fi

APP=build/CDPlayer.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/CDPlayer"

# Lucide アイコン (SVG) とライセンス
cp -R Assets/Icons "$APP/Contents/Resources/Icons"

# アプリアイコン: Assets/AppIcon.png から .icns を作る
ICONSET=build/AppIcon.iconset
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s Assets/AppIcon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  d=$((s * 2))
  sips -z $d $d Assets/AppIcon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>CDPlayer</string>
  <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
  <key>CFBundleName</key><string>CD Player</string>
  <key>CFBundleDisplayName</key><string>CD Player</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${BUILD_NUMBER}</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# 署名
#   CODESIGN_IDENTITY を指定したらそれを使う(例: CODESIGN_IDENTITY="Developer ID Application: ..." ./build-app.sh)
#   指定がなければ、キーチェーンにある最初の "Apple Development" か "Developer ID Application" を使う
#   どちらもなければアドホック署名(ビルドのたびにアクセシビリティの許可をやり直すことがある)
IDENTITY="${CODESIGN_IDENTITY:-}"
if [ -z "$IDENTITY" ]; then
  IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null \
    | awk -F'"' '/"(Apple Development|Developer ID Application):/ {print $2; exit}')
fi
if [ -n "$IDENTITY" ] && [ "$IDENTITY" != "-" ]; then
  codesign --force --sign "$IDENTITY" --identifier "$BUNDLE_ID" "$APP"
  echo "署名: 証明書で署名しました"
else
  codesign --force --sign - --identifier "$BUNDLE_ID" "$APP" >/dev/null 2>&1 || true
  echo "署名: アドホック"
fi
echo "できたで: $APP"
