#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUN_WEB_SMOKE="${HAYPET_RUN_WEB_SMOKE:-0}"
RUN_AUTH_JOURNEY="${HAYPET_RUN_AUTH_JOURNEY:-0}"
RUN_NATIVE_RECORD_SMOKE="${HAYPET_RUN_NATIVE_RECORD_SMOKE:-0}"
QA_PHASE="${HAYPET_QA_PHASE:-full}"
case "$QA_PHASE" in
  full) ;;
  browser)
    if [[ "$RUN_WEB_SMOKE" != "1" || "$RUN_AUTH_JOURNEY" != "1" || "$RUN_NATIVE_RECORD_SMOKE" != "1" ]]; then
      echo "[smoke-sync] Browser phase requires web, authenticated and native HTTP smoke." >&2
      exit 1
    fi ;;
  *) echo "[smoke-sync] Unknown QA phase: $QA_PHASE" >&2; exit 1 ;;
esac
PORT_A="${HAYPET_WEB_PORT_A:-5190}"
PORT_B="${HAYPET_WEB_PORT_B:-5191}"
API_PORT="${HAYPET_API_PORT:-18080}"
MCP_API_PORT="${HAYPET_MCP_API_PORT:-18085}"
VUE_PORT="${HAYPET_VUE_PORT:-5177}"
ADMIN_EMAIL="sync-admin@example.com"
ADMIN_PASSWORD="test123456"
SERVER_PYTHON="${HAYPET_SERVER_PYTHON:-}"

cd "$ROOT_DIR"

run_step() {
  local title="$1"
  shift
  printf '\n[smoke-sync] %s\n' "$title"
  "$@"
}

prepare_playwright() {
  if [[ -n "${HAYPET_PLAYWRIGHT_ROOT:-}" ]]; then
    PLAYWRIGHT_TMP="$HAYPET_PLAYWRIGHT_ROOT"
    if [[ ! -f "$PLAYWRIGHT_TMP/node_modules/playwright/package.json" ]]; then
      echo "[smoke-sync] Prepared Playwright dependency is missing." >&2
      return 1
    fi
  else
    PLAYWRIGHT_TMP="$(mktemp -d)"
    TEMP_DIRS+=("$PLAYWRIGHT_TMP")
    run_step "Install temporary Playwright package" \
      npm --prefix "$PLAYWRIGHT_TMP" install --silent playwright@1.58.0
  fi
}

invalidate_flutter_web_entrypoints() {
  # Flutter 3.41 does not track plugin metadata in WebEntrypointTarget inputs.
  # Invalidate only generated stamps, never source, installed data or the SDK.
  local stamp
  for stamp in "$ROOT_DIR"/flutter/.dart_tool/flutter_build/*/web_entrypoint.stamp; do
    if [[ -f "$stamp" ]]; then
      rm -- "$stamp"
    fi
  done
}

start_static_server_if_needed() {
  local port="$1"
  printf '[smoke-sync] Starting Flutter release static server on %s\n' "$port"
  (
    cd "$ROOT_DIR/flutter/build/web"
    exec python3 -m http.server "$port" --bind 127.0.0.1 >"$RUNTIME_TMP/flutter-${port}.log" 2>&1
  ) &
  SERVER_PIDS+=("$!")
}

wait_for_http() {
  local url="$1"
  local attempts="${2:-40}"
  for _ in $(seq 1 "$attempts"); do
    if curl -fsS "$url" >/dev/null 2>&1; then
      return 0
    fi
    sleep 0.5
  done
  echo "[smoke-sync] Timed out waiting for $url" >&2
  return 1
}

cleanup() {
  if [[ ${#SERVER_PIDS[@]} -gt 0 ]]; then
    kill "${SERVER_PIDS[@]}" >/dev/null 2>&1 || true
    wait "${SERVER_PIDS[@]}" >/dev/null 2>&1 || true
  fi
  if [[ ${#TEMP_DIRS[@]} -gt 0 ]]; then
    rm -rf "${TEMP_DIRS[@]}" >/dev/null 2>&1 || true
  fi
}

SERVER_PIDS=()
TEMP_DIRS=()
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

RUNTIME_TMP="$(mktemp -d)"
TEMP_DIRS+=("$RUNTIME_TMP")

if [[ -z "$SERVER_PYTHON" ]]; then
  if [[ -x "$ROOT_DIR/server/.venv/bin/python" ]]; then
    SERVER_PYTHON="$ROOT_DIR/server/.venv/bin/python"
  elif [[ -x "$ROOT_DIR/.venv/bin/python" ]]; then
    SERVER_PYTHON="$ROOT_DIR/.venv/bin/python"
  else
    SERVER_PYTHON="python3"
  fi
fi

# Children must use the exact interpreter already verified below.
export HAYPET_SERVER_PYTHON="$SERVER_PYTHON"

if ! "$SERVER_PYTHON" -m pytest --version >/dev/null 2>&1; then
  cat >&2 <<EOF
[smoke-sync] pytest is not available for: $SERVER_PYTHON
[smoke-sync] Install server test dependencies first, for example:
  python3 -m venv server/.venv
  server/.venv/bin/python -m pip install -r server/requirements.txt
EOF
  exit 1
fi

run_step "MCP SDK/SSE dependencies (required)" \
  "$SERVER_PYTHON" scripts/smoke-mcp-session.py --check-dependencies

run_step "Native plugin configuration" python3 scripts/check-native-config.py

# Never reuse a developer server: a stale build/backend would invalidate evidence.
CHECK_PORTS=("${HAYPET_PET_CONFIG_API_PORT:-18082}" "${HAYPET_USER_TAG_API_PORT:-18083}" "$MCP_API_PORT")
if [[ "$RUN_WEB_SMOKE" == "1" || "$RUN_AUTH_JOURNEY" == "1" ]]; then
  CHECK_PORTS+=("$PORT_A" "$PORT_B")
fi
if [[ "$RUN_AUTH_JOURNEY" == "1" || "$RUN_NATIVE_RECORD_SMOKE" == "1" ]]; then
  CHECK_PORTS+=("$API_PORT")
fi
if [[ "$RUN_AUTH_JOURNEY" == "1" ]]; then
  CHECK_PORTS+=("$VUE_PORT")
fi
"$SERVER_PYTHON" - "${CHECK_PORTS[@]}" <<'PY'
import socket
import sys

ports = [int(value) for value in sys.argv[1:]]
if len(set(ports)) != len(ports):
    raise SystemExit('[smoke-sync] Test ports must be distinct.')
for port in ports:
    with socket.socket() as listener:
        listener.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        try:
            listener.bind(('127.0.0.1', port))
        except OSError:
            raise SystemExit(f'[smoke-sync] Port {port} is occupied. Select a separate HAYPET_*_PORT; do not reuse another service.')
PY

if [[ "$QA_PHASE" == "full" ]]; then
# Always run real SDK traffic; the helper owns its temporary DB and MCP-enabled API.
run_step "MCP SDK/SSE real-account session smoke (required)" \
  "$SERVER_PYTHON" scripts/smoke-mcp-session.py --port "$MCP_API_PORT"

run_step "Server sync contract tests" \
  bash -c "cd server && '$SERVER_PYTHON' -m pytest tests/test_sync_contract.py tests/test_sync_e2e_contract.py tests/test_settings_sync_receipts.py tests/test_account_settings_contract.py tests/test_user_tags_contract.py tests/test_event_tag_ids_contract.py tests/test_record_push_projection.py tests/test_record_rest_sync.py tests/test_photo_push_projection.py tests/test_pet_tag_push_lifecycle.py tests/test_pet_tag_sync_receipts.py tests/test_pet_delete_lifecycle.py tests/test_pet_deletion_evidence.py tests/test_private_media.py tests/test_media_namespaces.py tests/test_media_ranges.py tests/test_recovery_update_guards.py tests/test_media_upload_sessions.py"

run_step "Flutter sync and AI tests" \
  bash "$ROOT_DIR/scripts/run-flutter-test.sh" --concurrency=1 test/sync_engine_test.dart test/sync_change_store_test.dart test/sync_change_store_session_test.dart test/sync_queue_zone_test.dart test/syncing_record_repository_test.dart test/sync_realtime_service_test.dart test/ai_chat_provider_test.dart test/pet_config_repository_test.dart test/media_resolver_test.dart test/user_facing_error_test.dart test/user_tag_sync_test.dart test/native_record_sync_test.dart test/native_record_draft_fidelity_test.dart test/record_api_timestamp_test.dart test/record_form_dialog_contract_test.dart

run_step "Flutter account scope and pending-change regression" \
  bash "$ROOT_DIR/scripts/run-flutter-test.sh" --no-pub --concurrency=1 \
    test/account_storage_isolation_test.dart test/account_settings_store_test.dart \
    test/storage_stats_test.dart test/storage_stats_provider_test.dart \
    test/storage_management_screen_test.dart \
    test/drift_sync_change_store_test.dart test/native_outbox_crash_test.dart \
    test/database_timestamp_migration_test.dart \
    test/settings_scope_provider_test.dart test/settings_pull_scope_test.dart \
    test/native_settings_atomic_test.dart test/native_settings_provider_test.dart \
    test/settings_field_sync_test.dart test/native_settings_field_atomic_test.dart \
    test/settings_field_widgets_test.dart test/settings_media_consumers_test.dart \
    test/web_settings_pull_scope_test.dart test/native_pull_pending_test.dart \
    test/sync_photo_refresh_test.dart \
    test/native_photo_pending_test.dart test/native_photo_session_test.dart \
    test/native_photo_atomic_test.dart test/native_pet_user_tag_pending_test.dart \
    test/native_pet_user_tag_session_test.dart test/native_catalog_mutation_test.dart \
    test/native_pet_deletion_recovery_test.dart test/native_pet_deletion_child_guard_test.dart \
    test/pet_deletion_evidence_test.dart test/native_remote_pet_deletion_recovery_test.dart \
    test/sync_remote_recovery_summary_test.dart \
    test/native_pet_restoration_plan_test.dart test/native_pet_restoration_executor_test.dart \
    test/remote_pet_recovery_screen_test.dart \
    test/pet_deletion_push_refresh_test.dart \
    test/catalog_timestamp_test.dart test/catalog_creation_recovery_ui_test.dart \
    test/sync_push_receipt_test.dart test/sync_pet_dependency_test.dart \
    test/sync_media_prerequisite_test.dart test/sync_media_status_test.dart \
    test/native_record_creation_recovery_test.dart \
    test/user_tag_state_session_test.dart

run_step "Flutter private media consumers" \
  bash "$ROOT_DIR/scripts/run-flutter-test.sh" --no-pub --concurrency=1 \
    test/api_photo_repository_test.dart test/media_upload_retry_test.dart \
    test/native_media_store_test.dart test/native_media_migration_test.dart \
    test/media_use_test.dart test/native_media_lifecycle_test.dart \
    test/native_storage_measurement_test.dart test/native_media_references_test.dart \
    test/native_media_sync_test.dart test/native_media_producer_test.dart \
    test/native_media_record_update_test.dart \
    test/media_access_local_test.dart \
    test/media_access_service_test.dart test/media_access_widget_test.dart \
    test/ai_chat_media_test.dart test/online_lessons_media_test.dart \
    test/pet_avatar_test.dart test/media_video_player_test.dart \
    test/image_upload_widget_test.dart test/photos_screen_test.dart \
    test/lesson_schedule_store_test.dart test/report_print_dialog_test.dart

run_step "Pet config real-account pull smoke" \
  bash scripts/smoke-pet-config-sync.sh

run_step "User tags real-account cross-client smoke" \
  bash scripts/smoke-user-tags-sync.sh

else
  printf '\n[smoke-sync] Explicit browser phase: prior contract/MCP/catalog/tag checks not included in this run.\n'
fi

run_step "Flutter sync analyze" \
    bash -c "cd '$ROOT_DIR/flutter' && flutter analyze lib/database/app_database.dart lib/repositories/drift_photo_repository.dart lib/repositories/photo_repository_provider.dart lib/repositories/photo_repository_provider_io.dart lib/repositories/syncing_photo_repository.dart lib/providers/photo_providers.dart lib/services/sync_pull_applier_io.dart lib/screens/settings/sync_backup_screen.dart lib/screens/settings/sync_detail_screen.dart lib/models/pet_config.dart lib/repositories/api_pet_config_repository.dart lib/providers/pet_config_provider.dart lib/utils/media_resolver.dart lib/screens/pet_profile/pet_profile_screen.dart lib/models/user_tag.dart lib/repositories/user_tag_repository.dart lib/repositories/api_user_tag_repository.dart lib/repositories/drift_user_tag_repository.dart lib/repositories/syncing_user_tag_repository.dart lib/providers/user_tag_providers.dart test/sync_engine_test.dart test/sync_realtime_service_test.dart test/ai_chat_provider_test.dart test/pet_config_repository_test.dart test/media_resolver_test.dart test/pet_config_real_account_smoke_test.dart test/user_tag_sync_test.dart test/user_tag_real_account_smoke_test.dart"

run_step "Whitespace check" git diff --check

if [[ "$RUN_WEB_SMOKE" == "1" || "$RUN_AUTH_JOURNEY" == "1" ]]; then
  run_step "Refresh generated Flutter Web plugin entrypoints" invalidate_flutter_web_entrypoints
fi

if [[ "$RUN_WEB_SMOKE" == "1" ]]; then
  if ! command -v npm >/dev/null 2>&1; then
    echo "[smoke-sync] npm is required for Playwright web smoke." >&2
    exit 1
  fi

  DEMO_PREVIEW="true"
  if [[ "$RUN_AUTH_JOURNEY" == "1" ]]; then
    DEMO_PREVIEW="false"
  fi
  run_step "Flutter release web build" \
    bash -c "cd flutter && flutter build web --release --no-wasm-dry-run --pwa-strategy=none --dart-define=HAYPET_DEMO_PREVIEW=$DEMO_PREVIEW --dart-define=HAYPET_API_BASE_URL=http://127.0.0.1:${API_PORT}/api/v1"
  start_static_server_if_needed "$PORT_A"
  start_static_server_if_needed "$PORT_B"
  sleep 2

  prepare_playwright

  run_step "Dual Flutter web preview smoke" \
    env HAYPET_WEB_URLS="http://127.0.0.1:${PORT_A},http://127.0.0.1:${PORT_B}" \
      NODE_PATH="$PLAYWRIGHT_TMP/node_modules" \
      node scripts/smoke-flutter-web-preview.mjs
else
  printf '\n[smoke-sync] Skipped web preview smoke. Set HAYPET_RUN_WEB_SMOKE=1 to include Flutter web build and dual preview checks.\n'
fi

if [[ "$RUN_AUTH_JOURNEY" == "1" ]]; then
  if ! command -v npm >/dev/null 2>&1; then
    echo "[smoke-sync] npm is required for authenticated browser journey." >&2
    exit 1
  fi

  run_step "Browser theme audit helper regression" \
    node --test "$ROOT_DIR/scripts/tests/audit-web-pages.test.mjs" \
      "$ROOT_DIR/scripts/tests/settings-journey-values.test.mjs"

  if [[ "$RUN_WEB_SMOKE" != "1" ]]; then
    run_step "Flutter release web build" \
      bash -c "cd flutter && flutter build web --release --no-wasm-dry-run --pwa-strategy=none --dart-define=HAYPET_DEMO_PREVIEW=false --dart-define=HAYPET_API_BASE_URL=http://127.0.0.1:${API_PORT}/api/v1"
    start_static_server_if_needed "$PORT_A"
    start_static_server_if_needed "$PORT_B"
    sleep 2
  fi

  if [[ -z "${PLAYWRIGHT_TMP:-}" ]]; then
    prepare_playwright
  fi
fi

if [[ "$RUN_NATIVE_RECORD_SMOKE" == "1" || "$RUN_AUTH_JOURNEY" == "1" ]]; then
  BACKEND_TMP="$(mktemp -d)"
  TEMP_DIRS+=("$BACKEND_TMP")
  printf '\n[smoke-sync] Start temporary FastAPI backend\n'
  (
    cd "$ROOT_DIR/server"
    exec env HAYPET_DISABLE_MCP=0 BOOTSTRAP_ADMIN_EMAIL="$ADMIN_EMAIL" \
      BOOTSTRAP_ADMIN_PASSWORD="$ADMIN_PASSWORD" DATA_DIR="$BACKEND_TMP/data" \
      DATABASE_URL="sqlite:///$BACKEND_TMP/haypet.db" \
      CORS_ORIGINS="[\"http://127.0.0.1:${PORT_A}\",\"http://127.0.0.1:${PORT_B}\",\"http://localhost:${PORT_A}\",\"http://localhost:${PORT_B}\",\"http://127.0.0.1:${VUE_PORT}\"]" \
      "$SERVER_PYTHON" -m uvicorn src.main:app --host 127.0.0.1 --port "$API_PORT" \
      >"$RUNTIME_TMP/api-${API_PORT}.log" 2>&1
  ) &
  SERVER_PIDS+=("$!")
  wait_for_http "http://127.0.0.1:${API_PORT}/healthz"

  NATIVE_RECORD_EVIDENCE="${HAYPET_UI_AUDIT_DIR:-$ROOT_DIR/output/playwright/native-record-sync}"
  if [[ "$NATIVE_RECORD_EVIDENCE" != /* ]]; then
    NATIVE_RECORD_EVIDENCE="$ROOT_DIR/$NATIVE_RECORD_EVIDENCE"
  fi
  run_step "Native Drift / real-account record, photo, settings and catalog sync (not device acceptance)" \
    env HAYPET_NATIVE_RECORD_API_BASE="http://127.0.0.1:${API_PORT}/api/v1" \
      HAYPET_NATIVE_RECORD_EVIDENCE_DIR="$NATIVE_RECORD_EVIDENCE" \
      bash "$ROOT_DIR/scripts/run-flutter-test.sh" --concurrency=1 test/record_sync_real_account_smoke_test.dart \
        test/photo_sync_real_account_smoke_test.dart test/settings_sync_real_account_smoke_test.dart \
        test/media_upload_real_account_smoke_test.dart \
        test/catalog_sync_real_account_smoke_test.dart \
        --concurrency=1 --reporter expanded
else
  printf '\n[smoke-sync] Skipped Native Drift / real-account HTTP smoke. Set HAYPET_RUN_NATIVE_RECORD_SMOKE=1 to include it without a browser build.\n'
fi

if [[ "$RUN_AUTH_JOURNEY" == "1" ]]; then
  printf '\n[smoke-sync] Start Vue Web client\n'
  (
    cd "$ROOT_DIR/frontend"
    exec env VITE_API_BASE_URL="http://127.0.0.1:${API_PORT}/api/v1" \
      "$ROOT_DIR/frontend/node_modules/.bin/vite" --host 127.0.0.1 \
      --port "$VUE_PORT" --strictPort >"$RUNTIME_TMP/vue-${VUE_PORT}.log" 2>&1
  ) &
  SERVER_PIDS+=("$!")
  wait_for_http "http://127.0.0.1:${VUE_PORT}/login"

  run_step "Authenticated browser sync journey" \
    env HAYPET_WEB_URLS="http://127.0.0.1:${PORT_A},http://127.0.0.1:${PORT_B}" \
      HAYPET_API_BASE="http://127.0.0.1:${API_PORT}/api/v1" \
      HAYPET_WS_BASE="ws://127.0.0.1:${API_PORT}/ws" \
      HAYPET_VUE_URL="http://127.0.0.1:${VUE_PORT}" \
      HAYPET_ADMIN_EMAIL="$ADMIN_EMAIL" \
      HAYPET_ADMIN_PASSWORD="$ADMIN_PASSWORD" \
      NODE_PATH="$PLAYWRIGHT_TMP/node_modules" \
      node scripts/smoke-authenticated-sync-journey.mjs
else
  printf '\n[smoke-sync] Skipped authenticated browser journey. Set HAYPET_RUN_AUTH_JOURNEY=1 to run browser login/sync/WebSocket checks.\n'
fi

printf '\n[smoke-sync] Completed successfully.\n'
