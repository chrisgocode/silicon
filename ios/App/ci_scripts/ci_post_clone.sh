#!/bin/sh
# Xcode Cloud runs this after each clone. It only checks: nothing is installed or built here.
set -eu
[ "${CI_XCODEBUILD_ACTION:-}" != test-without-building ] || exit 0 # This part of a test has no source code.
sh "$CI_PRIMARY_REPOSITORY_PATH/scripts/build-engine-apple.sh" --check || {
  echo "error: ios/SiliconEngine.xcframework does not match engine/rust. Run scripts/build-engine-apple.sh and commit the result." >&2; exit 1; }
