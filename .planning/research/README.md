# Active Research

Research supports current planning; it does not own execution status, feature
completion or runtime contracts. Use [the current plan](../../docs/PLAN.md)
and [current docs](../../docs/README.md) for those.

| Document | Owner / purpose | Platform and data mode | Evidence boundary |
| --- | --- | --- | --- |
| [Configuration sync strategy](CONFIG_SYNC_TEST_STRATEGY.md) | Configuration/taxonomy workflow; backend-owned configuration and client consumers | FastAPI, Vue and Flutter with real backend accounts; demo/visitor are separate | Test strategy, not an execution result |

The strategy remains relevant to [backend configuration](../../server/src/api/pet_config.py),
[Web configuration](../../frontend/src/api/petConfig.ts) and
[Flutter configuration](../../flutter/lib/repositories/api_pet_config_repository.dart).
Its development order is context, not another active backlog. Use the
[script catalog](../../scripts/README.md) for existing smoke checks and
[development standards](../../docs/development-standards.md) for account modes.

Initial architecture, stack, feature and pitfalls studies moved intact to the
[2026-11-03 archive](../archive/2026-11-03-planning-baseline/README.md).
Do not recreate them as parallel sources of current implementation guidance.
