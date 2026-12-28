#!/bin/bash
# SPDX-License-Identifier: MIT
# Development .app for this Mac. Qt, OpenSSL and FFmpeg stay installed.
set -euo pipefail
cd "$(dirname "$0")/../.."
[[ $(uname -s) == Darwin ]] || { echo "Build this app on macOS" >&2; exit 1; }
export QMAKE="${QMAKE:-$(command -v qmake)}"
qt="$("$QMAKE" -query QT_INSTALL_PREFIX)"
export PATH="$qt/bin:$PATH"
export OPENSSL_DIR="${OPENSSL_DIR:-$(brew --prefix openssl@3)}"
export FFMPEG_INCLUDE_DIR="${FFMPEG_INCLUDE_DIR:-$(brew --prefix ffmpeg)/include}"
export OST_NO_QMLCACHE=1 CARGO_PROFILE_DEV_DEBUG=0
# Qt 6.10's qyieldcpu.h uses __yield without its declaration on Apple Silicon.
if [[ $(uname -m) == arm64 ]]; then
    export CXXFLAGS="${CXXFLAGS:+$CXXFLAGS }-include $PWD/desktop/packaging/qt-arm64.h"
fi
cargo build --locked -p ost-desktop
out="${CARGO_TARGET_DIR:-target}/debug"
app="$out/OST.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$out/ost-desktop" "$app/Contents/MacOS/"
printf '[Paths]\nPrefix=%s\n' "$qt" > "$app/Contents/Resources/qt.conf"
version="$("$out/ost-desktop" --version | awk '{print $2}')"
cat > "$app/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>ost-desktop</string>
  <key>CFBundleIdentifier</key><string>io.github.Bean0-0.ost</string>
  <key>CFBundleName</key><string>OST</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>NSMicrophoneUsageDescription</key><string>Use your microphone for Teams calls and recorded clips.</string>
  <key>NSCameraUsageDescription</key><string>Show your video in Teams calls and camera previews.</string>
</dict></plist>
EOF
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
"$app/Contents/MacOS/ost-desktop" --version
printf 'Built %s\n' "$app"
