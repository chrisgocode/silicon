#!/bin/sh
# Xcode Cloud runs this after each xcodebuild, also after a failed one. It checks the app that goes to TestFlight.
set -eu
[ "${CI_XCODEBUILD_ACTION:-}" = archive ] && [ "${CI_XCODEBUILD_EXIT_CODE:-1}" = 0 ] || exit 0
server=$(plutil -extract SiliconServer raw "$CI_ARCHIVE_PATH/Products/Applications/Silicon.app/Info.plist")
[ "$server" = https://silicon-staging.chrisgo.dev ] || { echo "error: The app uses the server '$server' instead of staging." >&2; exit 1; }
# Apple does not document this folder's contents, so a missing number is shown but does not stop the build.
for ipa in "${CI_APP_STORE_SIGNED_APP_PATH:-}"/*.ipa; do
  number=$(unzip -p "$ipa" 'Payload/Silicon.app/Info.plist' 2>/dev/null | plutil -extract CFBundleVersion raw - 2>/dev/null) || number=unknown
  echo "Build number in the exported app: $number. Expected: $CI_BUILD_NUMBER."
done
