#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUN_WEB_SMOKE="${HAYPET_RUN_WEB_SMOKE:-0}"
RUN_AUTH_JOURNEY="${HAYPET_RUN_AUTH_JOURNEY:-0}"
PORT_A="${HAYPET_WEB_PORT_A:-5190}"
PORT_B="${HAYPET_WEB_PORT_B:-5191}"
API_PORT="${HAYPET_API_PORT:-18080}"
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

port_open() {
  local port="$1"
  curl -fsS "http://127.0.0.1:${port}/" >/dev/null 2>&1
}

start_static_server_if_needed() {
  local port="$1"
  if port_open "$port"; then
    printf '[smoke-sync] Reusing existing server on %s\n' "$port"
    return 0
  fi
  printf '[smoke-sync] Starting Flutter static server on %s\n' "$port"
  (
    cd "$ROOT_DIR/flutter/build/web"
    python3 -m http.server "$port" --bind 127.0.0.1 >/tmp/haypet-flutter-${port}.log 2>&1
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

if [[ -z "$SERVER_PYTHON" ]]; then
  if [[ -x "$ROOT_DIR/server/.venv/bin/python" ]]; then
    SERVER_PYTHON="$ROOT_DIR/server/.venv/bin/python"
  elif [[ -x "$ROOT_DIR/.venv/bin/python" ]]; then
    SERVER_PYTHON="$ROOT_DIR/.venv/bin/python"
  else
    SERVER_PYTHON="python3"
  fi
fi

if ! "$SERVER_PYTHON" -m pytest --version >/dev/null 2>&1; then
  cat >&2 <<EOF
[smoke-sync] pytest is not available for: $SERVER_PYTHON
[smoke-sync] Install server test dependencies first, for example:
  python3 -m venv server/.venv
  server/.venv/bin/python -m pip install -r server/requirements.txt
EOF
  exit 1
fi

run_step "Server sync contract tests" \
  bash -lc "cd server && '$SERVER_PYTHON' -m pytest tests/test_sync_contract.py tests/test_sync_e2e_contract.py tests/test_user_tags_contract.py tests/test_event_tag_ids_contract.py"

run_step "Flutter sync and AI tests" \
  bash -lc "cd flutter && flutter test test/sync_engine_test.dart test/sync_realtime_service_test.dart test/ai_chat_provider_test.dart test/pet_config_repository_test.dart test/media_resolver_test.dart test/user_tag_sync_test.dart"

run_step "Pet config real-account pull smoke" \
  bash scripts/smoke-pet-config-sync.sh

run_step "User tags real-account cross-client smoke" \
  bash scripts/smoke-user-tags-sync.sh

run_step "Flutter sync analyze" \
  bash -lc "cd flutter && flutter analyze lib/database/app_database.dart lib/repositories/drift_photo_repository.dart lib/repositories/photo_repository_provider.dart lib/repositories/photo_repository_provider_io.dart lib/repositories/syncing_photo_repository.dart lib/providers/photo_providers.dart lib/services/sync_pull_applier_io.dart lib/screens/settings/sync_backup_screen.dart lib/screens/settings/sync_detail_screen.dart lib/models/pet_config.dart lib/repositories/api_pet_config_repository.dart lib/providers/pet_config_provider.dart lib/utils/media_resolver.dart lib/screens/pet_profile/pet_profile_screen.dart lib/models/user_tag.dart lib/repositories/user_tag_repository.dart lib/repositories/api_user_tag_repository.dart lib/repositories/drift_user_tag_repository.dart lib/repositories/syncing_user_tag_repository.dart lib/providers/user_tag_providers.dart test/sync_engine_test.dart test/sync_realtime_service_test.dart test/ai_chat_provider_test.dart test/pet_config_repository_test.dart test/media_resolver_test.dart test/pet_config_real_account_smoke_test.dart test/user_tag_sync_test.dart test/user_tag_real_account_smoke_test.dart"

run_step "Whitespace check" git diff --check

if [[ "$RUN_WEB_SMOKE" == "1" ]]; then
  if ! command -v npm >/dev/null 2>&1; then
    echo "[smoke-sync] npm is required for Playwright web smoke." >&2
    exit 1
  fi

  DEMO_PREVIEW="true"
  if [[ "$RUN_AUTH_JOURNEY" == "1" ]]; then
    DEMO_PREVIEW="false"
  fi
  run_step "Flutter web build" \
    bash -lc "cd flutter && flutter build web --debug --pwa-strategy=none --dart-define=HAYPET_DEMO_PREVIEW=$DEMO_PREVIEW --dart-define=HAYPET_API_BASE_URL=http://127.0.0.1:${API_PORT}/api/v1"

  start_static_server_if_needed "$PORT_A"
  start_static_server_if_needed "$PORT_B"
  sleep 2

  PLAYWRIGHT_TMP="$(mktemp -d)"
  TEMP_DIRS+=("$PLAYWRIGHT_TMP")
  run_step "Install temporary Playwright package" \
    npm --prefix "$PLAYWRIGHT_TMP" install --silent playwright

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

  if [[ "$RUN_WEB_SMOKE" != "1" ]]; then
    run_step "Flutter web build" \
      bash -lc "cd flutter && flutter build web --debug --pwa-strategy=none --dart-define=HAYPET_DEMO_PREVIEW=false --dart-define=HAYPET_API_BASE_URL=http://127.0.0.1:${API_PORT}/api/v1"
    start_static_server_if_needed "$PORT_A"
    start_static_server_if_needed "$PORT_B"
    sleep 2
  fi

  if [[ -z "${PLAYWRIGHT_TMP:-}" ]]; then
    PLAYWRIGHT_TMP="$(mktemp -d)"
    TEMP_DIRS+=("$PLAYWRIGHT_TMP")
    run_step "Install temporary Playwright package" \
      npm --prefix "$PLAYWRIGHT_TMP" install --silent playwright
  fi

  BACKEND_TMP="$(mktemp -d)"
  TEMP_DIRS+=("$BACKEND_TMP")
  run_step "Start temporary FastAPI backend" \
    bash -lc "cd server && HAYPET_DISABLE_MCP=1 BOOTSTRAP_ADMIN_EMAIL='$ADMIN_EMAIL' BOOTSTRAP_ADMIN_PASSWORD='$ADMIN_PASSWORD' DATA_DIR='$BACKEND_TMP/data' DATABASE_URL='sqlite:///$BACKEND_TMP/haypet.db' CORS_ORIGINS='[\"http://127.0.0.1:${PORT_A}\",\"http://127.0.0.1:${PORT_B}\",\"http://localhost:${PORT_A}\",\"http://localhost:${PORT_B}\",\"http://127.0.0.1:${VUE_PORT}\"]' '$SERVER_PYTHON' -m uvicorn src.main:app --host 127.0.0.1 --port '$API_PORT' >/tmp/haypet-api-${API_PORT}.log 2>&1" &
  SERVER_PIDS+=("$!")
  wait_for_http "http://127.0.0.1:${API_PORT}/healthz"

  run_step "Start Vue Web client" \
    bash -lc "cd frontend && VITE_API_BASE_URL='http://127.0.0.1:${API_PORT}/api/v1' npm run dev -- --host 127.0.0.1 --port '$VUE_PORT' >/tmp/haypet-vue-${VUE_PORT}.log 2>&1" &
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
