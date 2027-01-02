#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
root=$PWD
usage() {
  echo "Usage: bash run-mobile-e2e-tests.sh [--device emulator-5554] [--unit-only | --cross-platform]"
  echo "Requires Flutter 3.35.7 or compatible, Java 17, and (live) an Android emulator, Node 22+, Docker Compose."
}
device=""
unit_only=0
cross_platform=0
while (( $# )); do
  case "$1" in
    --device|-d) [[ $# -ge 2 ]] || { usage; exit 2; }; device="$2"; shift 2;;
    --unit-only) unit_only=1; shift;;
    --cross-platform) cross_platform=1; shift;;
    --help|-h) usage; exit 0;;
    *) usage >&2; exit 2;;
  esac
done
if (( unit_only && cross_platform )); then usage >&2; exit 2; fi
export TV_CROSS_PLATFORM="$cross_platform"
command -v flutter >/dev/null || { echo "Flutter SDK is not on PATH." >&2; exit 1; }
command -v node >/dev/null || { echo "Node.js is required." >&2; exit 1; }
command -v flock >/dev/null || { echo "flock is required for safe mobile test cleanup." >&2; exit 1; }
mkdir -p "$root/test-results/mobile"
exec 9>"$root/test-results/mobile/.runner.lock"
flock -n 9 || { echo "Another mobile test run is active in this checkout. Stop it before running again." >&2; exit 1; }
export TV_E2E_RUN_ID="tv-e2e-$(node -e 'process.stdout.write(require("crypto").randomBytes(8).toString("hex"))')"
export TV_MOBILE_REPORT_DIR="$root/test-results/mobile/$TV_E2E_RUN_ID"
logdir="$TV_MOBILE_REPORT_DIR/logs"
mkdir -p "$logdir"
echo "Reports: $TV_MOBILE_REPORT_DIR"
prune_reports() {
  node "$root/e2e-mobile/prune-reports.mjs" "$root" "$TV_E2E_RUN_ID"
}
# Also retain only the latest report after widget-only runs or preflight errors.
# Unfinished stack ownership is saved separately for the next live recovery.
early_exit() {
  local code=$?
  trap - EXIT
  prune_reports || code=1
  exit "$code"
}
trap early_exit EXIT
cd "$root/tertiary_verify_mobile_app"
# Flutter pins SDK packages (flutter_test, matcher, test_api, etc.) to
# versions that can differ between compatible Flutter releases. Keep the
# committed lockfile as a baseline, but let pub resolve those SDK pins.
pub_args=(get)
if [[ "${TV_MOBILE_STRICT_LOCKFILE:-0}" == "1" ]]; then
  pub_args+=(--enforce-lockfile)
fi
flutter --version 2>&1 | tee "$logdir/flutter-version.log"
# Parse the version output we already captured. Some Flutter installations
# throw a Dart stdio error when --version --machine is redirected to a file.
# An unrecognized version format simply forces a clean on this run.
# Compiled shaders and snapshots are not compatible between all engine versions.
sdk_marker=".dart_tool/tv-mobile-test-sdk"
sdk_identity=$(node - "$logdir/flutter-version.log" "$logdir/flutter-version.json" <<'JS'
const fs = require('fs');
const output = fs.readFileSync(process.argv[2], 'utf8').replace(/\x1b\[[0-?]*[ -/]*[@-~]/g, '');
const sdk = {
  frameworkVersion: output.match(/^Flutter\s+(\S+)/m)?.[1],
  frameworkRevision: output.match(/^Framework\b.*?\brevision\s+([a-f0-9]+)/mi)?.[1],
  engineRevision: output.match(/^Engine\b.*?\brevision\s+([a-f0-9]+)/mi)?.[1]
    ?? output.match(/^Engine\b.*?\bhash\s+([a-f0-9]+)/mi)?.[1],
  dartSdkVersion: output.match(/^Tools\b.*?\bDart\s+(\S+)/m)?.[1],
};
fs.writeFileSync(process.argv[3], JSON.stringify(sdk, null, 2) + '\n');
const fields = [sdk.frameworkVersion, sdk.frameworkRevision, sdk.engineRevision, sdk.dartSdkVersion];
process.stdout.write(fields.every(Boolean) ? fields.join(':') : 'unverified');
JS
)
if [[ "$sdk_identity" == unverified || ! -f "$sdk_marker" || "$(cat "$sdk_marker")" != "$sdk_identity" ]] ||
   ! node - "$logdir/flutter-version.json" <<'JS'
const fs = require('fs');
const sdk = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
try {
  const config = JSON.parse(fs.readFileSync('.dart_tool/package_config.json', 'utf8'));
  if (config.flutterVersion !== sdk.frameworkVersion ||
      config.generatorVersion !== sdk.dartSdkVersion) process.exit(1);
} catch { process.exit(1); }
JS
then
  echo "Flutter SDK cache changed or unverified; cleaning generated build artifacts."
  flutter clean 2>&1 | tee "$logdir/flutter-clean.log"
fi
# A marker represents a completed successful widget run, not an attempt.
rm -f "$sdk_marker"
flutter pub "${pub_args[@]}" 2>&1 | tee "$logdir/pub-get.log"
# Keep Flutter attached directly to the terminal. The test package writes
# its additional JSON reporter itself, avoiding Flutter/Dart stdout
# redirection issues that can prevent tests from starting on some systems.
widget_report="$TV_MOBILE_REPORT_DIR/widget-results.jsonl"
widget_status=0
flutter test --no-pub --reporter expanded --file-reporter "json:$widget_report" test || widget_status=$?
if [[ -s "$widget_report" ]]; then
  if ! node "$root/e2e-mobile/widget-summary.mjs" "$widget_report" --require-success 2>&1 | tee "$logdir/widget.log"; then
    if (( widget_status == 0 )); then widget_status=1; fi
  fi
else
  echo "Flutter did not produce a test report. Exit status: $widget_status. See the Flutter output above." | tee "$logdir/widget.log" >&2
  if (( widget_status == 0 )); then widget_status=1; fi
fi
if (( widget_status != 0 )); then
  echo "Widget/unit tests failed (exit $widget_status): $widget_report" >&2
  exit "$widget_status"
fi
# Record only after successful compilation/tests; interrupted or failed
# builds will be cleaned and retried on the next invocation.
mkdir -p .dart_tool
printf '%s\n' "$sdk_identity" > "$sdk_marker"
if (( unit_only )); then exit 0; fi
cd "$root"
# Locate platform-tools even when Android Studio has not added them to PATH.
# Respect environment configuration first, then the local project setting,
# then standard Linux SDK locations. Do not install packages or change shell profiles.
local_sdk=""
local_properties="$root/tertiary_verify_mobile_app/android/local.properties"
if [[ -r "$local_properties" ]]; then
  local_sdk=$(sed -n 's/^[[:space:]]*sdk\.dir[[:space:]]*=[[:space:]]*//p' "$local_properties" | head -n 1 | tr -d '\r')
fi
for sdk in "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}" "$local_sdk" "${HOME:-}/Android/Sdk" "${HOME:-}/Android/sdk" /opt/android-sdk /usr/lib/android-sdk; do
  if [[ -n "$sdk" && -x "$sdk/platform-tools/adb" ]]; then
    sdk=$(cd "$sdk" && pwd -P)
    export ANDROID_HOME="$sdk" ANDROID_SDK_ROOT="$sdk"
    export PATH="$sdk/platform-tools:$sdk/emulator:$PATH"
    echo "Android SDK: $sdk"
    break
  fi
done
if ! command -v adb >/dev/null; then
  echo "Android SDK platform-tools (adb) not found." >&2
  echo "In Android Studio > SDK Manager > SDK Tools, install Android SDK Platform-Tools." >&2
  echo "For a custom location, set ANDROID_HOME to the Android SDK directory and rerun." >&2
  exit 1
fi
echo "ADB: $(command -v adb)"
if ! command -v docker >/dev/null || ! docker compose version >/dev/null || ! docker info >/dev/null; then
  echo "Docker Engine and Docker Compose with a running daemon are required." >&2
  exit 1
fi
if (( cross_platform )); then
  # Fail before creating a stack if the browser tooling cannot be prepared.
  command -v npm >/dev/null || { echo "npm is required for cross-platform tests." >&2; exit 1; }
  (
    cd "$root/tertiary-verify-webapp-ng"
    node e2e/ensure-deps.mjs
    if [[ -z "${E2E_CHROMIUM_EXECUTABLE:-}" ]]; then npx playwright install chromium; fi
  ) 2>&1 | tee "$logdir/cross-platform-browser-setup.log"
fi
if [[ -z "$device" ]]; then
  mapfile -t devices < <(adb devices | awk '$1 ~ /^emulator-[0-9]+$/ && $2=="device" {print $1}')
  [[ ${#devices[@]} -eq 1 ]] || { echo "Start one Android emulator, or specify --device emulator-5554." >&2; exit 1; }
  device="${devices[0]}"
fi
[[ "$device" =~ ^emulator-[0-9]+$ ]] || { echo "Use a dedicated Android emulator, not a physical device." >&2; exit 1; }
# Check both ADB connectivity and Android boot readiness. The emulator can
# disappear while Docker builds or starts the backend, especially on a busy host.
device_ready() {
  [[ "$(timeout 5s adb -s "$device" get-state 2>/dev/null)" == "device" &&
     "$(timeout 5s adb -s "$device" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == "1" ]]
}
device_diagnostics() {
  {
    printf '\n[%s] %s\n' "$(date -Is)" "$1"
    timeout 5s adb devices -l || true
    if command -v free >/dev/null; then free -h || true; fi
  } >> "$logdir/emulator.log" 2>&1
}
device_failure() {
  device_diagnostics "$1"
  echo "$1" >&2
  echo "Check Android Studio Device Manager; start the dedicated emulator and wait until adb devices shows it as device." >&2
  echo "If the emulator closed during Docker startup, check available RAM and host OOM logs." >&2
  echo "Diagnostics: $logdir/emulator.log" >&2
}
if ! device_ready; then
  device_failure "$device is not connected or has not finished booting."
  exit 1
fi
device_diagnostics "Emulator ready before Docker startup."
# Clear stale resources from interrupted runs on this dedicated emulator.
app_id=com.tertiary.verify.tertiary_verify
selected_ports=$(node "$root/e2e-mobile/reset-test-state.mjs" "$root" "$device" "$TV_E2E_RUN_ID" \
  "${E2E_WEB_PORT:-4311}" "${E2E_MAIL_PORT:-8127}" "${TV_MOBILE_SCREENSHOT_PORT:-4312}")
read -r E2E_WEB_PORT E2E_MAIL_PORT TV_MOBILE_SCREENSHOT_PORT <<< "$selected_ports"
export E2E_COMPOSE_PROJECT="$TV_E2E_RUN_ID"
export COMPOSE_PROJECT_NAME="$TV_E2E_RUN_ID"
export E2E_WEB_PORT="${E2E_WEB_PORT:-4311}"
export E2E_MAIL_PORT="${E2E_MAIL_PORT:-8127}"
export TV_MOBILE_SCREENSHOT_PORT="${TV_MOBILE_SCREENSHOT_PORT:-4312}"
export TV_MOBILE_DEVICE="$device"
export E2E_LIVE_BASE_URL="http://127.0.0.1:$E2E_WEB_PORT"
export E2E_MAIL_URL="http://127.0.0.1:$E2E_MAIL_PORT"
node - "$E2E_WEB_PORT" "$E2E_MAIL_PORT" "$TV_MOBILE_SCREENSHOT_PORT" <<'JS'
const ports=process.argv.slice(2);
for(const p of ports) if (!/^\d+$/.test(p)||+p<1024||+p>65535) throw Error('Invalid test port');
if(new Set(ports.map(Number)).size !== ports.length) throw Error('Ports must be distinct');
JS
compose=(docker compose --env-file "$root/e2e-live/compose.env" --project-name "$TV_E2E_RUN_ID" --file "$root/docker-compose.e2e.yml" --file "$root/docker-compose.mobile-e2e.yml")
if (( cross_platform )); then
  compose+=(--file "$root/docker-compose.cross-platform-e2e.yml")
fi
if [[ -n "$(docker ps -aq --filter "label=com.docker.compose.project=$TV_E2E_RUN_ID")" || -n "$(docker volume ls -q --filter "label=com.docker.compose.project=$TV_E2E_RUN_ID")" ]]; then
  echo "Refusing to reuse an existing project." >&2; exit 1
fi
# Refuse to change a forwarding rule belonging to another process.
check_forwarding() {
  local rules port
  if ! rules=$(timeout 5s adb -s "$device" reverse --list); then
    device_failure "Unable to read ADB forwarding rules on $device."
    return 1
  fi
  for port in "$E2E_WEB_PORT" "$E2E_MAIL_PORT" "$TV_MOBILE_SCREENSHOT_PORT"; do
    if awk '{print $2}' <<< "$rules" | grep -Fxq "tcp:$port"; then
      echo "adb reverse port $port already in use on $device." >&2
      return 1
    fi
  done
}
check_forwarding
started=0
web_forward=0
mail_forward=0
screenshot_forward=0
install_attempted=0
cleanup() {
  code=$?
  trap - EXIT INT TERM
  set +e
  cleanup_ok=1
  if (( install_attempted )); then
    adb -s "$device" logcat -d -t 2000 > "$logdir/android.log" 2>&1
    # The preflight reset this dedicated emulator. Remove only the test app.
    if ! packages=$(adb -s "$device" shell pm list packages "$app_id" 2>> "$logdir/uninstall.log"); then
      cleanup_ok=0
    elif grep -Fxq "package:$app_id" <<< "$packages"; then
      adb -s "$device" uninstall "$app_id" >> "$logdir/uninstall.log" 2>&1 || cleanup_ok=0
    fi
  fi
  if (( web_forward )); then adb -s "$device" reverse --remove "tcp:$E2E_WEB_PORT" || cleanup_ok=0; fi
  if (( mail_forward )); then adb -s "$device" reverse --remove "tcp:$E2E_MAIL_PORT" || cleanup_ok=0; fi
  if (( screenshot_forward )); then adb -s "$device" reverse --remove "tcp:$TV_MOBILE_SCREENSHOT_PORT" || cleanup_ok=0; fi
  if (( started )); then
    "${compose[@]}" ps --all > "$logdir/containers.log" 2>&1
    "${compose[@]}" logs --no-color > "$logdir/stack.log" 2>&1
    "${compose[@]}" down -v --remove-orphans || cleanup_ok=0
  fi
  if (( cleanup_ok )); then
    printf 'cleaned\n' > "$TV_MOBILE_REPORT_DIR/cleanup-complete"
  else
    code=1
    echo "Some test resources remain; the next run will attempt recovery." >&2
  fi
  node "$root/e2e-mobile/gallery.mjs" "$TV_MOBILE_REPORT_DIR" "$code" "$cross_platform" || code=1
  prune_reports || code=1
  echo "Report: $TV_MOBILE_REPORT_DIR/index.html"
  exit "$code"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
started=1
"${compose[@]}" up --build -d 2>&1 | tee "$logdir/startup.log"
node "$root/e2e-live/wait-ready.mjs" 2>&1 | tee "$logdir/readiness.log"
if ! device_ready; then
  device_diagnostics "Emulator disconnected during stack startup."
  echo "Waiting briefly for $device to reconnect..."
  for ((attempt=0; attempt<15; attempt++)); do
    sleep 2
    if device_ready; then break; fi
  done
  if ! device_ready; then
    device_failure "$device disconnected during Docker startup and did not reconnect."
    exit 1
  fi
fi
device_diagnostics "Emulator ready after Docker startup."
# Recheck after waiting: do not take ownership of an existing app or forwarding rules.
if adb -s "$device" shell pm path "$app_id" | grep -q '^package:'; then
  echo "Use a clean test emulator: Tertiary Verify is already installed on $device." >&2
  exit 1
fi
check_forwarding
if ! adb -s "$device" reverse --no-rebind "tcp:$E2E_WEB_PORT" "tcp:$E2E_WEB_PORT"; then
  device_failure "Could not establish API forwarding on $device."
  exit 1
fi
web_forward=1
if ! adb -s "$device" reverse --no-rebind "tcp:$E2E_MAIL_PORT" "tcp:$E2E_MAIL_PORT"; then
  device_failure "Could not establish Mailpit forwarding on $device."
  exit 1
fi
mail_forward=1
if ! adb -s "$device" reverse --no-rebind "tcp:$TV_MOBILE_SCREENSHOT_PORT" "tcp:$TV_MOBILE_SCREENSHOT_PORT"; then
  device_failure "Could not establish screenshot forwarding on $device."
  exit 1
fi
screenshot_forward=1
cd "$root/tertiary_verify_mobile_app"
install_attempted=1
export TV_MOBILE_PHASE=live
flutter drive --no-pub --debug --device-id="$device" \
  --driver=test_driver/mobile_driver.dart --target=integration_test/live_mobile_test.dart \
  --dart-define="TV_E2E_RUN_ID=$TV_E2E_RUN_ID" \
  --dart-define="TV_E2E_WEB_PORT=$E2E_WEB_PORT" \
  --dart-define="TV_E2E_MAIL_PORT=$E2E_MAIL_PORT" \
  --dart-define="TV_MOBILE_SCREENSHOT_PORT=$TV_MOBILE_SCREENSHOT_PORT" \
  2>&1 | tee "$logdir/flutter-drive.log"
cd "$root"
node e2e-mobile/verify-persistence.mjs 2>&1 | tee "$logdir/persistence.log"


if (( cross_platform )); then
  # The first phase already produced the exact reports and verified Submitted
  # persistence. Do not restart, reset or reseed the stack between platforms.
  echo "Cross-platform phase 2: investigator web UI and contact mailbox"
  (
    cd "$root/tertiary-verify-webapp-ng"
    npx playwright test --config e2e-cross-platform/playwright.cross-platform.config.ts
  ) 2>&1 | tee "$logdir/cross-platform-web.log"

  if ! device_ready; then
    device_failure "$device disconnected during the web phase."
    exit 1
  fi
  # Only the test-owned installation is removed. Keep the DB, mail and all
  # forwarding rules alive so the next mobile launch can track the same refs.
  if adb -s "$device" shell pm path "$app_id" | grep -q '^package:'; then
    adb -s "$device" uninstall "$app_id" >> "$logdir/cross-platform-reinstall.log" 2>&1
  fi
  echo "Cross-platform phase 3: mobile reads web-updated statuses"
  cases=$(node -e 'process.stdout.write(JSON.stringify(require(process.argv[1])))' "$root/e2e-mobile/cross-platform-cases.json")
  cd "$root/tertiary_verify_mobile_app"
  export TV_MOBILE_PHASE=cross-platform-verify
  flutter drive --no-pub --debug --device-id="$device" \
    --driver=test_driver/mobile_driver.dart --target=integration_test/cross_platform_verify_test.dart \
    --dart-define="TV_E2E_RUN_ID=$TV_E2E_RUN_ID" \
    --dart-define="TV_E2E_WEB_PORT=$E2E_WEB_PORT" \
    --dart-define="TV_E2E_MAIL_PORT=$E2E_MAIL_PORT" \
    --dart-define="TV_MOBILE_SCREENSHOT_PORT=$TV_MOBILE_SCREENSHOT_PORT" \
    --dart-define="TV_CROSS_PLATFORM_CASES=$cases" \
    2>&1 | tee "$logdir/cross-platform-mobile.log"
  cd "$root"
  node e2e-mobile/verify-cross-platform.mjs 2>&1 | tee "$logdir/cross-platform-persistence.log"
fi

