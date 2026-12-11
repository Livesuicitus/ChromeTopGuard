#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
build="$PWD/.build"
mkdir -p "$build"
options=(-swift-version 5 -target "$(uname -m)-apple-macosx13.0" -module-cache-path "$build/modules")

# Some Command Line Tools updates leave two identical SwiftBridging
# declarations. Hide the older one only in this compiler's virtual filesystem.
headers="$(xcode-select -p)/usr/include/swift"
if [[ -f "$headers/bridging.modulemap" && -f "$headers/module.modulemap" ]] &&
    grep -q 'module SwiftBridging' "$headers/bridging.modulemap" &&
    grep -q 'module SwiftBridging' "$headers/module.modulemap"; then
    touch "$build/empty.modulemap"
    cat > "$build/overlay.yaml" <<EOF
{
  "version": 0,
  "roots": [{"type": "file", "name": "$headers/module.modulemap",
             "external-contents": "$build/empty.modulemap"}]
}
EOF
    options+=(-vfsoverlay "$build/overlay.yaml" -Xcc -ivfsoverlay -Xcc "$build/overlay.yaml")
fi

if [[ "${1:-}" == test ]]; then
    xcrun swiftc "${options[@]}" EdgeGate.swift Tests.swift -o "$build/GuardTests"
    exec "$build/GuardTests"
fi

app="$build/ChromeTopGuard.app"
mkdir -p "$app/Contents/MacOS"
xcrun swiftc "${options[@]}" -O EdgeGate.swift ChromeWindow.swift PointerFilter.swift main.swift \
    -o "$app/Contents/MacOS/ChromeTopGuard"
cp Info.plist "$app/Contents/Info.plist"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict "$app"
printf '%s\n' "$app"
