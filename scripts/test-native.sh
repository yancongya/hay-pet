#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ $# -ne 1 ]]; then
  echo 'Usage: bash scripts/test-native.sh <iOS-simulator-or-Android-device-id>' >&2
  exit 2
fi
case "$1" in
  chrome|web-server|macos|linux|windows)
    echo 'Select an iOS simulator or Android emulator/device, not a desktop or web target.' >&2
    exit 2 ;;
esac
python3 "$ROOT_DIR/scripts/check-native-config.py"
cd "$ROOT_DIR/flutter"
bash "$ROOT_DIR/scripts/run-flutter-test.sh" integration_test/app_navigation_test.dart -d "$1" \
  --dart-define=HAYPET_DEMO_PREVIEW=false
