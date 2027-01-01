#!/bin/zsh
# Makes the zip people download, in build/download. It installs, opens and publishes nothing.
# For a version only testers get:  ./scripts/make-download.sh test1
# It runs on Apple silicon and Intel Macs.
# It is signed without an Apple account, so there is no name, email or team in it.
set -euo pipefail
cd "${0:A:h}/.."
VERSION=$(sed -n 's/^MARKETING_VERSION = //p' App/Config/Base.xcconfig)
OUT="$PWD/build/download"; NAME="Quietdot-$VERSION${1:+-$1}"
rm -rf "$OUT/$NAME" "$OUT/$NAME.zip" "$OUT/$NAME.zip.sha256"; mkdir -p "$OUT/$NAME"
echo "Building $NAME."
xcodebuild -project App/Quietdot.xcodeproj -scheme Quietdot -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath build/download-xcode \
  ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= \
  CURRENT_PROJECT_VERSION="$(date +%Y%m%d.%H%M%S)" build > build/download.log 2>&1 \
  || { grep -E 'error:' build/download.log || true; echo "The build failed. The full log is build/download.log"; exit 1; }
BUILT="$PWD/build/download-xcode/Build/Products/Release/Quietdot.app"
APP="$OUT/$NAME/Quietdot.app"
ditto --norsrc --noextattr "$BUILT" "$APP"
# Building tells macOS about this copy. Undo that, so the widget isn't listed twice on this Mac.
pluginkit -r "$BUILT/Contents/PlugIns/QuietdotWidget.appex" 2>/dev/null || true
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$BUILT" 2>/dev/null || true

# Both the app and its widget must run on both kinds of Mac.
for file in "$APP/Contents/MacOS/Quietdot" "$APP/Contents/PlugIns/QuietdotWidget.appex/Contents/MacOS/QuietdotWidget"; do
  KINDS=" $(lipo -archs "$file") "
  [[ "$KINDS" == *" arm64 "* && "$KINDS" == *" x86_64 "* ]] || { echo "$file is missing Apple silicon or Intel"; exit 1; }
done

# Stop if anything personal got in, or the signature isn't the plain kind.
codesign --verify --deep --strict "$APP"
for part in "$APP" "$APP/Contents/PlugIns/QuietdotWidget.appex"; do
  SIGNATURE=$(codesign -dvv "$part" 2>&1)
  [[ "$SIGNATURE" == *"Signature=adhoc"* && "$SIGNATURE" != *"Authority="* ]] || { echo "Unexpected signature on $part"; exit 1; }
done
PERSONAL=$(find "$APP" -type f -print0 | xargs -0 strings -a | grep -F -e "$HOME" -e "Apple Development" || true)
if [[ -n "$PERSONAL" ]]; then
  print -r -- "$PERSONAL"
  echo "Something personal is in the app. Stopped."; exit 1
fi

cp LICENSE "$OUT/$NAME/Licence.txt"
cp Support/Read-me-first.txt "$OUT/$NAME/Read me first.txt"
(cd "$OUT" && ditto -c -k --norsrc --keepParent "$NAME" "$NAME.zip" && shasum -a 256 "$NAME.zip" | tee "$NAME.zip.sha256")
echo "Made $OUT/$NAME.zip"
