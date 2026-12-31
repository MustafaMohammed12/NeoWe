#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
command -v xcodegen >/dev/null || brew install xcodegen
python3 scripts/make-icon.py
xcodegen generate
mkdir -p screenshots
xcodebuild -project NeoWe.xcodeproj -scheme NeoWe \
  -sdk iphonesimulator -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build-sim CODE_SIGNING_ALLOWED=NO build
APP=$(find build-sim/Build/Products -name "NeoWe.app" -path "*iphonesimulator*" | head -1)
UDID=$(xcrun simctl list devices available | grep -E "iPhone 1[6-9]|iPhone 17" | head -1 | grep -oE '[0-9A-F-]{36}')
echo "Simulator: $UDID  App: $APP"
xcrun simctl boot "$UDID" || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl install "$UDID" "$APP"
names=(home packages services offers recharge support account)
for mode in light dark; do
  xcrun simctl ui "$UDID" appearance "$mode"
  for i in 0 1 2 3 4 5 6; do
    xcrun simctl terminate "$UDID" com.neowe.personal || true
    xcrun simctl launch "$UDID" com.neowe.personal -demo -tab "$i"
    sleep 6
    xcrun simctl io "$UDID" screenshot "screenshots/${names[$i]}-$mode.png"
    # retry once if shot looks blank/black (tiny file)
    size=$(stat -f%z "screenshots/${names[$i]}-$mode.png" 2>/dev/null || echo 0)
    if [ "$size" -lt 150000 ]; then sleep 5; xcrun simctl io "$UDID" screenshot "screenshots/${names[$i]}-$mode.png"; fi
  done
done
ls -lh screenshots/
