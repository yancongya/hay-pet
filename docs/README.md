# HeyPet Documentation

## Current entry points

- [Project overview](../.planning/PROJECT.md): purpose and source-verified architecture
- [Requirements](../.planning/REQUIREMENTS.md): capability goals and original IDs, not completion status
- [Development standards](development-standards.md): shared Web, Flutter and FastAPI rules
- [Repository governance](repository-governance.md): structure, scripts, evidence and archives
- [Deployment](deployment.md): Docker, BeeCount-aligned release/update strategy,
  existing NAS Tunnel staging and upgrade-data preservation
- [Web development](../frontend/README.md): current setup, API proxy and local checks
- [Flutter data contract](flutter/DATA_CONTRACT.md): visitor/demo/real data modes and API boundary
- [Flutter development guide](flutter/DEVELOPMENT_GUIDE.md): feature implementation workflow
- [Flutter testing platforms](flutter/TESTING_PLATFORMS.md): browser, simulator and device evidence boundaries
- [Script catalog](../scripts/README.md): commands, platforms, data mode and evidence
- [Current plan](PLAN.md): sole backlog, order, progress and evidence links
- [宠物档案契约](flutter/features/pet-profile.md): 身价、字段布局、同步与验收。
- [Miuix design SPEC](flutter/features/miuix-design-spec.md): Flutter visual system and staged acceptance; progress stays in PLAN.
- [Restoration cache acceptance](verification/2026-11-06-restoration-cache.md):
  v18 offline target media, journal compatibility, real-account SVG and Web subtitle checks
- [Storage protection acceptance](verification/2026-11-06-storage-protection.md):
  protected native inventory, scoped logical accounting, real-account bytes and remaining cleanup gates
- [Plan / Goal workflow](development-standards.md#planning-and-execution): lightweight execution without GSD
- [Research index](../.planning/research/README.md): still-relevant strategies and their evidence boundaries
- [Creation recovery acceptance](verification/2026-11-05-creation-recovery.md):
  current native creation/receipt batch and real-account evidence
- [Timestamp migration acceptance](verification/2026-11-05-timestamp-migration.md):
  native v10 precision, old-file recovery boundaries and historical log-only audit
- [Remote deletion evidence](verification/2026-11-05-pet-deletion-evidence.md):
  authenticated proof lookup and real-account tests; native conflict recovery remains separate
- [Historical record audit](record-history-audit.md): bounded read-only copy
  classification, manual-confirmation boundaries and evidence
- [Earlier regression evidence](verification/2026-11-03-regression.md): actions,
  field matrix, reproduced issues and explicit unverified states

## Flutter feature contracts

Feature-specific contracts are under `flutter/features/`. Start there when
changing records, photos, insights, online lessons, settings, native runtime,
or user-tag synchronization.

## Historical material

The [archive index](../.planning/archive/README.md) covers the retired GSD snapshots,
legacy compose/agent plans and the original project/requirements/research.
The [2026-11-03 batch](../.planning/archive/2026-11-03-planning-baseline/README.md)
also preserves the July Phase 20 status. Historical bodies are retained unchanged
for traceability, not active execution or current acceptance.
The [2026-11-04 migration](../.planning/archive/2026-11-04-gsd-retirement/README.md)
preserves the last STATE/ROADMAP/config; their old paths no longer own progress.
