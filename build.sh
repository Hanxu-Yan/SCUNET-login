#!/bin/bash
set -eu
cd -- "$(dirname -- "$0")"

out="$PWD/build"
app="$out/川大校园网登录.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources" "$out/module-cache"

/usr/bin/xcrun --sdk macosx swiftc -O -target "$(uname -m)-apple-macos14.0" \
    -module-cache-path "$out/module-cache" -framework AppKit -framework WebKit \
    Sources/*.swift -o "$contents/MacOS/CampusLogin"
/usr/bin/xcrun --sdk macosx swiftc -module-cache-path "$out/module-cache" \
    -framework AppKit Tools/make-icon.swift -o "$out/make-icon"
"$out/make-icon" "$contents/Resources/Button.icns"
cp Resources/Info.plist "$contents/Info.plist"
cp Resources/portal.js "$contents/Resources/portal.js"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --deep --strict "$app"
printf '%s\n' "$app"
