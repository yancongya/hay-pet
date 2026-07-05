#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

echo "Initializing reference submodules..."
git submodule update --init --recursive reference/BeeCount reference/BeeCount-Cloud reference/honeycomb

echo "Reference submodules are ready."
echo ""
echo "Optional: reference/hay-pet-v1 is not tracked because it is large and currently local-only."
echo "If you need it on this machine, copy it from the old project archive or create a dedicated hay-pet-v1 repository and clone it into reference/hay-pet-v1."
