#!/usr/bin/env bash
# Builds GrabThat.app for Apple Silicon and signs it for this Mac only.
# Usage: ./scripts/build-app.sh            -> build/GrabThat.app
#        ./scripts/build-app.sh --install  -> also copies it to /Applications
set -euo pipefail

cd "$(dirname "$0")/.."

if ! command -v swift >/dev/null 2>&1; then
    echo "Swift isn't installed. Run: xcode-select --install" >&2
    exit 1
fi

echo "Building (release, arm64)..."
swift build -c release --arch arm64
BIN_DIR="$(swift build -c release --arch arm64 --show-bin-path)"

APP="build/GrabThat.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/GrabThat" "$APP/Contents/MacOS/GrabThat"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$APP/Contents/Info.plist" 2>/dev/null || true
fi

# Ad-hoc signature: fine for running on your own Mac, no Apple account needed.
codesign --force --deep --sign - "$APP"
echo "Built $APP"

if [ "${1:-}" = "--install" ]; then
    rm -rf /Applications/GrabThat.app
    cp -R "$APP" /Applications/
    echo "Installed to /Applications/GrabThat.app"
fi
