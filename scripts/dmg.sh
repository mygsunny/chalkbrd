#!/bin/zsh
# dmg.sh: builds the version named in app/project.yml and puts it into build/dmg/chalkbrd-X.Y.dmg, ready to be passed on, with its checksum beside it.
# Nothing is installed. SIGN=<name of your certificate> signs with it; without it the app is signed without a developer account, and macOS asks once before opening it.
# Run the tests before.
set -e -o pipefail
stop() { echo "STOPPED: $1."; exit 1 }
cd "${0:A:h}/.."; S="$PWD/build/dmg"; rm -rf "${S:?}"; mkdir -p "$S/chalkbrd"
V=$(sed -nE 's/.*MARKETING_VERSION: "([0-9.]+)".*/\1/p' app/project.yml)
(cd app && xcodegen generate -q)
xcodebuild -project app/chalkbrd.xcodeproj -scheme chalkbrd -derivedDataPath build -quiet -configuration Release build </dev/null > "$S/build.log" 2>&1 || stop "the app did not build, see build/dmg/build.log"
A="$S/chalkbrd/chalkbrd.app"; ditto build/Build/Products/Release/chalkbrd.app "$A"
[[ $(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$A/Contents/Info.plist") == $V ]] || stop "the build has another version"
cp THIRD_PARTY_NOTICES.md "$A/Contents/Resources/"
codesign --force --deep --options runtime --timestamp=none --entitlements app/chalkbrd/chalkbrd.entitlements --sign "${SIGN:--}" "$A" 2>/dev/null
codesign --verify --deep --strict "$A" || stop "the signature is not valid"
D=$(strings "$A/Contents/MacOS/chalkbrd" | grep -cE "CHALK_|shot-settings|move-photo|$HOME" || true); [[ $D == 0 ]] || stop "$D debug or private strings are in the release build"
ln -s /Applications "$S/chalkbrd/Applications"
hdiutil create -quiet -volname "chalkbrd $V" -srcfolder "$S/chalkbrd" -fs APFS -format ULFO "$S/chalkbrd-$V.dmg"
hdiutil verify -quiet "$S/chalkbrd-$V.dmg" || stop "the disk image is damaged"
(cd "$S" && shasum -a 256 "chalkbrd-$V.dmg" | tee "chalkbrd-$V.dmg.sha256")
