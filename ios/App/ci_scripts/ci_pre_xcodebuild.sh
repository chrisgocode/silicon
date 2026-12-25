#!/bin/sh
# Xcode Cloud runs this before each xcodebuild. Only an archive, which goes to TestFlight, needs changes.
set -eu
[ "${CI_XCODEBUILD_ACTION:-}" = archive ] || exit 0
# Apple writes CI_BUILD_NUMBER into the app. TestFlight has 20261224.349, and the server locks out lower builds.
[ "$CI_BUILD_NUMBER" -gt 20261224 ] || {
  echo "error: Build number $CI_BUILD_NUMBER is too low. In App Store Connect, open Xcode Cloud > Settings > Build Number and set Next Build Number to 30000000." >&2; exit 1; }
plutil -replace SiliconServer -string https://silicon-staging.chrisgo.dev "$CI_PRIMARY_REPOSITORY_PATH/ios/App/Info.plist"
echo "Build $CI_BUILD_NUMBER uses the staging server."
