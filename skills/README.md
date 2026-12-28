# HeyPet Skills

HeyPet uses a small routing model for project skills. Avoid loading every skill for every task.

## Skill Roles

| Skill | Role | Use when |
| --- | --- | --- |
| `haypet-development` | Local Codex entry/router skill | Any HeyPet task in Codex |
| `haypet-dev` | Repo full-stack overview | Backend/Web feature structure or repo orientation |
| `haypet-flutter` | Flutter implementation details | Flutter screens, providers, repositories, Drift, MD3 |
| `beecount-align` | BeeCount reference lookup | Matching BeeCount hierarchy, sync discipline, or UI structure |
| `haypet-config-taxonomy` | Config/taxonomy governance | Pet config, category/tag/icon/color/sort sync |
| `haypet-design` | Visual design system | Web/UI visual styling, animation, tokens |
| `haypet-mobile` | Web mobile responsiveness | Vue mobile layout and touch adaptation |
| `haypet-check` | Unified automated QA and full-app acceptance | Any completion claim, page audit, cross-client check, or final record-flow verification |

## Source of Truth

The authoritative development rules are:

- `docs/development-standards.md`
- `docs/repository-governance.md`
- `docs/flutter/DATA_CONTRACT.md`
- `docs/flutter/DEVELOPMENT_GUIDE.md`
- feature contracts under `docs/flutter/features/`

Skills should route to these documents instead of duplicating their full content.
Current work belongs only in `docs/PLAN.md`; execution choices belong in
`docs/development-standards.md#planning-and-execution`. Do not require GSD,
create a duplicate Goal/Plan Skill, repeat backlog checklists or copy
implementation-specific constants into Skills. Global SkillDo entry Skills
are managed centrally; this directory owns only repository-specific Skills.

## Loading Guidance

Use the minimum set:

- Backend + Web only: `haypet-dev`; add `beecount-align` if matching BeeCount behavior.
- Flutter feature: `haypet-flutter` + relevant feature contract; add `beecount-align`.
- Config/category/tag work: `haypet-config-taxonomy`.
- Visual styling only: `haypet-design`; add `haypet-mobile` only for responsive Web issues.
- Any completion claim or verification pass: `haypet-check`.

Do not use mock/demo data as a completion signal. Use real backend accounts and the workflow in `docs/development-standards.md`.
