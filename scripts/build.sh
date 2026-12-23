#!/bin/bash
set -euo pipefail

# usage: build.sh [product]
# logitech-switcher (default): background agent, no icon. logitech-switcher-menu: menu bar app.
cd "$(dirname "$0")/.."

NAME="${LOGITECH_SIGN_IDENTITY:-logitech-switcher-dev}"
PRODUCT="${1:-logitech-switcher}"
VERSION=$(sed -n 's/^public let version = "\(.*\)"$/\1/p' Sources/LogiCore/Version.swift)
if [ -z "$VERSION" ]; then
    echo "build: no version in Sources/LogiCore/Version.swift" >&2
    exit 21
fi

# Certificates made before the rename are still valid for signing.
if [ -z "${LOGITECH_SIGN_IDENTITY:-}" ] && ! security find-identity -p codesigning | grep -q "\"$NAME\"" \
    && security find-identity -p codesigning | grep -q '"logi-switch-dev"'; then
    NAME="logi-switch-dev"
fi

if ! security find-identity -p codesigning | grep -q "\"$NAME\""; then
    echo "build: signing identity '$NAME' not found, run scripts/make-signing-cert.sh" >&2
    exit 20
fi

flags=(-c release --product "$PRODUCT" --arch arm64 --arch x86_64)
swift build "${flags[@]}"
bin="$(swift build "${flags[@]}" --show-bin-path)/$PRODUCT"

case "$PRODUCT" in
logitech-switcher)
    out="dist/logitech-switcher"
    rm -rf "$out" "$out.zip"
    mkdir -p "$out"
    cp "$bin" scripts/install.sh scripts/uninstall.sh LICENSE "$out/"
    signed="$out/$PRODUCT"
    ;;
logitech-switcher-menu)
    out="dist/Logitech Switcher.app"
    rm -rf "$out" "dist/logitech-switcher-menu.zip"
    mkdir -p "$out/Contents/MacOS" "$out/Contents/Resources"
    cp "$bin" "$out/Contents/MacOS/"
    cp LICENSE "$out/Contents/Resources/"
    cat > "$out/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>local.logitech-switcher.$PRODUCT</string>
    <key>CFBundleExecutable</key><string>$PRODUCT</string>
    <key>CFBundleName</key><string>Logitech Switcher</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
    signed="$out"
    ;;
*)
    out=""
    signed="$bin"
    ;;
esac

codesign --force --sign "$NAME" --identifier "local.logitech-switcher.$PRODUCT" "$signed"
codesign --display --verbose=2 "$signed" 2>&1 | grep -E "Identifier|Authority|Signature"
echo "$signed"

# The zip carries the signed build to a Mac without a toolchain.
if [ -n "$out" ]; then
    ditto -c -k --norsrc --noextattr --keepParent "$out" "dist/$PRODUCT.zip"
    echo "dist/$PRODUCT.zip"
fi
