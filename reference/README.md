# Reference Projects

This directory contains read-only reference material used by Hay!Pet development.

## Tracked In Git

- `BeeCount/` - Git submodule pinned to a known BeeCount commit.
- `BeeCount-Cloud/` - Git submodule pinned to a known BeeCount-Cloud commit.
- `1.0_view/` - lightweight old view screenshots/reference assets.
- `honeycomb/` - Git submodule for skills/plugins reference.
- `ui-design/` - lightweight UI design reference assets.

## Not Tracked

- `hay-pet-v1/` - old Hay!Pet project. It is too large for the main repository and currently points at the same origin as this repo, so it is kept local-only.

## Setup On A New Machine

After cloning the main repository:

```bash
git submodule update --init --recursive
bash scripts/setup-reference.sh
```

On Windows PowerShell:

```powershell
git submodule update --init --recursive
scripts/setup-reference.ps1
```
