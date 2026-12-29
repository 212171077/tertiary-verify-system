#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
if ! command -v docker >/dev/null 2>&1 || ! docker compose version >/dev/null 2>&1 || ! docker info >/dev/null 2>&1; then
  echo "Live integration tests require Docker Engine and Docker Compose with a running daemon." >&2
  exit 1
fi
command -v node >/dev/null
# Never accept a caller-supplied project or run ID. Cleanup can affect only this run.
export TV_E2E_RUN_ID="tv-e2e-$(node -e 'process.stdout.write(require("crypto").randomBytes(8).toString("hex"))')"
export E2E_COMPOSE_PROJECT="$TV_E2E_RUN_ID"
export E2E_WEB_PORT="${E2E_WEB_PORT:-4310}"
export E2E_MAIL_PORT="${E2E_MAIL_PORT:-8126}"
export E2E_LIVE_BASE_URL="http://127.0.0.1:$E2E_WEB_PORT"
export E2E_MAIL_URL="http://127.0.0.1:$E2E_MAIL_PORT"
export COMPOSE_PROJECT_NAME="$E2E_COMPOSE_PROJECT"
# Validate the exact two loopback ports before building or starting.
node - "$E2E_WEB_PORT" "$E2E_MAIL_PORT" <<'JS'
const [web,mail]=process.argv.slice(2);
for (const p of [web,mail]) if (!/^\d+$/.test(p) || +p<1024 || +p>65535) throw Error('Invalid E2E port');
if (web===mail) throw Error('E2E ports must be distinct');
JS
compose=(docker compose --env-file "$PWD/e2e-live/compose.env" --project-name "$E2E_COMPOSE_PROJECT" --file "$PWD/docker-compose.e2e.yml")
mkdir -p test-results/live/logs
logdir="$PWD/test-results/live/logs"
started=0
cleanup() {
  code=$?
  trap - EXIT INT TERM
  if (( started )); then
    "${compose[@]}" ps --all > "$logdir/containers.log" 2>&1 || true
    "${compose[@]}" logs --no-color > "$logdir/stack.log" 2>&1 || true
    if (( code != 0 )); then
      echo "Isolated stack failed. Container status and recent logs:" >&2
      cat "$logdir/containers.log" >&2
      tail -n 80 "$logdir/stack.log" >&2
      echo "Full diagnostics: $logdir/{startup,readiness,containers,stack}.log" >&2
    fi
    if ! "${compose[@]}" down -v --remove-orphans; then
      echo "Cleanup failed for isolated project $E2E_COMPOSE_PROJECT. Run: docker compose --env-file e2e-live/compose.env -p $E2E_COMPOSE_PROJECT -f docker-compose.e2e.yml down -v --remove-orphans" >&2
      if [[ "$code" == 0 ]]; then code=1; fi
    fi
  fi
  exit "$code"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
args=()
for arg in "$@"; do
  if [[ "$arg" == "--headless" ]]; then export E2E_HEADLESS=1; else args+=("$arg"); fi
done
# Refuse to replace an existing Compose stack even on a name collision.
if [[ -n "$(docker ps -aq --filter "label=com.docker.compose.project=$E2E_COMPOSE_PROJECT")" || -n "$(docker volume ls -q --filter "label=com.docker.compose.project=$E2E_COMPOSE_PROJECT")" ]]; then
  echo "Refusing to reuse an existing E2E stack." >&2; exit 1
fi
started=1
"${compose[@]}" up --build -d 2>&1 | tee "$logdir/startup.log"
echo "Waiting for seeded application and Mailpit readiness..."
node e2e-live/wait-ready.mjs 2>&1 | tee "$logdir/readiness.log"
cd tertiary-verify-webapp-ng
if [[ ! -x node_modules/.bin/playwright ]]; then npm ci; fi
if [[ -z "${E2E_CHROMIUM_EXECUTABLE:-}" ]]; then npx playwright install chromium; fi
set +e
npx playwright test --config e2e-live/playwright.live.config.ts "${args[@]}"
result=$?
set -e
cd ..
echo "HTML report: test-results/live/reports/html/index.html"
exit "$result"
