# HeyPet Script Catalog

Run commands from the repository root unless noted. Development and acceptance
use real backend accounts; demo output is only a visual fallback.
See [governance](../docs/repository-governance.md) for ownership and evidence rules.
Select focused checks and rebuild only as required by
[Build and Cleanup](../docs/development-standards.md#build-and-cleanup).

## Unified QA

```bash
python scripts/test-full.py --profile quick
python scripts/test-full.py --profile full --plan
python scripts/test-full.py --profile full --backend-image heypet-local-qa:local --linux-image heypet-flutter-linux-qa:3.44.4
python scripts/test-full.py --profile acceptance --apk /path/to/signed.apk --playwright-module /path/to/playwright-core/index.mjs
python scripts/test-full.py --profile release --plan
```

Use repeated `--scope` to focus checks. On Windows, provide `--backend-image` with a local HeyPet Docker runtime built from the existing Dockerfile; the complete backend tests run there with current read-only source/tests, isolated temp data, no network. The secure Linux inventory and symlink behavior is not falsely emulated. Full on Windows can re-run the six exact
symlink privilege failures in an explicitly supplied local Flutter Linux image
(`--linux-image`); no other failures are waived. Acceptance runs an isolated
two-container Web instance test and a local DAV/S3rver + independent SigV4 round trip; Android only when a verified signed APK is
provided. On a fresh workstation, add `--prepare-runtime` to an acceptance or release run to provision pinned dependencies into the standard ignored runtime directory. The underlying equivalent one-time setup is:

```bash
python -m pip install --target output/qa-runtime/python WsgiDAV==4.3.3 cheroot==10.0.1 botocore==1.40.76
npm install --prefix output/qa-runtime/browser playwright-core@1.58.0
npm install --prefix output/qa-runtime/s3 s3rver@3.7.1
```

The runner discovers those paths; use `--playwright-module`, `--python-runtime`
or `--s3-module` for explicit alternative runtimes. S3rver tests transport,
not production AWS credential enforcement. `--prepare-minio` builds the pinned official MinIO source for Linux QA when absent and reuses a verified manifest and hash; the actual MinIO auth and V2 roundtrip gate stays separate. On Windows `--cross-client --linux-image LOCAL_FLUTTER_IMAGE` runs the existing POSIX journey in an isolated Docker source snapshot. Add `--cross-client` for the existing POSIX cross-client journey.
Release reports missing physical ARM64 and iOS execution as blocked. It does not
build/upload or authorize publication. Screenshots always require actual review.
`scripts/qa/` is the internal implementation; do not add separate test entrypoints.
Each run gets a fresh output directory and a `qa-report.json`. No real user DB,
existing emulator or authenticated browser is used.

## Canonical Entries

| Entry | Owner / purpose | Platform | Data mode | Evidence |
| --- | --- | --- | --- | --- |
| `test-full.py` | **Single QA entry**, quick/full/acceptance/release, scope selection, source and per-step evidence | Python 3 / Windows/macOS/Linux | Isolated only | Actual results, explicit blockers, never publishes |
| `smoke-sync-e2e.sh` | Cross-client regression orchestration | macOS/Linux | Disposable SQLite + real API accounts | Contract, required MCP SDK/SSE, optional Native HTTP and browser/sync |
| `run-flutter-test.sh` | Flutter test runner; rejects test/native-asset/disk-full false success | macOS/Linux | Fixtures or explicit test-account env | Test coverage only |
| `run-flutter-test.ps1` | Native Windows counterpart; same failure/exit contract | Windows | Fixtures or explicit test-account env | Test coverage only |
| `test-sync-edge-cases.sh` | Sync service focused regression | macOS/Linux | Isolated tests | Sync contracts |
| `plan-release.py --base BASE --target TARGET` | Read-only Git release routing, or `--worktree` local audit; never publishes | Python 3 / Git | None | Conservative route proposal only; matching signed base, compatibility and staging still required |
| `build-android-release.ps1` | One-command signed Android direct candidate with verified Shorebird setup, real HTTPS API and fixed GitHub Releases defaults, **no upload**; `-PlanOnly` previews inputs | Windows / Shorebird | No user records | APK signer/manifest verification; never publishes |
| `backup-android-signing.ps1` | One-time protected Android signing recovery; optional automatic random password + separated DPAPI secret | Windows | Local keys only | Certificate/restore validation; never publishes |
| `check-native-config.py` | Native plugin/permission declarations | Python 3 platforms | None | Static only |
| `audit-record-history.py` | Backend historical record classification; [contract](../docs/record-history-audit.md) | Python + server dependencies | Explicit user IDs in an authorized standalone SQLite copy; read-only | Bounded classification, not restoration or UI acceptance |
| `test-native.sh <device-id>` | Flutter integration test | Android on macOS/Linux; iOS on macOS only | Current integration fixture | Only executed native interactions |
| `flutter-dev.ps1 -RealData` | Windows live preview and optional checks | Windows / Flutter SDK | Real; `-Demo` explicit | Manual preview, not automated acceptance |

```bash
# Canonical checks plus Native Drift / real-account HTTP, no app/browser build
HAYPET_RUN_NATIVE_RECORD_SMOKE=1 bash scripts/smoke-sync-e2e.sh

# All existing contracts plus authenticated Vue / dual Flutter Web journey
HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 bash scripts/smoke-sync-e2e.sh

# Generic suites
(cd server && .venv/bin/python -m pytest tests -q)
npm --prefix frontend run typecheck
npm --prefix frontend run test:run
npm --prefix frontend run build
(cd flutter && flutter analyze)
bash scripts/run-flutter-test.sh
python3 -m unittest discover -s scripts/tests -v
node --test scripts/tests/*.test.mjs
git diff --check
```

`HAYPET_RUN_NATIVE_RECORD_SMOKE=1` adds the Native Drift / real-account HTTP
group to the existing canonical checks. With `HAYPET_RUN_WEB_SMOKE` and
`HAYPET_RUN_AUTH_JOURNEY` unset or `0`, it does not build an app, invalidate Web
entrypoints, request npm/Playwright, or start Flutter Web/Vue/browser clients.
It still runs the canonical contract, MCP, Flutter test and analysis groups;
it is not a test filter or a separate runner.

`HAYPET_RUN_AUTH_JOURNEY=1` continues to include the same Native HTTP group
before the Vue/browser journey. Enabling both Native and authenticated modes
starts the shared isolated backend once and runs that HTTP group once. Browser
builds remain controlled only by the Web/authenticated flags.

Both modes serially run
`flutter/test/record_sync_real_account_smoke_test.dart` and
`flutter/test/photo_sync_real_account_smoke_test.dart`, followed by
`flutter/test/settings_sync_real_account_smoke_test.dart` and
`flutter/test/catalog_sync_real_account_smoke_test.dart`, plus
`flutter/test/media_upload_real_account_smoke_test.dart`, against the same owned
temporary backend. Both use the existing API-port preflight and EXIT/INT/TERM
cleanup for owned processes, disposable SQLite, uploads and temporary logs;
they never reuse or stop a developer backend.
The required backend contract group includes `test_pet_deletion_evidence.py`:
bounded same-account deletion-proof lookup, foreign/ambiguous history rejection,
and unchanged pull cursors. These API checks do not prove native conflict
recovery or its UI, which remain separate acceptance work.
The catalog real-account case queries that endpoint through both authenticated
Dart clients before the parent tombstone page, checks unchanged pending data
and pull responses, and verifies a separate account receives no proof.
The record/photo cases verify the actual Dart outbox, business-table projection, REST readback and
two independent file-backed Drift clients for each authenticated account.
Photo coverage uploads real JPEG/WebM/WAV bytes, reopens files, checks account
denial and retries a lost response after another session edits or deletes the
row. Business timestamp comparisons retain microseconds. Evidence is saved as
`native-record-sync.json` and `native-photo-sync.json` under
`HAYPET_UI_AUDIT_DIR`; native device execution, offline binary storage and
offline UI/account switching are not implied.
Outside that runner, these tests skip unless `HAYPET_NATIVE_RECORD_API_BASE`
points to an explicitly isolated backend. Do not use a personal/production DB.

The settings case additionally records `native-settings-sync.json`: native
settings/outbox commit, file reopen, same-user two-client push/pull, pending
and stale-response protection, fast-clock correction and control-account
isolation. Native settings require the server's `effective_updated_at` receipt;
v2 additionally requires `settings_revision` and `settings_fields`; older
servers leave v2 requests pending for upgrade. These native tests use
`HAYPET_NATIVE_RECORD_API_BASE` and the runner's evidence directory.

The media transfer case records `media-upload-retry.json`: large-file session
creation/chunk/completion responses deliberately lost after real server commit,
fresh-repository retry, exact downloaded bytes, processed-image input/output
hashes, another authenticated login and foreign/deleted-pet denial. It exercises
Dart HTTP code, not a picker UI, local offline file queue or physical device.
The focused adapter tests are `api_photo_repository_test.dart` and
`media_upload_retry_test.dart`; these do not require an app build.
The same file's storage case records `storage-accounting.json`: actual WAV
file lengths, duplicate-reference deduplication, retained deleted-pet files,
two login sessions and control-account isolation. It is a real HTTP/account
check, not a Web/Flutter visual check or permission to delete orphan media.
Focused storage regressions use `storage_stats_test.dart`,
`storage_stats_provider_test.dart`, `storage_management_screen_test.dart` and
`native_storage_measurement_test.dart`; the canonical runner includes them.
The same real-account file now also records `native-media-index.json`: actual
account-scoped files/index and task keys survive reopening before/after lost
responses; canonical uploads remain readable locally and another account is
denied. That case proves the durable media-store prerequisite, not native UI.
Focused entries are `native_media_store_test.dart`,
`native_media_migration_test.dart` and `media_access_local_test.dart`; app builds
are not needed for these native file/SQLite/adapter tests.
The canonical private media group also includes `media_use_test.dart` and
`native_media_lifecycle_test.dart`.

`native-media-outbox.json` covers actual offline photo/record/lesson producers,
pending-pet and audio dependencies, file reopen, committed media/business reply
loss, exact retry without repeating binary transfer, and same-user second-login
field/byte readback. The photo test also checks staged input before HTTP.
Focused entries are `native_media_sync_test.dart`, `native_media_producer_test.dart`,
`native_media_record_update_test.dart`, `sync_media_prerequisite_test.dart` and
`sync_media_status_test.dart`; restoration entries also cover local-media plans.
These use the existing runner and do not require an app build. A completed push
cycle can still contain deferred/rejected rows; settings UI must show the pending
state. Native picker/background/physical-device and full UI acceptance stay separate.

The authenticated browser journey separately records `settings-journey.json`:
all eleven settings leaves through Web and Flutter Web controls, same-user API
readback, reconnect merging, refresh/relogin and actual theme pixels. Every
leaf uses a non-default value for refresh and same-document logout/login;
fresh-client login is recorded separately. Final API values are compared
field-by-field, not inferred from revision counts. The small
`settings-journey-values.mjs` helper and `scripts/tests/settings-journey-values.test.mjs`
guard these fixtures and value assertions without pretending to execute UI. The page
audit changes themes through settings UI and verifies the selected option and
rendered chrome after each reload/viewport. Neither path proves native device UI.

The catalog case records `native-catalog-sync.json`: pet/user-tag stable-ID
create, update and delete with committed-server response loss, file reopen,
exact retry after remote edit/delete, offline create/edit coalescing and a
second authenticated file client's pull. Offline create/delete emits a tombstone
that an empty second client must consume. It also verifies control-account
isolation. This does not prove native forms, every profile field or device UI.
It also exercises REST/sync parent deletion with four pending accepted child
requests and a record attachment: reopen the source queue, acknowledge exact
retries without new logs, reject fresh writes, then replay child-before-parent
tombstones into two file clients and reopen them. This is not unsent-child
conflict resolution or local native deletion UI acceptance.

The native-deletion case additionally caches the full tree, creates an offline
child through the repository, and deletes locally. A later API edit rejects
the exact deletion and must restore the tree/original outbox after reopen.
A new explicit deletion then exercises accepted-response loss, exact retry
and second-file tombstone replay. It is native Drift/API evidence, not native
screen or OS-kill acceptance. The canonical regression also runs the recovery,
child-guard and push-refresh suites; scope and failures are recorded in
`docs/verification/2026-11-05-native-pet-deletion.md`.

The pet-dependency suite checks separate parent/child push batches, selected
child prerequisites, rejected/missing receipts and changes made while the
parent response is in flight. Its real-account case is part of the same native
catalog smoke: offline pet/record creation, coalesced parent update, file
reopen, selected-child retry and automatic prerequisite submission during
foreground creation. It reuses the account, API and Drift harness above.

The browser journey then uses actual Flutter Web album/audio file pickers,
checks Vue image decoding and audio catalog updates without reloading, plays
the selected audio in Vue, and verifies the resulting event in Flutter without
reloading. `form-journey.json` records IDs and readbacks;
`journey-summary.json` is the complete successful-run summary. Partial artifacts
from a failed run do not prove full acceptance. Screenshot sweeps are first-
viewport checks, not full-page visual or Android/iOS media acceptance.
The profile journey also changes/restores the pet name through an independent
login's API request and observes the Web heading update without document reload.
That catalog case proves realtime consumption, not a pet-name form edit.
`pet-deletion-journey.json` adds Web's actual cancel/confirm deletion dialog,
Flutter Web's active-pet realtime removal, unaffected sibling readback and
post-reload checks, using an API-seeded disposable pet and uploaded media.

The canonical runner includes v2-v9 timestamp migration/crash tests,
account-scoped database/queue/settings tests,
pending-safe pet/tag/photo refresh, guarded pull cursors, push receipt validation
and pet/tag create-edit-delete backend contracts. These controlled regressions
remain separate from its optional same-account browser journey.

Backend dependency setup is `make -C server setup`; `make -C server dev` starts
FastAPI. macOS/Linux Flutter live preview is documented in
[Flutter README](../flutter/README.md), not in a Windows launcher.

On Windows, run `pwsh -File scripts/run-flutter-test.ps1 --no-pub --reporter expanded` for the equivalent Flutter suite guard. For URL-valued Dart defines, pass the flag and value separately (for example, `--dart-define "HAYPET_API_BASE_URL=http://10.0.2.2:18081/api/v1"`) because PowerShell native `-File` argument binding can split a colon inside an equals-form option. The full real-account Bash orchestration remains macOS/Linux; the Windows wrapper does not imply full cross-client E2E coverage.

## Helpers

| File | Owner / relationship | Platform | Data mode | Evidence |
| --- | --- | --- | --- | --- |
| `smoke-pet-config-sync.sh` | Isolated configuration smoke, called by full regression | macOS/Linux | Ephemeral real account | API + Flutter repository |
| `smoke-user-tags-sync.sh` | Isolated account tag smoke, called by full regression | macOS/Linux | Ephemeral real account | API + Flutter repository |
| `smoke-mcp-session.py` | MCP session/auth smoke, required by full regression | macOS/Linux + server Python | Owned temporary SQLite, API-registered accounts/PATs | Real SDK/SSE isolation and HTTP/tool rejection; not UI/native |
| `smoke-authenticated-sync-journey.mjs` | Browser workflow, called by full regression | Node + Playwright browser | Same real account on Vue/Flutter | UI record edits/uploads, admin reset of a run-created account and dual-client relogin; API writes are not form writes |
| `smoke-flutter-web-preview.mjs` | Fresh build boot smoke | Node + Playwright browser | Explicit real/demo build | Flutter view startup only |
| `audit-web-pages.mjs` | Imported helper for page screenshots and layout checks | Node + Playwright browser | Authenticated journey | Render/layout only; screenshots need review |
| `flutter-launch.ps1` | Delegates to Windows live preview | Windows | Real by default | Launcher only |
| `flutter-stop.ps1` | Stops listener on selected port; inspect ownership before use | Windows | None | No acceptance |
| `scaffold-flutter-feature.ps1` | Optional feature contract and file skeleton | PowerShell | None | Scaffold only |
| `setup-reference.sh` | Initialize reference submodules | macOS/Linux | Git checkout | Reference setup only |
| `setup-reference.ps1` | Same reference setup for PowerShell | PowerShell + Git | Git checkout | Reference setup only |
| `tests/test_flutter_test_runner.py` | Runner exit/error behavior | Python 3 + Bash | Fake executable | Script regression |
| `tests/test_repository_governance.py` | Catalog, doc links, archive/requirement traceability, Docker entry and smoke ownership | Python 3 | Repository files | Static governance regression |
| `tests/test_smoke_cleanup.py` | Native/browser mode routing and smoke cleanup | Python 3 + Bash; curl for legacy HTTP cases | `CanonicalSmokeModeTest`: command/socket doubles, no SDK or services; other cases use temporary HTTP stubs | Mode selection, one shared backend/HTTP group, port rejection and exit cleanup; reusable build preserved |
| `tests/test_record_history_audit_cli.py` | Standalone audit import/output/immutability boundaries | Python + server dependencies | Disposable legacy SQLite copies | Offline CLI regression only |

## Compatibility and Legacy

| Entry | Purpose / replacement | Platform | Data mode | Evidence |
| --- | --- | --- | --- | --- |
| `../start.ps1` | Convenience launcher; delegates Flutter to live launcher | Windows | Local runtime | Startup only |
| `flutter-static-web.ps1` | Build/serve helper; use live launcher for editing | Windows | Existing build flags | Not current-code proof without rebuild |
| `serve_flutter_web.ps1`, `serve_flutter_web.bat` | Serve existing build; use live launcher for editing | Windows | Existing build | Not current-code proof |

Do not add business logic to legacy entries. Keep their purpose distinct from
the full regression orchestrator, which creates a **fresh** release build only
when a Web/authenticated browser mode is enabled and may use a static server
for that build's browser checks. Native HTTP mode alone does not build an app.
The browser suite targets Flutter's JavaScript build and disables the optional
Wasm dry run with `--no-wasm-dry-run`; it does not verify Wasm compilation or
runtime behavior.

Other source-owned tools:
- `frontend/scripts/check-imports.cjs`, `check-api-calls.mjs`: Node static
  checks exposed via `npm --prefix frontend run check`; no real-account/UI proof.
- `server/test_mcp_full.py`, `test_mcp_sse.py`: historical manual MCP probes
  against port 8080, with account/PAT creation side effects. Not collected by
  the canonical `server/tests` suite and not full regression evidence.

## MCP SDK/SSE Smoke

The canonical run always checks MCP dependencies and runs `smoke-mcp-session.py`
before Flutter/browser work. Missing dependencies, an occupied port, startup
failure, timeout, or an unexpected response fails the run; there is no optional
MCP skip. The helper forces `HAYPET_DISABLE_MCP=0` in its own backend, even if the
parent environment sets it to `1`. The shared Native HTTP/browser backend also
enables MCP.
Install the pinned server requirements first (`mcp==1.6.0`).

```bash
# Dependency preflight only, no backend or accounts
server/.venv/bin/python scripts/smoke-mcp-session.py --check-dependencies

# Focused real smoke only; does not invoke Flutter or the canonical suite
server/.venv/bin/python scripts/smoke-mcp-session.py --port 18285 \
  --output-dir output/playwright/mcp-session-18285
```

The helper owns and closes its backend, reserved loopback socket, temporary
database, uploads and temporary log. It cannot attach to a development server.
Run-created passwords/JWTs/PATs remain transient; no managed vault credentials
or real development accounts are used. Bootstrap output can contain a password,
so the backend log is temporary and never copied into evidence.

Coverage uses `mcp.client.sse.sse_client` and `ClientSession`, with API-created
data checked against exact `list_pets` IDs, names, types and species. A control
account remains connected while each new target account undergoes self password
change, admin password reset, disable, or PAT revocation. Each case checks:

- Valid target/control PATs see only their own API-persisted data.
- The existing target session gets HTTP 401/403 or an explicit auth tool error.
- A second, already-open target SSE session still gets an auth tool error when
  its SDK POST uses the live control account PAT. HTTP 202 plus `isError` verifies
  tool-time revalidation of the original SSE identity, not just HTTP middleware.
- A new SDK/SSE connection with the invalidated PAT gets HTTP 401/403.
- The control account remains usable; password changes also reject the old JWT
  and allow relogin with the new password for the same user ID.

SDK 1.6.0 swallows HTTP errors in `post_writer`. The helper attaches a passive
HTTPX response hook via the SSE module's local HTTP client reference. It observes
the real SDK-generated `tools/call` response without replacing the transport,
hand-writing JSON-RPC, parsing SSE itself, or modifying the backend. On a captured
401/403 it cancels the pending SDK call only for cleanup. **A timeout, generic
tool error, or closed stream alone never counts as successful denial.**

`mcp-session.json` is written on success or failure under `--output-dir`,
`HAYPET_UI_AUDIT_DIR`, or a unique `output/playwright/mcp-<run-id>/` directory.
It retains command/time, SDK version, origin, account/entity IDs, concrete
HTTP/tool outcomes, cleanup and unverified scopes, never headers, token values,
session URLs, arbitrary response bodies or backend logs. Dependency-only mode
prints its result without writing an evidence file. This supplements the deeper
context tests in `server/tests/test_mcp_auth_security.py`; neither proves browser,
Flutter, native-device, production, or the unexecuted remainder of canonical.

## Runtime and Artifacts

The full regression uses ports 18080 (API), 18082/18083 (focused API smokes),
18085 (required MCP smoke, override with `HAYPET_MCP_API_PORT`),
5177 (Vue), 5190/5191 (Flutter). Override with the `HAYPET_*_PORT` variables
declared at each script's top when occupied. Port preflight rejects existing
listeners; it does not reuse a stale preview. Do not stop another task's process.
The orchestrator should own its disposable services and clean only those up.
Native HTTP mode adds only the API port to the always-checked focused API/MCP
ports. Flutter Web ports are checked only for Web/authenticated modes, and the
Vue port only for authenticated mode. Enabling both Native and authenticated
modes checks their shared API port once; occupied or duplicate selected ports
fail before the smoke services start.

The canonical mode/cleanup regression can run without SDKs, network listeners
or services (other cleanup tests in that file use temporary HTTP servers):

```bash
python3 -m unittest scripts.tests.test_smoke_cleanup.CanonicalSmokeModeTest -v
```

Browser screenshots and JSON: `output/playwright/<run-id>/`.
Use `HAYPET_UI_AUDIT_DIR` to select that ignored output folder.
Record command/date, backend origin, account class/user ID, viewport/theme,
asserted actions, and failures. Never store passwords or tokens in evidence.
Full journey output distinguishes API seeding, browser API operations, form
interactions, rendering, AI `real_local`, and native execution.
`form-journey.json` persists completed form actions independently of later page
audits. Page results separate ordinary route renders from non-admin permission
redirects; these screenshots cover the first viewport, not every scroll region.

`.playwright-cli/` and `.omo/run-continuation/` are transient local state.
Do not use historical screenshots or empty success messages as current evidence.

The browser build invalidates only generated `web_entrypoint.stamp` files.
Flutter 3.41's cached entrypoint can otherwise omit a newly installed web plugin
even after a successful Dart rebuild. The fixture in `scripts/fixtures/` contains
locally generated video bytes, not user media; its provenance and regeneration
command are in that directory's README. No FFmpeg runtime dependency is added
to the browser journey.


### 统一宠物预设源

`server/src/defaults/pet_config.json` 是内置目录唯一手工维护源；编辑后从仓库根运行 `python scripts/generate-pet-config.py`，更新 Flutter Dart 和 Vue JSON 两份生成的公开离线快照。`python scripts/generate-pet-config.py --check` 及 `python -m unittest discover -s scripts/tests -p test_pet_catalog_generation.py` 验证一致性和引用。已保存系统配置不因生成文件修改而自动覆盖；Web 管理员先预览目录升级，再确认新快照。

### Windows Android 热重载

`pwsh -File scripts/flutter-dev.ps1 -Mode android -DeviceId DEVICE -Check` 只读识别授权设备和 DEV 安装状态；去掉 `-Check` 初次启动 debug 版，使用 r/R；已有调试实例还存活时加 `-Attach` 重新连接；代理加 `-Machine` 使用 Flutter daemon 标准 `app.restart`，必须核对实际 appId 和响应。仅 HeyPet DEV 允许此开发入口安装/附着，正式候选按签名发布脚本单独验收。
### Opt-in DEV navigation without installation

`python scripts/test-full.py --profile quick --scope dev --dev-serial DEVICE --dev-empty --plan` is a no-device plan. With explicit physical-device permission and the already foreground DEV Home, omit `--plan`. To exercise period navigation on a populated, isolated offline fixture, use `--dev-fixture-name QAName` instead of `--dev-empty`. The runner fails closed if the foreground app/process or fixture changes, uses only allowlisted navigation taps, and records verified XML/screenshots for eight (empty) or ten (populated) states. It performs no APK installation, app launch, restart, data entry or record/account mutation action. It is excluded from automatic scopes. Review screenshots manually; this does not replace formal signed APK acceptance.

#### Android DEV 保存即热重载

已安装 DEV 关联调试会话时：

```powershell
pwsh -File scripts/flutter-dev.ps1 -Mode android -DeviceId DEVICE -Attach -AutoReload
```

内部 `flutter_auto_reload.py` 以 Flutter machine 协议等待 app.started，监听 Dart 保存并串行热重载。仅对已连接且在前台的 DEV，不安装/启动/自动重启。修改结构/原生/依赖时暂停并告知。可以手动 r/R/d；批量编辑时利用 `output/qa-runtime/flutter-auto-reload.pause` 暂停。运行证据以实际 machine 响应及关键真实交互为准。
