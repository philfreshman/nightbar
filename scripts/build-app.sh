#!/usr/bin/env bash
# Builds build/Nightbar.app from the Swift package.
# Set SIGNING_IDENTITY to sign it with a Developer ID, as releases do (see scripts/notarize.sh).
set -euo pipefail

cd "$(dirname "$0")/.."

swift build -c release
binary_dir="$(swift build -c release --show-bin-path)"

app="build/Nightbar.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$binary_dir/Nightbar" "$app/Contents/MacOS/Nightbar"
cp Resources/Info.plist "$app/Contents/Info.plist"

# Without a Developer ID this is a development build. It gets a name and bundle identifier of its own, so macOS
# keeps it apart from the installed release, and it does not update itself (see AppBuild.swift).
if [ -z "${SIGNING_IDENTITY:-}" ]; then
    plist="$app/Contents/Info.plist"
    identifier="$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$plist")"
    /usr/libexec/PlistBuddy \
        -c "Set :CFBundleIdentifier $identifier.dev" \
        -c "Set :CFBundleName Nightbar Dev" \
        -c "Set :CFBundleDisplayName Nightbar Dev" \
        "$plist"
fi

# Compile the Icon Composer icon into Assets.car (macOS 26+) and AppIcon.icns (older macOS).
mkdir -p "$app/Contents/Resources"
xcrun actool Resources/AppIcon.icon \
    --compile "$app/Contents/Resources" \
    --platform macosx \
    --minimum-deployment-target 14.0 \
    --app-icon AppIcon \
    --output-partial-info-plist build/AppIcon-partial.plist \
    > /dev/null

# Releases set SIGNING_IDENTITY to a Developer ID certificate. Apple notarizes only apps signed with
# the hardened runtime and a secure timestamp. Without it, an ad hoc signature is enough to run
# locally and to use "Launch at Login".
if [ -n "${SIGNING_IDENTITY:-}" ]; then
    codesign --force --sign "$SIGNING_IDENTITY" --options runtime --timestamp "$app"
else
    codesign --force --sign - "$app"
fi

echo "Built $app"
