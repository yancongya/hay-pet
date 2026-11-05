# Repository Governance

This document is the source of truth for Hay!Pet repository structure. It
prevents old plans, duplicate scripts, generated output, and reference code
from being mistaken for active implementation guidance.

## Authority order

Use sources in this order when instructions disagree:

1. `AGENTS.md` and the user request for the current task.
2. `docs/development-standards.md` for engineering and acceptance rules.
3. `docs/flutter/` and `docs/flutter/features/` for Flutter data and feature contracts.
4. `docs/PLAN.md` for current scope, execution order, progress and evidence links.
5. `skills/README.md` and the focused Skill selected for the task.
6. `reference/` and archived documents for comparison and history only.

`CLAUDE.md` is a short compatibility index. It must not become a second set of
development rules.

## Active directories

| Directory | Ownership | Rules |
| --- | --- | --- |
| `server/` | FastAPI runtime, models, migrations/runtime schema, API and tests | Keep backend contracts and tests together. Use `server/.venv/bin/python` for local pytest. |
| `frontend/` | Vue runtime, Pinia, API clients, components and Web tests | Keep reusable UI in `src/components/`; keep page wiring in `src/views/`. |
| `flutter/` | Flutter runtime, Drift, providers, native projects and tests | Keep feature contracts under `docs/flutter/features/`; use real mode by default. |
| `docs/` | Current engineering, deployment, feature documentation and `PLAN.md` | Add new docs to an index and link the source files they describe. |
| `.planning/` | Historical planning, compatibility links and retained architecture/requirements/research | No new GSD phases; use `docs/PLAN.md` for current work. |
| `skills/` | Hay!Pet focused Skills | Route to docs and enforce task-specific rules. Do not copy the full standards document into each Skill. |
| `scripts/` | Reproducible local checks, seed/smoke and launch helpers | Every script needs an owner, platform, data mode and evidence level in `scripts/README.md`. |
| `reference/` | Read-only BeeCount and historical references | Never import runtime behavior from reference paths. |

## Planning and archive rules

- [.planning/PROJECT.md](../.planning/PROJECT.md) owns the project purpose and source-verified architecture, not progress.
- [.planning/REQUIREMENTS.md](../.planning/REQUIREMENTS.md) owns capability goals and original requirement ID traceability, not completion or a second phase list.
- [docs/PLAN.md](PLAN.md) is the only current backlog, execution order and progress summary. Plan/Goal behavior belongs in [development standards](development-standards.md#planning-and-execution), not a new process Skill.
- `.planning/STATE.md` and `.planning/ROADMAP.md` are compatibility links only; their original bodies and GSD config are preserved in the [retirement snapshot](../.planning/archive/2026-11-04-gsd-retirement/README.md).
- `.planning/research/` retains relevant research; its [index](../.planning/research/README.md) explains ownership and evidence limits. New research belongs with the owning feature docs, not another planning root.
- Do not recreate `.planning/config.json` or generate new phase plans, requirement/state copies or GSD execution artifacts. Global plugins/SkillDo are outside this repository migration.
- `.planning/archive/YYYY-MM-DD-*/` contains superseded plans and snapshots with a README explaining why they are historical.
- Legacy compose plans and gap analyses are archived under `.planning/archive/2026-11-02-legacy-plans/`; new current work belongs in `docs/PLAN.md`.
- The [2026-11-03 baseline archive](../.planning/archive/2026-11-03-planning-baseline/README.md) preserves the original project/requirements, July Phase 20 status, four initial research documents and the phased settings contract. Phase 20 history is no longer an active root-level status document.
- Use the [archive index](../.planning/archive/README.md) to find historical material. Preserve archived bodies; change indexes or add explicit historical notices rather than rewriting past plans or old evidence. Record original paths and current replacements when moving documents.
- `.omo/plans/`, `.omo/research/`, and `.omo/run-continuation/` are external-agent inputs or runtime state. They are not current plans and are not committed.
- `.mimocode/` is also ignored external-agent state. Its former tracked plans
  are indexed in the legacy archive; promote useful future research into feature docs
  rather than tracking another planning root.

`frontend/README.md` owns Web setup and local commands. It must link to shared
standards and the script catalog rather than duplicate feature status or remain
a framework template. Keep `.planning/research/CONFIG_SYNC_TEST_STRATEGY.md` as
the focused configuration test strategy; its account modes defer to development
standards and its implementation progress belongs in `docs/PLAN.md`.

## Script rules

### Canonical entries

- `scripts/smoke-sync-e2e.sh`: full-stack real-account regression orchestration.
- `scripts/run-flutter-test.sh`: Flutter test wrapper that rejects native asset hook false success.
- `scripts/audit-web-pages.mjs`: helper imported by the authenticated journey, not a standalone CLI.
- `scripts/check-native-config.py`: static Android/iOS configuration check.
- `scripts/test-native.sh`: physical device or simulator integration test entry.
- `scripts/flutter-dev.ps1`: Windows live Flutter Web preview on port `5190`;
  `flutter-launch.ps1` delegates to it. macOS/Linux use `flutter/README.md`.

### Compatibility and legacy entries

`start.ps1`, `flutter-static-web.ps1`, `serve_flutter_web.ps1`,
`serve_flutter_web.bat`, and `test-full.py` remain only for compatibility or
historical workflows. Their replacement is listed in `scripts/README.md`.
Native tests require an actual native target;
iOS execution additionally requires macOS with the full Apple toolchain.

Do not add a second script for an existing job. Extend the canonical script or
add a focused helper and document the relationship.

## Evidence and generated output

- Browser screenshots and JSON evidence: `output/playwright/`.
- Local browser/agent state: `.playwright-cli/` and `.omo/run-continuation/`.
- Flutter/Web build output, caches, databases, logs, and uploads stay ignored.
- Evidence must record date, command, backend origin, account/user ID class,
  mode, viewport/device, and result. Historical evidence cannot satisfy a new
  verification claim.

Build reuse and run cleanup follow [development standards](development-standards.md#build-and-cleanup).

## New document and script checklist

Before adding a document or script, answer:

1. Which current source owns this information?
2. Is this a new responsibility or a duplicate of an existing entry?
3. What platform and data mode does it use?
4. What level does it prove: implementation, automation, real account, visual,
   cross-client, simulator, or physical device?
5. Where is the owner and canonical invocation recorded?

If these answers cannot be stated, do not add the file yet.
