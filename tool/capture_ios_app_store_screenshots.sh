#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEVICE_NAME="${DEVICE_NAME:-iPhone 17 Pro Max}"
BUNDLE_ID="${BUNDLE_ID:-com.example.shifudan}"
OUTPUT_DIR="${OUTPUT_DIR:-$ROOT_DIR/metadata/ios/screenshots/raw/zh-Hans}"
APP_PATH="$ROOT_DIR/build/ios/iphonesimulator/Runner.app"

find_device_udid() {
  local name="$1"
  xcrun simctl list devices available | sed -n "s/^[[:space:]]*${name} (\\([^)]*\\)) .*/\\1/p" | head -n 1
}

DEVICE_UDID="${DEVICE_UDID:-$(find_device_udid "$DEVICE_NAME")}"

if [[ -z "$DEVICE_UDID" ]]; then
  echo "Unable to find simulator device: $DEVICE_NAME" >&2
  exit 1
fi

mkdir -p "$OUTPUT_DIR"

echo "Using simulator: $DEVICE_NAME ($DEVICE_UDID)"
open -a Simulator >/dev/null 2>&1 || true
xcrun simctl boot "$DEVICE_UDID" >/dev/null 2>&1 || true
xcrun simctl bootstatus "$DEVICE_UDID" -b
xcrun simctl ui "$DEVICE_UDID" appearance light >/dev/null 2>&1 || true

echo "Building iOS simulator app..."
(
  cd "$ROOT_DIR"
  flutter build ios --simulator
)

if [[ ! -d "$APP_PATH" ]]; then
  echo "Built app not found at $APP_PATH" >&2
  exit 1
fi

echo "Installing app..."
xcrun simctl install "$DEVICE_UDID" "$APP_PATH"

echo "Applying screenshot-friendly status bar..."
xcrun simctl status_bar "$DEVICE_UDID" override \
  --time "9:41" \
  --dataNetwork wifi \
  --wifiMode active \
  --wifiBars 3 \
  --cellularMode notSupported \
  --batteryState charged \
  --batteryLevel 100

capture_target() {
  local filename="$1"
  local target="$2"
  local output_path="$OUTPUT_DIR/$filename.png"

  echo "Capturing $filename ..."
  xcrun simctl terminate "$DEVICE_UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
  xcrun simctl launch "$DEVICE_UDID" "$BUNDLE_ID" --screenshot-target "$target" >/dev/null
  sleep 4
  xcrun simctl io "$DEVICE_UDID" screenshot "$output_path" >/dev/null
}

capture_target "01-dashboard" "dashboard"
capture_target "02-quotes" "quotes"
capture_target "03-workorders" "workorders"
capture_target "04-photo-detail" "photo-detail"
capture_target "05-repair-history" "repair-history"

echo "Clearing status bar override..."
xcrun simctl status_bar "$DEVICE_UDID" clear

echo "Screenshots saved to:"
echo "  $OUTPUT_DIR"
