#!/bin/sh
# Build and sign "out/Forjar Bots.app" (with bundled forjar-botsd), optionally with release archives.
#
#   ./scripts/package-macos.sh [--version X.Y.Z] [--skip-check] [--release-archives]
#
# Runs ./scripts/check first unless --skip-check is passed. Signs ad-hoc by default.
# Optional Developer ID signing and notarization, all via environment:
#   APPLE_SIGN_IDENTITY    "Developer ID Application: ..." identity in the keychain
#   APPLE_NOTARY_PROFILE   notarytool keychain profile, or instead all three of
#   APPLE_NOTARY_KEY (path to the .p8), APPLE_NOTARY_KEY_ID, APPLE_NOTARY_ISSUER
set -eu
cd "$(dirname "$0")/.."
export PATH="$HOME/.blood/bin:$PATH"

die() {
    echo "package-macos: $*" >&2
    exit 1
}
usage() {
    echo "usage: $0 [--version X.Y.Z] [--skip-check] [--release-archives]"
}

FILE_VERSION=$(cat VERSION)
VERSION="$FILE_VERSION"
SKIP_CHECK=0
ARCHIVES=0
while [ "$#" -gt 0 ]; do
    case "$1" in
        --version)
            [ "$#" -ge 2 ] || die "--version needs a value"
            VERSION="$2"
            shift 2
            ;;
        --version=*)
            VERSION="${1#--version=}"
            shift
            ;;
        --skip-check)
            SKIP_CHECK=1
            shift
            ;;
        --release-archives)
            ARCHIVES=1
            shift
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            usage >&2
            exit 2
            ;;
    esac
done

case "$VERSION" in
    *[!0-9.]*) die "version '$VERSION' is not X.Y.Z" ;;
esac
printf '%s\n' "$VERSION" | grep -Eqx '[0-9]+\.[0-9]+\.[0-9]+' || die "version '$VERSION' is not X.Y.Z"
[ "$(uname -s)" = Darwin ] || die "the desktop app only builds on macOS (use package-linux.sh for the daemon)"
# actool compiles the icon asset catalog. It ships with Xcode, not with the Command Line Tools.
HAS_ACTOOL=0
if xcrun --find actool >/dev/null 2>&1; then
    HAS_ACTOOL=1
elif [ "$ARCHIVES" -eq 1 ]; then
    die "--release-archives needs actool: install Xcode and select it with xcode-select"
fi
if [ "$VERSION" != "$FILE_VERSION" ]; then
    echo "package-macos: warning: binaries report $FILE_VERSION (VERSION file), bundle and archives say $VERSION" >&2
fi

SIGN_IDENTITY="${APPLE_SIGN_IDENTITY:-}"
NOTARIZE=0
if [ -n "${APPLE_NOTARY_PROFILE:-}" ] || [ -n "${APPLE_NOTARY_KEY:-}" ]; then
    [ -n "$SIGN_IDENTITY" ] || die "notarization needs APPLE_SIGN_IDENTITY (an ad-hoc signature cannot be notarized)"
    if [ -z "${APPLE_NOTARY_PROFILE:-}" ]; then
        if [ -z "${APPLE_NOTARY_KEY_ID:-}" ] || [ -z "${APPLE_NOTARY_ISSUER:-}" ]; then
            die "APPLE_NOTARY_KEY needs APPLE_NOTARY_KEY_ID and APPLE_NOTARY_ISSUER"
        fi
    fi
    NOTARIZE=1
fi

if [ "$SKIP_CHECK" -eq 0 ]; then
    ./scripts/check
fi

APP_NAME="Forjar Bots"
APP_BUNDLE="out/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
ICONS_DIR="assets/icons"

# 1. Verify official icon assets exist.
for sz in 16 32 64 128 256 512 1024; do
    if [ ! -f "${ICONS_DIR}/forjar-icon-light-${sz}.png" ]; then
        echo "package error: missing ${ICONS_DIR}/forjar-icon-light-${sz}.png" >&2
        exit 1
    fi
    if [ ! -f "${ICONS_DIR}/forjar-icon-dark-${sz}.png" ]; then
        echo "package error: missing ${ICONS_DIR}/forjar-icon-dark-${sz}.png" >&2
        exit 1
    fi
done

# 2. Rebuild binaries so the bundle never packages stale artifacts.
mkdir -p out
echo "==> building out/forjar-bots"
blood build --release desktop.main -o out/forjar-bots
echo "==> building out/forjar-botsd"
blood build --release daemon.main -o out/forjar-botsd

# 3. Generate Contents/Resources/AppIcon.icns from official PNGs.
TMP_DIR=$(mktemp -d)
cleanup() {
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT

ICONSET_DIR="${TMP_DIR}/AppIcon.iconset"
mkdir -p "$ICONSET_DIR"
cp "${ICONS_DIR}/forjar-icon-light-16.png"   "${ICONSET_DIR}/icon_16x16.png"
cp "${ICONS_DIR}/forjar-icon-light-32.png"   "${ICONSET_DIR}/icon_16x16@2x.png"
cp "${ICONS_DIR}/forjar-icon-light-32.png"   "${ICONSET_DIR}/icon_32x32.png"
cp "${ICONS_DIR}/forjar-icon-light-64.png"   "${ICONSET_DIR}/icon_32x32@2x.png"
cp "${ICONS_DIR}/forjar-icon-light-128.png"  "${ICONSET_DIR}/icon_128x128.png"
cp "${ICONS_DIR}/forjar-icon-light-256.png"  "${ICONSET_DIR}/icon_128x128@2x.png"
cp "${ICONS_DIR}/forjar-icon-light-256.png"  "${ICONSET_DIR}/icon_256x256.png"
cp "${ICONS_DIR}/forjar-icon-light-512.png"  "${ICONSET_DIR}/icon_256x256@2x.png"
cp "${ICONS_DIR}/forjar-icon-light-512.png"  "${ICONSET_DIR}/icon_512x512.png"
cp "${ICONS_DIR}/forjar-icon-light-1024.png" "${ICONSET_DIR}/icon_512x512@2x.png"

# 4. Assemble bundle cleanly.
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "out/forjar-bots" "${MACOS_DIR}/forjar-bots"
cp "out/forjar-botsd" "${MACOS_DIR}/forjar-botsd"
chmod 0755 "${MACOS_DIR}/forjar-bots" "${MACOS_DIR}/forjar-botsd"

iconutil -c icns "$ICONSET_DIR" -o "${RESOURCES_DIR}/AppIcon.icns"

# 3b. Compile Light + Dark Assets.car via actool for macOS Tahoe automatic appearance icon.
XCASSETS_DIR="${TMP_DIR}/Assets.xcassets"
APPICONSET_DIR="${XCASSETS_DIR}/AppIcon.appiconset"
mkdir -p "$APPICONSET_DIR"
cat > "${XCASSETS_DIR}/Contents.json" <<'JSON'
{
  "info": { "author": "xcode", "version": 1 }
}
JSON
for sz in 16 32 64 128 256 512 1024; do
    cp "${ICONS_DIR}/forjar-icon-light-${sz}.png" "${APPICONSET_DIR}/icon-light-${sz}.png"
    cp "${ICONS_DIR}/forjar-icon-dark-${sz}.png"  "${APPICONSET_DIR}/icon-dark-${sz}.png"
done
cat > "${APPICONSET_DIR}/Contents.json" <<'JSON'
{
  "images": [
    { "filename": "icon-light-16.png",   "idiom": "mac", "scale": "1x", "size": "16x16" },
    { "filename": "icon-light-32.png",   "idiom": "mac", "scale": "2x", "size": "16x16" },
    { "filename": "icon-light-32.png",   "idiom": "mac", "scale": "1x", "size": "32x32" },
    { "filename": "icon-light-64.png",   "idiom": "mac", "scale": "2x", "size": "32x32" },
    { "filename": "icon-light-128.png",  "idiom": "mac", "scale": "1x", "size": "128x128" },
    { "filename": "icon-light-256.png",  "idiom": "mac", "scale": "2x", "size": "128x128" },
    { "filename": "icon-light-256.png",  "idiom": "mac", "scale": "1x", "size": "256x256" },
    { "filename": "icon-light-512.png",  "idiom": "mac", "scale": "2x", "size": "256x256" },
    { "filename": "icon-light-512.png",  "idiom": "mac", "scale": "1x", "size": "512x512" },
    { "filename": "icon-light-1024.png", "idiom": "mac", "scale": "2x", "size": "512x512" },
    { "appearances": [{ "appearance": "luminosity", "value": "dark" }], "filename": "icon-dark-16.png",   "idiom": "mac", "scale": "1x", "size": "16x16" },
    { "appearances": [{ "appearance": "luminosity", "value": "dark" }], "filename": "icon-dark-32.png",   "idiom": "mac", "scale": "2x", "size": "16x16" },
    { "appearances": [{ "appearance": "luminosity", "value": "dark" }], "filename": "icon-dark-32.png",   "idiom": "mac", "scale": "1x", "size": "32x32" },
    { "appearances": [{ "appearance": "luminosity", "value": "dark" }], "filename": "icon-dark-64.png",   "idiom": "mac", "scale": "2x", "size": "32x32" },
    { "appearances": [{ "appearance": "luminosity", "value": "dark" }], "filename": "icon-dark-128.png",  "idiom": "mac", "scale": "1x", "size": "128x128" },
    { "appearances": [{ "appearance": "luminosity", "value": "dark" }], "filename": "icon-dark-256.png",  "idiom": "mac", "scale": "2x", "size": "128x128" },
    { "appearances": [{ "appearance": "luminosity", "value": "dark" }], "filename": "icon-dark-256.png",  "idiom": "mac", "scale": "1x", "size": "256x256" },
    { "appearances": [{ "appearance": "luminosity", "value": "dark" }], "filename": "icon-dark-512.png",  "idiom": "mac", "scale": "2x", "size": "256x256" },
    { "appearances": [{ "appearance": "luminosity", "value": "dark" }], "filename": "icon-dark-512.png",  "idiom": "mac", "scale": "1x", "size": "512x512" },
    { "appearances": [{ "appearance": "luminosity", "value": "dark" }], "filename": "icon-dark-1024.png", "idiom": "mac", "scale": "2x", "size": "512x512" }
  ],
  "info": { "author": "xcode", "version": 1 }
}
JSON
if [ "$HAS_ACTOOL" -eq 1 ]; then
    echo "==> compiling Assets.car (Light + Dark AppIcon)"
    xcrun actool \
        --compile "$RESOURCES_DIR" \
        --platform macosx \
        --minimum-deployment-target 15.0 \
        --app-icon AppIcon \
        --output-partial-info-plist "${TMP_DIR}/partial.plist" \
        "$XCASSETS_DIR" >/dev/null
else
    echo "package-macos: warning: actool not found (needs Xcode); no light/dark icon catalog" >&2
fi

cat > "${CONTENTS_DIR}/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>Forjar Bots</string>
    <key>CFBundleExecutable</key>
    <string>forjar-bots</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.forjar.bots</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Forjar Bots</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${VERSION}</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST

if command -v plutil >/dev/null 2>&1; then
    plutil -lint "${CONTENTS_DIR}/Info.plist"
fi

# 5. Sign (ad-hoc unless a Developer ID identity is given) and verify strictly.
notary_submit() {
    if [ -n "${APPLE_NOTARY_PROFILE:-}" ]; then
        xcrun notarytool submit "$1" --keychain-profile "$APPLE_NOTARY_PROFILE" --wait
    else
        xcrun notarytool submit "$1" --key "$APPLE_NOTARY_KEY" \
            --key-id "$APPLE_NOTARY_KEY_ID" --issuer "$APPLE_NOTARY_ISSUER" --wait
    fi
}

if [ -n "$SIGN_IDENTITY" ]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "${MACOS_DIR}/forjar-botsd"
    codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP_BUNDLE"
else
    codesign --force --deep --sign - "$APP_BUNDLE"
fi
codesign --verify --deep --strict "$APP_BUNDLE"
# The gate tests debug builds: run the release daemon that actually ships.
./scripts/smoke-daemon.sh "${MACOS_DIR}/forjar-botsd" "$FILE_VERSION"

if [ "$NOTARIZE" -eq 1 ]; then
    ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "${TMP_DIR}/notarize.zip"
    notary_submit "${TMP_DIR}/notarize.zip"
    # Stapling fails when Apple rejected the submission.
    xcrun stapler staple "$APP_BUNDLE"
fi

echo "ok: packaged and signed ${APP_BUNDLE} (${VERSION})"

[ "$ARCHIVES" -eq 1 ] || exit 0

# 6. Release archives.
ARCH=$(uname -m)
DMG="Forjar-Bots-${VERSION}-macos-${ARCH}.dmg"
ZIP="Forjar-Bots-${VERSION}-macos-${ARCH}.zip"
DAEMON_TAR="forjar-botsd-${VERSION}-macos-${ARCH}.tar.gz"
mkdir -p out/release
rm -f out/release/*-macos-* out/release/SHA256SUMS.txt

DMG_ROOT="${TMP_DIR}/dmg"
mkdir -p "$DMG_ROOT"
ditto "$APP_BUNDLE" "${DMG_ROOT}/${APP_NAME}.app"
ln -s /Applications "${DMG_ROOT}/Applications"
hdiutil create -quiet -volname "$APP_NAME" -srcfolder "$DMG_ROOT" -ov -format UDZO "out/release/${DMG}"
if [ -n "$SIGN_IDENTITY" ]; then
    codesign --force --timestamp --sign "$SIGN_IDENTITY" "out/release/${DMG}"
fi
if [ "$NOTARIZE" -eq 1 ]; then
    notary_submit "out/release/${DMG}"
    xcrun stapler staple "out/release/${DMG}"
fi

ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "out/release/${ZIP}"
tar -czf "out/release/${DAEMON_TAR}" -C "$MACOS_DIR" forjar-botsd
(cd out/release && shasum -a 256 "$DMG" "$ZIP" "$DAEMON_TAR" >SHA256SUMS.txt)

ls -lh out/release
echo "ok: release archives in out/release"
