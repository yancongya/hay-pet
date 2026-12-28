#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
API_PORT="${HAYPET_USER_TAG_API_PORT:-18083}"
SERVER_PYTHON="${HAYPET_SERVER_PYTHON:-}"
if [[ -z "$SERVER_PYTHON" ]]; then
  if [[ -x "$ROOT_DIR/server/.venv/bin/python" ]]; then
    SERVER_PYTHON="$ROOT_DIR/server/.venv/bin/python"
  elif [[ -x "$ROOT_DIR/.venv/bin/python" ]]; then
    SERVER_PYTHON="$ROOT_DIR/.venv/bin/python"
  else
    SERVER_PYTHON="python3"
  fi
fi
if ! "$SERVER_PYTHON" -c 'import uvicorn' >/dev/null 2>&1; then
  echo "[user-tags-smoke] Backend Python or uvicorn unavailable: $SERVER_PYTHON" >&2
  exit 1
fi
TMP_DIR="$(mktemp -d)"
SERVER_PID=""
RUN_ID="$(date +%s)-$$"

cleanup() {
  if [[ -n "$SERVER_PID" ]]; then
    kill "$SERVER_PID" >/dev/null 2>&1 || true
    wait "$SERVER_PID" >/dev/null 2>&1 || true
  fi
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

wait_for_http() {
  local url="$1"
  for _ in $(seq 1 60); do
    if curl -fsS "$url" >/dev/null 2>&1; then return 0; fi
    if [[ -n "$SERVER_PID" ]] && ! kill -0 "$SERVER_PID" 2>/dev/null; then
      echo "[user-tags-smoke] Temporary backend process exited before becoming healthy." >&2
      return 1
    fi
    sleep 0.5
  done
  echo "[user-tags-smoke] Timed out waiting for $url" >&2
  return 1
}

json_value() {
  node -e "const fs=require('fs');const v=JSON.parse(fs.readFileSync(process.argv[1],'utf8'));process.stdout.write(String(v[process.argv[2]]));" "$1" "$2"
}

echo "[user-tags-smoke] Starting temporary backend on ${API_PORT}"
(
  cd "$ROOT_DIR/server"
  HAYPET_DISABLE_MCP=1 BOOTSTRAP_ADMIN_EMAIL=tags-admin@example.test BOOTSTRAP_ADMIN_PASSWORD=test123456 DATA_DIR="$TMP_DIR/data" \
  DATABASE_URL="sqlite:///$TMP_DIR/haypet.db" \
  exec "$SERVER_PYTHON" -m uvicorn src.main:app --host 127.0.0.1 --port "$API_PORT" \
    >"$TMP_DIR/server.log" 2>&1
) &
SERVER_PID="$!"
wait_for_http "http://127.0.0.1:${API_PORT}/healthz"

API_BASE="http://127.0.0.1:${API_PORT}/api/v1"
OWNER="$TMP_DIR/owner.json"
OTHER="$TMP_DIR/other.json"

curl -fsS "$API_BASE/auth/register" -H 'Content-Type: application/json' \
  -d "{\"username\":\"tagsync-$RUN_ID\",\"email\":\"tagsync-$RUN_ID@example.com\",\"password\":\"test123456\"}" >"$OWNER"
curl -fsS "$API_BASE/auth/register" -H 'Content-Type: application/json' \
  -d "{\"username\":\"tagother-$RUN_ID\",\"email\":\"tagother-$RUN_ID@example.com\",\"password\":\"test123456\"}" >"$OTHER"
TOKEN="$(json_value "$OWNER" access_token)"
OTHER_TOKEN="$(json_value "$OTHER" access_token)"

WEB_TAG="$TMP_DIR/web-tag.json"
curl -fsS "$API_BASE/tags" -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' \
  -d '{"scope":"photo","name":"Web 创建","icon":"Image","color":"#F59E0B","sort":10}' >"$WEB_TAG"
WEB_TAG_ID="$(json_value "$WEB_TAG" id)"

echo "[user-tags-smoke] Flutter reads and updates the Web-created tag"
(
  cd "$ROOT_DIR/flutter"
  HAYPET_USER_TAG_API_BASE="$API_BASE" \
  HAYPET_USER_TAG_TOKEN="$TOKEN" \
  HAYPET_USER_TAG_WEB_TAG_ID="$WEB_TAG_ID" \
  bash "$ROOT_DIR/scripts/run-flutter-test.sh" test/user_tag_real_account_smoke_test.dart
)

SYNC_TAG_ID="11111111-2222-4333-8444-555555555555"
UPDATED_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
curl -fsS "$API_BASE/sync/push" -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' \
  -d "{\"changes\":[{\"entity_type\":\"user_tag\",\"entity_id\":\"$SYNC_TAG_ID\",\"action\":\"create\",\"device_id\":\"flutter-smoke\",\"updated_at\":\"$UPDATED_AT\",\"data\":{\"id\":\"$SYNC_TAG_ID\",\"scope\":\"online_lesson\",\"name\":\"离线推送\",\"icon\":\"Music\",\"color\":\"#A855F7\",\"sort\":30,\"enabled\":true}}]}" \
  >"$TMP_DIR/push.json"

curl -fsS "$API_BASE/tags?include_deleted=true" -H "Authorization: Bearer $TOKEN" >"$TMP_DIR/tags.json"
curl -fsS "$API_BASE/tags" -H "Authorization: Bearer $OTHER_TOKEN" >"$TMP_DIR/other-tags.json"

node - "$TMP_DIR/tags.json" "$TMP_DIR/other-tags.json" "$WEB_TAG_ID" "$SYNC_TAG_ID" <<'NODE'
const fs = require('fs');
const tags = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const other = JSON.parse(fs.readFileSync(process.argv[3], 'utf8'));
const webTagId = process.argv[4];
const syncTagId = process.argv[5];
const webTag = tags.find((tag) => tag.id === webTagId);
if (!webTag || webTag.name !== 'Flutter 已修改' || webTag.color !== '#22C55E') {
  throw new Error('Flutter update was not persisted for the Web-created tag');
}
if (!tags.some((tag) => tag.name === 'Flutter 创建' && tag.scope === 'event')) {
  throw new Error('Flutter-created event tag is missing');
}
if (!tags.some((tag) => tag.id === syncTagId && tag.name === '离线推送')) {
  throw new Error('sync push did not project the tag into the business table');
}
if (other.length !== 0) throw new Error('Account isolation failed');
NODE

echo "[user-tags-smoke] Completed successfully."
