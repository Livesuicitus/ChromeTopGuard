#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
build="$PWD/.build"
mkdir -p "$build"
options=(-swift-version 5 -module-cache-path "$build/modules")
host="$(uname -m)"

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
    xcrun swiftc "${options[@]}" -target "$host-apple-macosx13.0" EdgeGate.swift Tests.swift -o "$build/GuardTests"
    exec "$build/GuardTests"
fi

out="$build"
architectures=("$host")
case "${1:-}" in
    universal) architectures=(arm64 x86_64); out="$build/universal" ;;
    "") ;;
    *) echo "Usage: bash build.sh [test|universal]" >&2; exit 2 ;;
esac
app="$out/ChromeTopGuard.app"
resources="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$resources"
parts=()
for arch in "${architectures[@]}"; do
    part="$out/ChromeTopGuard-$arch"
    xcrun swiftc "${options[@]}" -target "$arch-apple-macosx13.0" -O \
        EdgeGate.swift ChromeWindow.swift PointerFilter.swift main.swift -o "$part"
    parts+=("$part")
done
binary="$app/Contents/MacOS/ChromeTopGuard"
if [[ "${#parts[@]}" == 1 ]]; then
    cp "${parts[0]}" "$binary"
else
    xcrun lipo -create "${parts[@]}" -output "$binary"
    xcrun lipo "$binary" -verify_arch arm64 x86_64
fi
xcrun swiftc "${options[@]}" -target "$host-apple-macosx13.0" Packaging/Artwork.swift -o "$out/artwork"
"$out/artwork" "$out"
iconutil -c icns "$out/ChromeTopGuard.iconset" -o "$resources/ChromeTopGuard.icns"
cp LICENSE "$resources/LICENSE.txt"
cp Info.plist "$app/Contents/Info.plist"
codesign --force --sign - --timestamp=none --options runtime "$app"
codesign --verify --strict --all-architectures "$app"
printf '%s\n' "$app"
