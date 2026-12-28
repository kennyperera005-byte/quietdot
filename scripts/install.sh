#!/bin/zsh
# Builds the signed app and installs it in ~/Applications on this Mac.
# To only build it and change nothing on this Mac:  ./scripts/install.sh --build-only
set -euo pipefail
cd "${0:A:h}/.."

stop() { print -r -- "$1"; exit 1; }
[[ "$(uname -m)" == arm64 ]] || stop "Quietdot has only been built for Macs with Apple silicon (M1 or newer)."
(( $(sw_vers -productVersion | cut -d. -f1) >= 26 )) || stop "Quietdot needs macOS 26 or newer."
xcodebuild -version >/dev/null 2>&1 || stop "Xcode isn't ready. Install it from the App Store and open it once. If it still isn't found, run:
  sudo xcode-select -s /Applications/Xcode.app"

# Signed with your own certificate, macOS can tell a new build is the same app, so it needn't ask for Bluetooth each time.
# The team ID is read from your own certificate and stays in a file that git ignores.
if [[ ! -f App/Config/Local.xcconfig ]]; then
  TEAMS=("${(@fu)$(security find-certificate -a -c 'Apple Development' -p 2>/dev/null \
    | awk '/BEGIN CERT/{c=""} {c=c $0 "\n"} /END CERT/{print c | "openssl x509 -noout -subject -nameopt multiline"; close("openssl x509 -noout -subject -nameopt multiline")}' \
    | sed -n 's/^ *organizationalUnitName *= *//p')}")
  TEAMS=(${TEAMS:#})
  (( ${#TEAMS} > 0 )) || stop "No Apple Development certificate found. A free Apple account is enough:
  1. Open Xcode, then Settings, then Accounts, and add your Apple account.
  2. Choose Manage Certificates, press +, and pick Apple Development.
  3. Run this again."
  (( ${#TEAMS} == 1 )) || stop "You have more than one Apple team: ${TEAMS[*]}
Put the one to use in App/Config/Local.xcconfig, like this:
  DEVELOPMENT_TEAM = ${TEAMS[1]}"
  print -r -- "DEVELOPMENT_TEAM = ${TEAMS[1]}" > App/Config/Local.xcconfig
fi

BUILT="$PWD/build/xcode/Build/Products/Release/Quietdot.app"
APP="$HOME/Applications/Quietdot.app"
LSREG=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
mkdir -p build "$HOME/Applications"
echo "Building Quietdot. The first time can take a few minutes."
xcodebuild -project App/Quietdot.xcodeproj -scheme Quietdot -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath build/xcode \
  CURRENT_PROJECT_VERSION="$(date +%Y%m%d.%H%M%S)" build > build/xcodebuild.log 2>&1 \
  || { grep -E 'error:' build/xcodebuild.log || true; echo "The build failed. The full log is build/xcodebuild.log"; exit 1; }
[[ "${1:-}" == --build-only ]] && { echo "Built $BUILT"; exit 0; }
pkill -x Quietdot || true
for i in {1..30}; do pgrep -x Quietdot >/dev/null || break; sleep 0.1; done
pgrep -x Quietdot >/dev/null && { echo "The old copy will not quit. Quit it and try again."; exit 1; }
# macOS keeps the old widget running after an update, and would ask it which sizes exist.
# Stop it before the new copy goes in.
pkill -x QuietdotWidget || true
for i in {1..30}; do pgrep -x QuietdotWidget >/dev/null || break; sleep 0.1; done
# Copy next to the old one, then swap in one step, so macOS never starts a half-copied widget.
STAGE="$HOME/Applications/.Quietdot-new"
rm -rf "$STAGE"; mkdir -p "$STAGE"
ditto "$BUILT" "$STAGE/Quietdot.app"
rm -rf "$APP"
mv "$STAGE/Quietdot.app" "$APP"
rmdir "$STAGE"
# Leave only the installed copy registered, so macOS lists the widget once.
pluginkit -r "$BUILT/Contents/PlugIns/QuietdotWidget.appex" || true
"$LSREG" -u "$BUILT" || true
"$LSREG" -f "$APP"
# macOS remembers which sizes a widget offers. Registering it again makes it ask the new copy.
pkill -x QuietdotWidget || true
pluginkit -r "$APP/Contents/PlugIns/QuietdotWidget.appex" || true
sleep 1.5
pluginkit -a "$APP/Contents/PlugIns/QuietdotWidget.appex"
open "$APP"
echo "Installed $APP"
