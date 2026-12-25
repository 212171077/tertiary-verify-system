#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/tertiary-verify-webapp-ng"
args=()
for arg in "$@"; do
  if [[ "$arg" == "--headless" ]]; then export E2E_HEADLESS=1; else args+=("$arg"); fi
done
if [[ ! -x node_modules/.bin/playwright ]]; then npm ci; fi
if [[ -z "${E2E_CHROMIUM_EXECUTABLE:-}" ]]; then npx playwright install chromium; fi
npm run build
npx playwright test "${args[@]}"
