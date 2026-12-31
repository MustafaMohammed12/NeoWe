#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
command -v xcodegen >/dev/null || brew install xcodegen
python3 scripts/make-icon.py
xcodegen generate
rm -rf build Payload NeoWe.ipa
xcodebuild -project NeoWe.xcodeproj -scheme NeoWe \
  -sdk iphoneos -configuration Release \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  build
APP=$(find build/Build/Products -name "NeoWe.app" -path "*iphoneos*" | head -1)
mkdir -p Payload
cp -R "$APP" Payload/
zip -qry NeoWe.ipa Payload
ls -lh NeoWe.ipa
