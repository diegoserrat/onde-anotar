#!/bin/zsh
# Archives the app and uploads it to App Store Connect (TestFlight).
# Usage (repository root): scripts/release.sh
# Bump CURRENT_PROJECT_VERSION in the project before each upload: App Store Connect
# rejects a build number it has already received.
set -euo pipefail

ARCHIVE="build/OndeAnotar.xcarchive"
rm -rf "$ARCHIVE" build/export

# Regression gate: every unit and E2E test must pass before anything is uploaded.
python3 scripts/regression.py --if-needed
xcodebuild -project OndeAnotar.xcodeproj -scheme OndeAnotar -configuration Release \
  -destination 'generic/platform=macOS' -archivePath "$ARCHIVE" -allowProvisioningUpdates archive
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath build/export \
  -exportOptionsPlist scripts/ExportOptions.plist -allowProvisioningUpdates
