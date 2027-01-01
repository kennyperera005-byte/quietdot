#!/bin/zsh
# Draws every widget state to a picture:  ./scripts/snapshots.sh out.png
# Only the large widget:           ./scripts/snapshots.sh out.png --large
# Every kind of product:          ./scripts/snapshots.sh out.png --products
# Or lists what VoiceOver finds:          ./scripts/snapshots.sh --accessibility
# Uses a separate build. The installed app has none of these options.
set -euo pipefail
OUT="${1:?Give a file name or --accessibility}"; [[ "$OUT" == --* ]] || OUT="${OUT:A}"
cd "${0:A:h}/.."
# The Intel version, on a Mac with Rosetta:  ARCH=x86_64 ./scripts/snapshots.sh out.png
ARCH="${ARCH:-$(uname -m)}"; FOLDER="build/snap-$ARCH"
mkdir -p build
xcodebuild -project App/Quietdot.xcodeproj -scheme Quietdot -configuration Debug -destination "platform=macOS,arch=$ARCH" \
  -derivedDataPath "$FOLDER" SWIFT_ACTIVE_COMPILATION_CONDITIONS='DEBUG TOOLS' CODE_SIGNING_ALLOWED=NO build > "$FOLDER.log" 2>&1 \
  || { grep -E 'error:' "$FOLDER.log"; exit 1; }
B="$PWD/$FOLDER/Build/Products/Debug/Quietdot.app"
codesign --force --sign - "$B/Contents/MacOS/Quietdot" 2>/dev/null || true
if [[ "$OUT" == --* ]]; then arch "-$ARCH" "$B/Contents/MacOS/Quietdot" "$OUT"; else arch "-$ARCH" "$B/Contents/MacOS/Quietdot" --snapshots "$OUT" ${2:-}; fi
pluginkit -r "$B/Contents/PlugIns/QuietdotWidget.appex" 2>/dev/null || true
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$B" 2>/dev/null || true
