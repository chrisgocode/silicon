#!/bin/bash
# Builds SILICON for TestFlight on a Mac and uploads it, for when Xcode Cloud cannot. The build uses the staging server.
# The archive is signed for this Mac only. Apple's own service signs the uploaded copy, so no certificate or Mac password is needed.
# BUILD is the build number. After the first Xcode Cloud build it must be higher than the latest one there, for example 30000012.1.
# Usage: scripts/testflight.sh archive | upload   (upload needs ASC_KEY_FILE, ASC_KEY_ID and ASC_ISSUER_ID)
set -euo pipefail
cd "$(dirname "$0")/../ios/App"
OUT=${OUT:-/tmp/silicon-testflight}; ARCHIVE=$OUT/Silicon.xcarchive
case "${1:-}" in
archive)
  rm -rf "$ARCHIVE"; mkdir -p "$OUT"
  sh ../../scripts/build-engine-apple.sh --check >&2 # An old engine would refuse new rules.
  xcodebuild archive -quiet -project Silicon.xcodeproj -scheme Silicon -configuration Release -destination 'generic/platform=iOS' -archivePath "$ARCHIVE" -derivedDataPath "$OUT/derived" \
    CODE_SIGNING_ALLOWED=NO \
    CURRENT_PROJECT_VERSION="${BUILD:-$(date -u +%Y%m%d.%H%M)}" SILICON_SERVER='https://silicon-staging.chrisgo.dev'
  APP=$ARCHIVE/Products/Applications/Silicon.app
  # The upload step reads the permissions it must sign for from this signature.
  cp Silicon.entitlements "$OUT/signed.entitlements"; ID=$(plutil -extract CFBundleIdentifier raw "$APP/Info.plist")
  /usr/libexec/PlistBuddy -c "Add :application-identifier string 84GUA7PC77.$ID" -c "Add :com.apple.developer.team-identifier string 84GUA7PC77" "$OUT/signed.entitlements"
  codesign --force --sign - --entitlements "$OUT/signed.entitlements" --generate-entitlement-der "$APP"; codesign --verify --strict "$APP"
  plutil -extract CFBundleIdentifier raw "$APP/Info.plist"; plutil -extract CFBundleVersion raw "$APP/Info.plist"; plutil -extract SiliconServer raw "$APP/Info.plist"
  codesign -d --entitlements - "$APP" 2>/dev/null
  ;;
upload)
  printf '%s' '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>method</key><string>app-store-connect</string><key>destination</key><string>upload</string><key>signingStyle</key><string>automatic</string><key>teamID</key><string>84GUA7PC77</string><key>manageAppVersionAndBuildNumber</key><false/></dict></plist>' > "$OUT/options.plist"
  xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$OUT/export" -exportOptionsPlist "$OUT/options.plist" -allowProvisioningUpdates \
    -authenticationKeyPath "$ASC_KEY_FILE" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID"
  ;;
*) echo "Usage: scripts/testflight.sh archive | upload"; exit 2 ;;
esac
