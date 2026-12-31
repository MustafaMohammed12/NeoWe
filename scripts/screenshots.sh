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
# bootstatus can hang indefinitely on CI runners; bound it to 180s.
xcrun simctl bootstatus "$UDID" -b &
BOOT_PID=$!
for _ in $(seq 1 36); do
  kill -0 "$BOOT_PID" 2>/dev/null || break
  sleep 5
done
if kill -0 "$BOOT_PID" 2>/dev/null; then
  echo "bootstatus timed out after 180s; continuing anyway"
  kill "$BOOT_PID" 2>/dev/null || true
fi
wait "$BOOT_PID" 2>/dev/null || true
xcrun simctl install "$UDID" "$APP"
names=(home packages services offers recharge support account)
# Seeded data exists ONLY via this simulator launch argument (no UI path);
# production launches always start at real WE login with no fake numbers.
for mode in light dark; do
  xcrun simctl ui "$UDID" appearance "$mode"
  sleep 3
  for i in 0 1 2 3 4 5 6; do
    out="screenshots/${names[$i]}-$mode.png"
    for attempt in 1 2 3; do
      xcrun simctl terminate "$UDID" com.neowe.personal || true
      sleep 2
      xcrun simctl launch "$UDID" com.neowe.personal -screenshot-seed -tab "$i"
      sleep 10
      xcrun simctl io "$UDID" screenshot "$out"
      size=$(stat -f%z "$out" 2>/dev/null || echo 0)
      echo "$out attempt $attempt size $size"
      # Blank/black captures are ~60-75KB; real glass screens are far larger.
      if [ "$size" -ge 150000 ]; then break; fi
      sleep 5
    done
  done
done
# Report duplicates honestly (identical hashes = capture fault, not app data).
md5 screenshots/*.png || md5sum screenshots/*.png
ls -lh screenshots/
