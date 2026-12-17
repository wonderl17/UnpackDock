#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

mode="${1:-native}"
if [[ "$mode" != native && "$mode" != --dmg ]] || [[ $# -gt 1 ]]; then
    echo "Usage: $0 [--dmg]" >&2
    exit 2
fi

mkdir -p dist .build
work="$(mktemp -d .build/package.XXXXXX)"
trap 'rm -rf "$work"' EXIT
app="$work/UnpackDock.app"
binary="$app/Contents/MacOS/UnpackDock"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"

if [[ "$mode" == --dmg ]]; then
    slices=()
    for platform in arm64 x86_64; do
        triple="$platform-apple-macosx14.0"
        swift build -c release --product UnpackDock --triple "$triple"
        slices+=("$(swift build -c release --triple "$triple" --show-bin-path)/UnpackDock")
    done
    xcrun lipo -create "${slices[@]}" -output "$binary"
    xcrun lipo "$binary" -verify_arch arm64 x86_64
else
    swift build -c release --product UnpackDock
    cp "$(swift build -c release --show-bin-path)/UnpackDock" "$binary"
fi

strip -S -x "$binary"
cp Tools/Info.plist "$app/Contents/Info.plist"
swiftc -parse-as-library Sources/UnpackDock/Brand.swift Tools/MakeIcon.swift -o "$work/icon"
"$work/icon" "$work/AppIcon.iconset"
iconutil -c icns "$work/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"

identity="${UNPACKDOCK_SIGN_IDENTITY:--}"
if [[ "$identity" == - ]]; then
    codesign --force --sign - "$app"
else
    codesign --force --timestamp --options runtime --sign "$identity" "$app"
fi
codesign --verify --strict --all-architectures "$app"
ditto "$app" dist/UnpackDock.app
codesign --verify --strict --all-architectures dist/UnpackDock.app
echo "Built dist/UnpackDock.app"

if [[ "$mode" == --dmg ]]; then
    # Only the freshly built bundle and an Applications shortcut belong on the disk.
    mkdir "$work/image"
    mv "$app" "$work/image/UnpackDock.app"
    ln -s /Applications "$work/image/Applications"
    image="$work/UnpackDock-macOS.dmg"
    hdiutil create -quiet -volname UnpackDock -srcfolder "$work/image" -fs HFS+ -format UDZO -o "$image"
    if [[ "$identity" != - ]]; then
        codesign --timestamp --sign "$identity" --identifier app.unpackdock.desktop.dmg "$image"
        codesign --verify --strict "$image"
    fi
    hdiutil verify -quiet "$image"
    mv "$image" dist/UnpackDock-macOS.dmg
    echo "Built dist/UnpackDock-macOS.dmg"
fi
