#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tool="${DMGBUILD:-dmgbuild}"
command -v "$tool" >/dev/null || { echo "Install dmgbuild 2.0.0 in a Python virtual environment first." >&2; exit 1; }
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)"
name="ChromeTopGuard-$version-universal.dmg"
dir="$PWD/.build/dist"
mkdir -p "$dir"
bash build.sh test
bash build.sh universal
stage="$(mktemp -d "$dir/stage.XXXXXX")"
"$tool" -s Packaging/dmg.py -D "root=$PWD/.build/universal" ChromeTopGuard "$stage/$name"
hdiutil verify "$stage/$name"
mv "$stage/$name" "$dir/$name"
rmdir "$stage"
cd "$dir"
shasum -a 256 "$name" > "$name.sha256"
cat "$name.sha256"
