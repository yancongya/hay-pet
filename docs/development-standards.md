# HeyPet Development Standards

This document defines how Web, Flutter, and FastAPI work should be developed and accepted.

Codex agents should use the local `haypet-development` skill for HeyPet work. The skill mirrors this document at the execution-guidance layer so future coding tasks do not fall back to demo/mock-first habits.

Skills should be loaded as a router plus focused add-ons, not as a full stack of overlapping instructions. See `skills/README.md`.

## Default Data Path

Use real backend account data as the default path for development and verification.

The real path is:

1. FastAPI backend stores the data.
2. Web reads and writes through the API.
3. Flutter reads and writes through the API plus Drift cache/sync.
4. Verification checks the same account from Web and Flutter.

Mock/demo data is not an implementation acceptance path.

## Skill Loading

Use the smallest skill set that covers the task:

| Need | Skill |
| --- | --- |
| Entry/routing for Codex | local `haypet-development` |
| Repo/full-stack orientation | `skills/haypet-dev/SKILL.md` |
| Flutter implementation | `skills/haypet-flutter/SKILL.md` |
| BeeCount structure/reference | `skills/beecount-align/SKILL.md` |
| Config/taxonomy/tag/category sync | `skills/haypet-config-taxonomy/SKILL.md` |
| Web visual style | `skills/haypet-design/SKILL.md` |
| Web mobile responsiveness | `skills/haypet-mobile/SKILL.md` |
| Full-app acceptance, completion claims, and regression | `skills/haypet-check/SKILL.md` |

Do not load every HeyPet skill by default. The intent is to reduce repeated instruction text and keep the active guidance specific.

## Planning and Execution

GSD is no longer required for HeyPet work. Use the lightest workflow that fits:

- Small, well-scoped changes: implement and verify directly; no plan artifact required.
- Multi-step work: use a short plan with scope, steps and acceptance criteria.
  Use the host's plan facility when available; otherwise an ordinary checklist
  suffices. Do not install a plugin or simulate a mode/tool that is unavailable.
- Long-running execution: create a Goal only when the user explicitly requests
  one. Read any existing Goal first; never duplicate it or bypass a paused Goal.
  A new request about docs does not resume paused implementation work.
- Delegate only when authorized and independently scoped work makes it useful;
  a Goal does not require subagents. Give each agent a disjoint responsibility,
  integrate and verify its result, and close agents when no longer needed.

[PLAN.md](PLAN.md) is the sole persistent backlog, order and progress summary.
Read it when continuing planned work. Update steps as they finish and link to
feature contracts and dated verification evidence rather than copying them.
A runtime Goal tracks authorized execution, not a second product roadmap.
Preserve pending items and pause status during workflow migrations. Do not mark
a Goal complete while required work remains; report environment gaps separately.

Plans and Goals never imply permission to commit, push, publish, change DNS or
deploy. Use the scope authorized by the user for those actions. Do not run
archived GSD yolo/automatic phase-commit rules. The same real-account, field-level
and platform-specific acceptance gates apply with or without a planning tool.

### Parallel Work and Commit Batches

- The coordinating chat owns integration, `docs/PLAN.md`, shared contracts and
  Git staging/commits. Each delegated task gets an explicit non-overlapping file
  scope, baseline, acceptance target and test resource budget.
- Prefer isolated worktrees once a reviewed baseline exists. A worktree from
  HEAD does not include uncommitted fixes. Before that baseline, shared-checkout
  tasks remain read-only unless the coordinator assigns a disjoint write set.
- Run only one Flutter SDK test/build job at a time. Browser journeys use
  independent ports, databases and run-scoped real accounts.
- After explicit commit authorization, review and test each coherent batch,
  stage its exact paths/hunks, inspect the staged diff and commit. Preserve other
  edits and staging. Evidence describes the tested snapshot and scope; a passing
  working tree does not prove that a partial commit is self-contained.
- Integrate dependent batches before final cross-client acceptance. Close
  finished subagents; retry transient failures on the existing task without
  creating duplicate chats, Goals or competing plans.

## Account Modes

| Mode | Purpose | Can prove feature completion? |
| --- | --- | --- |
| Real account | Main development and acceptance path | Yes |
| Guest account | Fixed backend account with resettable sample data | Yes, for guest-scoped features |
| Visitor | Not logged in, local/empty fallback | No |
| Demo/mock | Explicitly labeled volatile sample sandbox (including record CRUD), never a real-account path | No |

Guest mode should be implemented as a real backend account, not `demo-token`.

## What Counts as a Real Account

A real account is any user that is authenticated and persisted by the target
FastAPI backend. It must exercise the real JWT, authorization, ownership, API,
database, audit, and sync paths. It does not have to be one repository-wide
shared username.

The following all count as real accounts:

| Account class | Example | Intended scope |
| --- | --- | --- |
| Personal local | `dev+<developer>@haypet.local` | Daily work against that developer's local database |
| Shared scenario | `sync@dev.haypet.local`, `guest@haypet.local` | Repeatable cross-client or guest acceptance in an isolated development environment |
| Ephemeral automation | `sync_<run-id>@haypet.local` | CI and disposable automated tests |
| Administrative | bootstrap admin or `admin@haypet.local` | Admin-only contracts and maintenance |

`demo-token`, `dev-mock-*`, in-memory mock users, and screenshot-only data are
not real accounts.

## Environment and Account Isolation

- Local development should use a local backend/database and a personal real
  account. Pulling repository updates must not replace local credentials or
  personal database state.
- Shared development environments should use named, resettable scenario
  accounts. Seed/reset behavior belongs in versioned scripts; credentials and
  database contents do not belong in Git.
- CI must create unique accounts and disposable databases per run. CI must not
  mutate a shared development account.
- Commit only `.env.example`-style templates. Keep `.env.local`, passwords,
  tokens, and environment-specific endpoints out of Git.
- Prefer idempotent API seed/bootstrap scripts so repeated setup does not create
  duplicate pets or records.
- Persistent account passwords, API keys and service credentials are managed
  through the existing NAS-backed `bwvault` and `bwvault-cli` Skill. Documents
  retain stable aliases only; never ask for an already-managed secret again.
  Disposable test accounts belong to isolated databases, not a separate vault.

Using one account everywhere is not a goal. Using the same account on both
clients is required only when the acceptance case claims Web/Flutter data
interoperability or cross-device synchronization.

## Feature Workflow

Before implementing a non-trivial feature:

1. Identify Web source files, backend API/model files, Flutter target files, and BeeCount references.
2. Write or update a feature contract under `docs/flutter/features/` or an equivalent docs path.
3. Define real account test data requirements.
4. Create or update real backend test data before judging UI behavior.
5. Implement backend API/model changes first when the feature crosses clients.
6. Wire Web and Flutter to the same backend contract.
7. Verify with the same real account across Web and Flutter.
8. Keep mock/demo paths visibly labeled and isolated as a session-local sandbox, never a real-account acceptance path.

## Real Account Test Data

Codex may create, modify, and reset development data in a real backend account when that is needed to verify a feature.

Account selection by environment:

| Account | Purpose |
| --- | --- |
| `dev+<developer>@haypet.local` | Preferred personal local development account |
| `dev@haypet.local` | Optional single-machine default or manually shared acceptance account |
| `sync@dev.haypet.local` | Resettable shared cross-client synchronization scenario |
| `guest@haypet.local` | Resettable guest/sample account |
| Unique run-scoped account | Automated tests and CI |
| `admin@haypet.local` or bootstrap admin | Admin-only config, member, backup, and maintenance checks |

When exact credentials are not already configured, create them through the local backend auth API or project seed scripts. Keep credentials local to the development environment and do not commit secrets.

Real test data may include:

- pets and pet profiles
- weights, expenses, events, check-in tasks
- photos, videos, audio lessons, and media metadata
- pet config/category/tag changes
- devices, members, sync cursors, backup targets
- report/yearly data enough to exercise visuals

Prefer API insertion over direct DB edits because it exercises validation, auth, ownership, audit logs, and sync side effects. Use direct DB edits only for focused migrations, corruption repair, or explicit maintenance tests.

## Cross-Client Runtime

For cross-client work, run Web and Flutter against the same backend and log into the same account.

Do not infer that two clients share an account merely because both use a
development username convention. Confirm the backend origin and authenticated
user ID on both clients. Tokens remain client-local and should not be copied
into the repository.

Recommended local layout:

| Surface | Default |
| --- | --- |
| Backend | FastAPI local server |
| Web | Vite dev server, commonly `http://127.0.0.1:5177` |
| Flutter Web preview | `http://localhost:5190` with `-RealData` |

Acceptance flow:

1. Start or verify the backend.
2. Seed or create the real-account scenario data.
3. Start Web and log into the target account.
4. Start Flutter with real data mode and log into the same account.
5. Perform the action on one client.
6. Refresh, sync, or wait for realtime update on the other client.
7. Confirm backend state and UI state match.

For sync work, use two logical devices:

- Web as device A.
- Flutter as device B.
- Confirm push/pull/realtime behavior and that self-originated changes are not duplicated.

## Verification Levels

Before claiming a page or feature complete, use `skills/haypet-check/SKILL.md`.
Create a field-level acceptance matrix that maps visible/editable fields to the
backend contract, Web source, Flutter source/cache, and create/edit/refresh/
relogin/cross-client behavior. This is required because successful API and unit
tests do not prove that the final UI uses the correct source or localization.

Minimum checks by change type:

| Change type | Required checks |
| --- | --- |
| Backend API/data contract | `pytest` contract test, auth/permission case, real account smoke when needed |
| Web UI/API integration | `npm run typecheck`, browser smoke against real backend data |
| Flutter feature | `dart format`, focused `flutter analyze`, Flutter preview or device smoke against real backend data |
| Cross-device/sync | backend sync contract test plus two-client Web/Flutter or Flutter/Flutter manual smoke |
| Media/import/export/backup | binary/file-path behavior, metadata persistence, account scoping |

`git diff --check` is required before every commit.

Report verification evidence as separate levels: implemented, automated,
real-account, cross-client, visual, and physical-device. Mark any level not
performed as unverified. Do not summarize lower-level checks as full feature
acceptance.

## Build and Cleanup

- Select test entries by change scope. For changes limited to documentation
  or acceptance scripts, prefer focused tests; do not trigger an app rebuild
  solely for those edits.
- For focused runtime rechecks, reuse an existing build only with verifiable
  source + flags matching evidence. Identify the artifact and its source
  (including uncommitted changes), assets, dependencies, plugins, build
  configuration, SDK, Dart defines and compiled-in backend origin. Rebuild the
  affected app only if any of these inputs changed or matching evidence is
  missing; never assume an old build matches.
- `scripts/smoke-sync-e2e.sh` currently builds once when browser checks are
  enabled. These rules govern test entry selection, not automatic incremental
  builds or reuse by that script.
- Do not edit the source or orchestration scripts of an acceptance run while
  it is in progress. Evidence applies only to its tested snapshot and scope.
- After the run finishes, stop only its services and remove its isolated test
  accounts/databases, temporary sensitive logs and regenerable run caches.
  Leave other runs untouched. Preserve maintained tests, necessary final
  evidence, reusable builds and user data; do not clean dependency installs or
  global SDK caches by default.

## Mock Data Rules

- Screens must not create private mock timelines or private seeded stores.
- Mock imports are allowed only behind explicit demo/visual mode.
- Any fallback from API to mock data must be visible in the UI state or documented as technical debt.
- New features must not add business behavior that only exists in mock mode.

## BeeCount Alignment

Use BeeCount as a structural reference, not a direct business-copy source.

For sync-related work, follow BeeCount's proven principles:

- Stable sync IDs for cross-device entities.
- Local pending-change queue.
- Backend append-only change stream.
- Cursor-based pull.
- Idempotent apply/upsert.
- Merge contract tests for partial updates.
- Structured logs around sync decisions and failures.

HeyPet does not need to copy BeeCount's ledger/account model, but it should copy the discipline around sync contracts and tests.

## Commit Discipline

- Keep commits scoped to the current feature or fix.
- Do not include `.omo/` run artifacts unless the user explicitly asks.
- Update affected feature docs and `docs/PLAN.md` with behavior and verification links.
- Do not commit generated or unrelated local files unless they are required build outputs.

## Repository and Script Governance

Use `scripts/smoke-sync-e2e.sh` as the canonical full-stack regression entry.
Use `scripts/run-flutter-test.sh` for Flutter tests so native asset hook errors
cannot be hidden by a zero exit code. Windows uses `flutter-dev.ps1` for live
preview; macOS/Linux use the SDK command in `flutter/README.md`.
Standalone static launchers are legacy entries. `python scripts/test-full.py --profile full` is the canonical cross-platform QA entry. Build and
reuse decisions follow [Build and Cleanup](#build-and-cleanup).

Keep current work in `docs/PLAN.md`; do not generate new GSD phase/state files.
Existing architecture, requirements and research keep their `.planning/` paths
for compatibility. Useful new research belongs with its owning feature docs;
superseded plans belong in `.planning/archive/`. `.omo/run-continuation/` and `.playwright-cli/` are local
run artifacts. Browser screenshots and JSON evidence belong under
`output/playwright/` and are ignored by Git.

When adding a script or document, record its owner, platform, data mode, and
whether it proves implementation, automation, real-account behavior, visual
behavior, or physical-device behavior. Prefer one canonical entry per job and
link compatibility or legacy entries to it instead of adding another parallel
workflow.


## 双端职责与防重复开发（2026-12-27）

- Flutter Android/iOS 客户端是本地优先的养宠体验；Flutter Web 复用同份源码用于预览、调试与验收。FastAPI + Vue 的 Docker 服务管理端是另一种使用场景，保留预设、账号、设备、权限、同步健康、备份及必要的数据管理，不以逐页复刻移动界面为完成标准。
- 需求评审先标记 `shared contract` / `client only` / `server/admin only` / `both`。共同数据、权限、校验、持久化、媒体生命周期与同步语义只定义一次；两端各自负责平台交互，不复制业务规则。涉及双端写入时同时验收同账号实际读回和隔离，不要求独立重复实现同一 API。
- 系统预设唯一手工维护源 `server/src/defaults/pet_config.json`，`scripts/generate-pet-config.py` 生成公开只读离线快照；存量管理员快照通过显式预览/确认升级，不自动覆盖。不加第二套物种/头像清单；对参考标准未知的数据不伪造数值。
- 调整外部接口先明确 schema/protocol、兼容范围和失败边界，再改客户端与管理端；服务端版本和客户端发布分别管理，配套版本在隔离环境验证。只有真正变更的端需要构建发布；涉及协议、格式、原生/依赖的升级需实际兼容回归。
- upstream 参考更新时保留固定历史参考，最新源码独立只读检索与对照，依据当前项目需求挑选通用架构模式；注意授权，不直接搬运受限源码或素材。当前对照见 `docs/verification/2026-12-27-beecount-upstream-comparison.md`。
