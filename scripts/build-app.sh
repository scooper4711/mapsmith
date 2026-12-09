#!/usr/bin/env bash
# Builds "build/Mapsmith.app" from the Swift package (release configuration).
#
# Usage: scripts/build-app.sh [--install]   (--install moves it to /Applications)
#
# VERSION    version written to the bundle (default: scripts/version.sh marketing)
# UNIVERSAL  set to 1 to build for both Apple silicon and Intel
# TEAM_ID    the team that owns the App Group (default: read from the Developer ID certificate)
# SIGNING_IDENTITY  passed to scripts/sign-app.sh; "-" signs ad hoc, without the App Group
# BUILD_NUMBER  CFBundleVersion, which must increase with every App Store upload (default: scripts/version.sh build)
# CHANNEL    "appstore" also builds the Mac App Store package, build/appstore/Mapsmith.pkg, with tabletop-kit's
#            scripts/package-appstore.sh (PACKAGER names another copy); needs TEAM_ID and that script's variables,
#            and TRIAL=1 checks it without them. Mapsmith has no updater or payment link, so the sources are the same.
set -euo pipefail

cd "$(dirname "$0")/.."
VERSION="${VERSION:-$(scripts/version.sh marketing)}"
BUILD_NUMBER="${BUILD_NUMBER:-$(scripts/version.sh build)}"
APP="build/Mapsmith.app"
EXECUTABLE="Mapsmith"

if [[ "${UNIVERSAL:-0}" == "1" ]]; then
    swift build -c release --product "$EXECUTABLE" --arch arm64 --arch x86_64
    # Asked rather than assumed: newer SwiftPM moved universal builds out of .build/apple, and a copy left
    # there by an older toolchain would otherwise be bundled instead.
    BINARY="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/$EXECUTABLE"
else
    swift build -c release --product "$EXECUTABLE"
    BINARY="$(swift build -c release --show-bin-path)/$EXECUTABLE"
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BINARY" "$APP/Contents/MacOS/$EXECUTABLE"
# swift build from Xcode 27 writes the deployment target where the SDK belongs, and macOS then gives the app the old
# look. Before signing, since the change invalidates a signature (tabletop-kit#109).
.build/checkouts/tabletop-kit/scripts/stamp-sdk.sh "$APP/Contents/MacOS/$EXECUTABLE"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp Resources/container-migration.plist "$APP/Contents/Resources/container-migration.plist"
cp ios/App/PrivacyInfo.xcprivacy "$APP/Contents/Resources/PrivacyInfo.xcprivacy"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" \
    -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"
# The entitlements turn on the App Sandbox. A build signed with the team's Developer ID also joins the Tableside
# Toolkit's App Group, where Scrollkeeper shares its library: the team's ID takes the place of TEAM_ID. The team ID
# is read from the signing certificate, or from TEAM_ID in the environment. An ad hoc
# signature can't join the group, so its build leaves the group out and Open from Scrollkeeper lists no maps.
ENTITLEMENTS="build/Mapsmith.entitlements"
if [[ "${SIGNING_IDENTITY:-}" != "-" ]]; then
    TEAM_ID="${TEAM_ID:-$(security find-identity -v -p codesigning \
        | sed -n 's/.*"Developer ID Application: .*(\([A-Z0-9]*\))"$/\1/p' | head -n 1)}"
fi
if [[ -n "${TEAM_ID:-}" ]]; then
    sed "s/TEAM_ID/$TEAM_ID/" Resources/Mapsmith.entitlements > "$ENTITLEMENTS"
else
    cp Resources/Mapsmith.entitlements "$ENTITLEMENTS"
    /usr/libexec/PlistBuddy -c "Delete :com.apple.security.application-groups" "$ENTITLEMENTS"
fi
scripts/sign-app.sh "$APP" "$ENTITLEMENTS"
echo "Built $APP ($VERSION, build $BUILD_NUMBER)"

if [[ "${CHANNEL:-}" == "appstore" ]]; then
    # Found beside the package after "swift package resolve", so the script follows the dependency pin.
    "${PACKAGER:-.build/checkouts/tabletop-kit/scripts/package-appstore.sh}" "$APP" "$ENTITLEMENTS" \
        io.github.scooper4711.Mapsmith
fi

if [[ "${1:-}" == "--install" ]]; then
    rm -rf "/Applications/Mapsmith.app"
    ditto "$APP" "/Applications/Mapsmith.app"
    # Leave only the installed copy registered, so Finder and Spotlight launch that one.
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
        -u "$APP" 2>/dev/null || true  # Fails when it was never registered, which is fine.
    rm -rf "$APP"
    echo "Installed to /Applications/Mapsmith.app"
fi
