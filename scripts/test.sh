#!/bin/zsh
# Runs the app's tests and prints how many passed. From a folder in Documents macOS may ask first whether "xctest" may read it: use a copy elsewhere (git worktree).
cd "${0:A:h}/.."; R="$PWD/build/tests.xcresult"; mkdir -p build; (cd app && xcodegen generate -q)
for i in 1 2; do rm -rf "${R:?}"; xcodebuild -project app/chalkbrd.xcodeproj -scheme chalkbrd -derivedDataPath build -quiet -configuration Debug -destination 'platform=macOS,arch=arm64' -resultBundlePath "$R" test </dev/null 2>&1 | grep -E "error:" | grep -v "exit code" | sort -u | head -${ERRORS:-20}; xcrun xcresulttool get test-results summary --path "$R" 2>/dev/null | grep -q '"passedTests" : [1-9]' && break; done
xcrun xcresulttool get test-results summary --path "$R" | grep -E '"(passedTests|failedTests|result|testName|failureText)"'
