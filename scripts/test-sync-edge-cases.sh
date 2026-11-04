#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SERVER_PYTHON="${HAYPET_SERVER_PYTHON:-$ROOT_DIR/server/.venv/bin/python}"

cd "$ROOT_DIR/server"
"$SERVER_PYTHON" -m pytest tests/test_sync_edge_cases.py -q

cd "$ROOT_DIR/flutter"
bash "$ROOT_DIR/scripts/run-flutter-test.sh" test/sync_edge_cases_test.dart
flutter analyze \
  lib/services/sync_engine.dart \
  lib/services/sync_change_store.dart \
  lib/services/sync_realtime_service.dart \
  lib/services/sync_pull_applier_io.dart \
  test/sync_edge_cases_test.dart

cd "$ROOT_DIR"
git diff --check
