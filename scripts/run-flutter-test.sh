#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_FILE="$(mktemp "${TMPDIR:-/tmp}/haypet-flutter-test.XXXXXX")"
trap 'rm -f "$LOG_FILE"' EXIT
trap 'exit 130' INT TERM

cd "$ROOT_DIR/flutter"
set +e
STATUS=130
flutter test "$@" 2>&1 | tee "$LOG_FILE"
STATUS=${PIPESTATUS[0]}
set -e

if [[ "$STATUS" -ne 0 ]]; then
  exit "$STATUS"
fi

if grep -Eqi 'Building native assets failed|build\.dart returned with exit code|Uncaught (exception|error)|Unhandled exception|Some tests failed|No space left on device|[[:space:]]\[E\]([[:space:]]|$)' "$LOG_FILE"; then
  echo '[flutter-test] Flutter reported a test/runtime failure despite a zero exit code.' >&2
  exit 1
fi
