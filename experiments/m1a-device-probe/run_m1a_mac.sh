#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_PATH="${SCRIPT_DIR}/M1ADeviceProbe.xcodeproj"
DERIVED_DATA="${SCRIPT_DIR}/DerivedData"

echo "=== MacShift M1A Host Environment ==="
sw_vers
xcodebuild -version
swift --version

if command -v xcodegen >/dev/null 2>&1 && [[ "${REGENERATE_XCODEGEN:-0}" == "1" ]]; then
  echo "=== Regenerating Xcode project via xcodegen ==="
  (cd "${SCRIPT_DIR}" && xcodegen generate)
fi

echo "=== 1. Running macOS Host Unit Tests ==="
xcodebuild test \
  -project "${PROJECT_PATH}" \
  -scheme M1ADeviceProbeHostTests \
  -destination 'platform=macOS' \
  -derivedDataPath "${DERIVED_DATA}"

echo "=== 2. Building iOS Simulator Target (Standard Debug) ==="
xcodebuild build \
  -project "${PROJECT_PATH}" \
  -scheme M1ADeviceProbe \
  -configuration Debug \
  -sdk iphonesimulator \
  -derivedDataPath "${DERIVED_DATA}" \
  CODE_SIGNING_ALLOWED=NO

echo "=== 3. Building iOS Simulator Target (MemoryEntitled Debug Compile Check) ==="
xcodebuild build \
  -project "${PROJECT_PATH}" \
  -scheme M1ADeviceProbeMemoryEntitled \
  -configuration DebugMemoryEntitled \
  -sdk iphonesimulator \
  -derivedDataPath "${DERIVED_DATA}" \
  CODE_SIGNING_ALLOWED=NO

echo "=== 4. Building Generic iOS Device Target (Standard Unsigned Compile Check) ==="
xcodebuild build \
  -project "${PROJECT_PATH}" \
  -scheme M1ADeviceProbe \
  -configuration Debug \
  -sdk iphoneos \
  -derivedDataPath "${DERIVED_DATA}" \
  CODE_SIGNING_ALLOWED=NO

if [[ -n "${DEVELOPMENT_TEAM:-}" ]]; then
  echo "=== 5. Signed Device Build (Standard Debug) ==="
  xcodebuild build \
    -project "${PROJECT_PATH}" \
    -scheme M1ADeviceProbe \
    -configuration Debug \
    -sdk iphoneos \
    -derivedDataPath "${DERIVED_DATA}" \
    DEVELOPMENT_TEAM="${DEVELOPMENT_TEAM}" \
    -allowProvisioningUpdates

  APP_BUNDLE="${DERIVED_DATA}/Build/Products/Debug-iphoneos/M1ADeviceProbe.app"
  if [[ -d "${APP_BUNDLE}" ]]; then
    echo "=== Effective Signed Entitlements (Standard) ==="
    codesign -d --entitlements :- "${APP_BUNDLE}" 2>&1 || true
  fi
fi

echo "=== M1A host build & test pipeline succeeded ==="
