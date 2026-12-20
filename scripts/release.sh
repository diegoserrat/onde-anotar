#!/bin/zsh
# Archives the app and uploads it to App Store Connect (TestFlight).
# Usage (repository root): scripts/release.sh
# Bump CURRENT_PROJECT_VERSION in the project before each upload: App Store Connect
# rejects a build number it has already received.
set -euo pipefail

ARCHIVE="build/OndeAnotar.xcarchive"
rm -rf "$ARCHIVE" build/export

xcodebuild -project OndeAnotar.xcodeproj -scheme OndeAnotar -destination 'platform=macOS' test
xcodebuild -project OndeAnotar.xcodeproj -scheme OndeAnotar -configuration Release \
  -destination 'generic/platform=macOS' -archivePath "$ARCHIVE" -allowProvisioningUpdates archive
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath build/export \
  -exportOptionsPlist scripts/ExportOptions.plist -allowProvisioningUpdates
