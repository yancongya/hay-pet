#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
API_PORT="${HAYPET_PET_CONFIG_API_PORT:-18082}"
SERVER_PYTHON="${HAYPET_SERVER_PYTHON:-}"
ADMIN_EMAIL="petconfig-admin@example.com"
ADMIN_PASSWORD="test123456"

cd "$ROOT_DIR"

if [[ -z "$SERVER_PYTHON" ]]; then
  if [[ -x "$ROOT_DIR/server/.venv/bin/python" ]]; then
    SERVER_PYTHON="$ROOT_DIR/server/.venv/bin/python"
  elif [[ -x "$ROOT_DIR/.venv/bin/python" ]]; then
    SERVER_PYTHON="$ROOT_DIR/.venv/bin/python"
  else
    SERVER_PYTHON="python3"
  fi
fi

TMP_DIR="$(mktemp -d)"
SERVER_PID=""

cleanup() {
  if [[ -n "$SERVER_PID" ]]; then
    kill "$SERVER_PID" >/dev/null 2>&1 || true
    wait "$SERVER_PID" >/dev/null 2>&1 || true
  fi
  rm -rf "$TMP_DIR" >/dev/null 2>&1 || true
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

wait_for_http() {
  local url="$1"
  for _ in $(seq 1 60); do
    if curl -fsS "$url" >/dev/null 2>&1; then
      return 0
    fi
    sleep 0.5
  done
  echo "[pet-config-smoke] Timed out waiting for $url" >&2
  return 1
}

if curl -fsS "http://127.0.0.1:${API_PORT}/healthz" >/dev/null 2>&1; then
  echo "[pet-config-smoke] Port ${API_PORT} is already in use; choose HAYPET_PET_CONFIG_API_PORT." >&2
  exit 1
fi

echo "[pet-config-smoke] Starting temporary FastAPI backend on ${API_PORT}"
(
  cd "$ROOT_DIR/server"
  exec env HAYPET_DISABLE_MCP=1 \
  BOOTSTRAP_ADMIN_EMAIL="$ADMIN_EMAIL" \
  BOOTSTRAP_ADMIN_PASSWORD="$ADMIN_PASSWORD" \
  DATA_DIR="$TMP_DIR/data" \
  DATABASE_URL="sqlite:///$TMP_DIR/haypet.db" \
  "$SERVER_PYTHON" -m uvicorn src.main:app --host 127.0.0.1 --port "$API_PORT" \
    >"$TMP_DIR/server.log" 2>&1
) &
SERVER_PID="$!"

wait_for_http "http://127.0.0.1:${API_PORT}/healthz"

API_BASE="http://127.0.0.1:${API_PORT}/api/v1"
ADMIN_PAYLOAD="$TMP_DIR/admin.json"
CURRENT_CONFIG="$TMP_DIR/current-config.json"
UPDATED_BODY="$TMP_DIR/update-body.json"
UPDATED_CONFIG="$TMP_DIR/updated-config.json"

echo "[pet-config-smoke] Logging in bootstrap admin account"
curl -fsS "$API_BASE/auth/login" \
  -H 'Content-Type: application/json' \
  -d "{\"username\":\"${ADMIN_EMAIL}\",\"password\":\"${ADMIN_PASSWORD}\"}" \
  >"$ADMIN_PAYLOAD"

TOKEN="$(node -e "const fs=require('fs'); const data=JSON.parse(fs.readFileSync(process.argv[1], 'utf8')); process.stdout.write(data.access_token);" "$ADMIN_PAYLOAD")"

echo "[pet-config-smoke] Reading default config"
curl -fsS "$API_BASE/pet-config" >"$CURRENT_CONFIG"

node - "$CURRENT_CONFIG" "$UPDATED_BODY" <<'NODE'
const fs = require('fs');
const input = process.argv[2];
const output = process.argv[3];
const config = JSON.parse(fs.readFileSync(input, 'utf8'));
config.types = (config.types || []).filter((item) => item.id !== 'tester');
config.breeds = (config.breeds || []).filter((item) => item.id !== 'tester_breed');
config.avatar_presets = (config.avatar_presets || []).filter((item) => item.id !== 'tester-avatar');
config.types.push({ id: 'tester', label: '测试宠物', icon: 'PawPrint', enabled: true });
config.breeds.push({
  id: 'tester_breed',
  type: 'tester',
  label: '配置联调品种',
  size: 'small',
  enabled: true,
  weight_ranges: { adult: { min: 10, max: 20, average: 15 } },
  monthly_expense: { min: 1, max: 2, average: 1.5 },
  common_events: ['checkup'],
  colors: ['green'],
});
config.avatar_presets.push({
  id: 'tester-avatar',
  name: '联调头像',
  asset: '/defaults/bird-avatar-green.svg',
});
fs.writeFileSync(output, JSON.stringify({ config }));
NODE

echo "[pet-config-smoke] Saving updated config as admin"
curl -fsS -X PUT "$API_BASE/pet-config" \
  -H 'Content-Type: application/json' \
  -H "Authorization: Bearer $TOKEN" \
  --data-binary "@$UPDATED_BODY" \
  >"$UPDATED_CONFIG"

VERSION="$(node -e "const fs=require('fs'); const data=JSON.parse(fs.readFileSync(process.argv[1], 'utf8')); process.stdout.write(String(data.version));" "$UPDATED_CONFIG")"

echo "[pet-config-smoke] Running Flutter real-account config pull smoke for version ${VERSION}"
(
  cd "$ROOT_DIR/flutter"
  HAYPET_PET_CONFIG_API_BASE="$API_BASE" \
  HAYPET_PET_CONFIG_TOKEN="$TOKEN" \
  HAYPET_PET_CONFIG_VERSION="$VERSION" \
  bash "$ROOT_DIR/scripts/run-flutter-test.sh" test/pet_config_real_account_smoke_test.dart
)

echo "[pet-config-smoke] Completed successfully."
