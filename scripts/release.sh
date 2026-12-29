#!/bin/zsh
# release.sh X.Y: runs all tests, builds that version, signs it, keeps the installed app in backups/, installs and opens the new one.
# It stops at the first check that fails, before the installed app is touched. TESTED=1 skips the tests when they passed on exactly this source.
# SIGN=<name of your certificate> signs with it; without it the app is signed for this Mac only.
# From a copy of the project (git worktree): BACKUPS=<the project's backups folder>. OPEN=0 installs without opening it.
set -e -o pipefail
stop() { echo "STOPPED: $1. The installed app was not changed."; exit 1 }
V=${1:?version, such as 0.9}; cd "${0:A:h}/.."; S="$PWD/build/release"; B="${BACKUPS:-$PWD/backups}"; mkdir -p "$S" "$B"
if [[ -z $TESTED ]]; then
  ./scripts/test.sh > "$S/tests.log" 2>&1 || true
  grep -q '"result" : "Passed"' "$S/tests.log" || stop "tests failed, see build/release/tests.log"
  echo "tests passed: $(grep passedTests "$S/tests.log" | tail -1 | tr -dc 0-9)"
fi
sed -i '' -E "s/MARKETING_VERSION: \"[0-9.]*\"/MARKETING_VERSION: \"$V\"/; s/CURRENT_PROJECT_VERSION: \"[0-9]*\"/CURRENT_PROJECT_VERSION: \"$(echo $V | awk -F. '{print $1*100+$2}')\"/" app/project.yml
(cd app && xcodegen generate -q)
xcodebuild -project app/chalkbrd.xcodeproj -scheme chalkbrd -derivedDataPath build -quiet -configuration Release build </dev/null > "$S/release.log" 2>&1 || stop "the app did not build, see build/release/release.log"
A="$S/sign/chalkbrd.app"; rm -rf "${S:?}/sign"; mkdir -p "$S/sign"; ditto build/Build/Products/Release/chalkbrd.app "$A"
codesign --force --deep --options runtime --timestamp=none --entitlements app/chalkbrd/chalkbrd.entitlements --sign "${SIGN:--}" "$A" 2>/dev/null
codesign --verify --deep --strict "$A" || stop "the signature is not valid"
D=$(strings "$A/Contents/MacOS/chalkbrd" | grep -cE 'CHALK_|shot-settings|move-photo' || true); [[ $D == 0 ]] || stop "$D debug strings are in the release build"
[[ $(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$A/Contents/Info.plist") == $V ]] || stop "the build has another version"
echo "built and signed $V"
if [[ -d /Applications/chalkbrd.app ]]; then
  osascript -e 'tell application id "com.chalkbrd.app" to quit' 2>/dev/null || true; sleep 2
  OLD=$(defaults read /Applications/chalkbrd.app/Contents/Info CFBundleShortVersionString)
  rm -rf "${B:?}/${OLD:?}"; ditto /Applications/chalkbrd.app "$B/$OLD/chalkbrd.app"; codesign --verify --deep --strict "$B/$OLD/chalkbrd.app" || stop "the backup of $OLD is not valid"
  echo "backup of $OLD kept"; rm -rf /Applications/chalkbrd.app
fi
ditto "$A" /Applications/chalkbrd.app; codesign --verify --deep --strict /Applications/chalkbrd.app && echo "installed $V"
[[ $OPEN == 0 ]] || { open /Applications/chalkbrd.app; sleep 3; pgrep -fl /Applications/chalkbrd.app | head -1; }
# Backups and builds carry the same identity: macOS would mix up their older icons with the one of the installed app.
L=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
for c in "$B"/*/chalkbrd.app(N) "$PWD"/build/**/Products/*/chalkbrd.app(N); do $L -u "$c" >/dev/null 2>&1 || true; done
# The Dock keeps the old icon as long as the app seems unchanged.
touch /Applications/chalkbrd.app; $L -f /Applications/chalkbrd.app
