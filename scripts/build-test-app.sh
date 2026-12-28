#!/bin/zsh
# Builds build/Headphone Test.app for this Mac only (not signed for sharing).
set -euo pipefail
cd "${0:A:h}/.."
swift build -c release
APP="build/Headphone Test.app"
mkdir -p "$APP/Contents/MacOS"
cp Support/Info.plist "$APP/Contents/Info.plist"
cp "$(swift build -c release --show-bin-path)/HeadphoneTest" "$APP/Contents/MacOS/HeadphoneTest"
codesign --force --sign - "$APP"
echo "Built $APP"
