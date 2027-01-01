# Tertiary Verify mobile testing

The Flutter suite is independent of the Angular Playwright suite. It exercises the
production mobile widgets and service calls; it does not use the production API,
database, SMTP server, credentials or signing keys.

## Run on Ubuntu

Prerequisites:

- Flutter **3.35.7** (Dart 3.9.2), or a compatible newer Flutter SDK (Dart 3.9+).
  Run `flutter doctor -v`. Use an Android-compatible JDK 17 and Android SDK,
  platform-tools and build-tools installed through Android Studio. The runner
  discovers `adb` from `ANDROID_HOME`, `ANDROID_SDK_ROOT`, `android/local.properties`
  or the standard Linux SDK directories, including `$HOME/Android/Sdk`. If it
  cannot find it, install Android SDK Platform-Tools in SDK Manager > SDK Tools.
  For a custom installation, export `ANDROID_HOME=/path/to/sdk` before running.
- Node.js 22+; Docker Engine with Docker Compose, and sufficient space to build
  the backend test image.
- A dedicated booted Android emulator (Android Studio Device Manager; recommended
  phone API 35 or compatible with your Flutter SDK). **Use a separate test AVD:**
  the runner removes Tertiary Verify and its app data from the selected emulator
  before each live run. It refuses physical phones and never removes other apps.

From the monorepo root:

```bash
bash run-mobile-e2e-tests.sh --unit-only
# Start the Android emulator and check adb devices.
adb devices
bash run-mobile-e2e-tests.sh --device emulator-5554
```

The runner uses `flutter pub get` with the committed lockfile as its starting
point. Flutter itself pins some transitive test packages (e.g. `matcher` and
`test_api`), so a newer SDK can legitimately update those entries in
`tertiary_verify_mobile_app/pubspec.lock`. This does not mean the tests failed.
Review any generated lockfile changes before committing them.
The runner also cleans generated Flutter build caches on its first run and when
the SDK changes, preventing stale shader/runtime artifacts across Flutter
releases. Widget tests run directly in your terminal with expanded output, and
Flutter itself writes a JSONL report. A run with no completed tests is treated
as a failure. The report and summary log are retained. For reproducible CI runs with exactly Flutter 3.35.7 and the
committed lockfile, opt in to strict resolution:

```bash
TV_MOBILE_STRICT_LOCKFILE=1 bash run-mobile-e2e-tests.sh --unit-only
```

If exactly one emulator is connected, omit `--device`. The full command
automatically runs mocked widget/unit checks first, builds/starts the isolated
backend, waits for the seed marker and Mailpit, sets up local adb reverse
forwarding, drives the actual Flutter UI, verifies database state independently
with the test-only SELECT user, and captures logs before tearing down that
specific Compose project and its disposable volume. A failed scenario gives a
nonzero exit code. Nothing is deployed. The default host ports are 4311 (API), 8127 (Mailpit), and 4312 (screenshot
capture). Before live startup the runner recovers abandoned mobile test stacks
from this checkout, their disposable volumes, known test ADB mappings and the
Tertiary Verify test installation. It preserves Docker image caches.
An exclusive checkout lock prevents overlapping runs. If another service holds a
requested host port or an unrelated ADB mapping uses it, a free loopback port is
chosen instead; no unrelated process or container is stopped. Actual ports are
recorded in `run-settings.json` and cleanup details in `logs/preflight.log`.
Override preferred ports if necessary:

```bash
E2E_WEB_PORT=4411 E2E_MAIL_PORT=8227 TV_MOBILE_SCREENSHOT_PORT=4412 bash run-mobile-e2e-tests.sh
```

If Docker reaches readiness but ADB reports that the emulator disappeared, the
runner briefly waits for the same emulator to reconnect. It never switches to
another device. Check Android Studio Device Manager and run `adb devices -l`,
`free -h`, and (on Ubuntu) `journalctl -k -b --grep='Out of memory|Killed process'`
if the emulator closed unexpectedly. Close other resource-intensive applications
or use a lighter test AVD if memory pressure is confirmed. The run retains
`logs/emulator.log` with ADB device and host memory diagnostics.

The Android emulator is the supported live runner. iOS testing needs a Mac and
separate simulator configuration; neither the iOS target nor Play Store release
signing is changed here. Re-run on another clean emulator to compare devices.

## Realistic synthetic directory

The mobile Compose overlay enables an additional deterministic fixture with 108
fictional institutions across all nine South African provinces, 72 qualification
names, 648 linked course offerings and 135 campuses. The 18 pending or expired
institutions are intentionally excluded from the public directory, leaving 90
eligible institutions and 540 public course-provider links. Demo records carry
the "(Demo)" label, use non-routable contact details and are never seeded into
production or web-only E2E runs.

One fictional institution also has a working test-only Apply link to the local proxy’s `/demo-apply` page; the page explicitly accepts no actual applications.

The full mobile suite now includes 12 integration scenarios and 47 named screen
captures: the existing workflow and validation screenshots plus populated
directory results, regional filters, multi-campus institutions, course-provider
choices, the searchable full provider directory, the isolated demo application link, independently captured expanded institution/course details, and field-width-aligned institution, course and province dropdowns. The standalone persistence check verifies
the exact seeded counts in the disposable database.

## Test coverage

| Feature | Widget / unit | Live device / database |
| --- | --- | --- |
| Welcome, home, navigation, privacy link availability | ✓ | ✓ |
| Accredited institution search by name and accreditation number, visible vs non-current institutions, empty results, details, institution courses | ✓ | ✓ |
| Course search, accredited institution cards, details, no results | ✓ | ✓ |
| Contact form required fields, phone/email validation, payload, server failure | ✓ | ✓; actual persistence and support/reporter emails |
| Report institution, 3 steps, back navigation, required fields, province choice, exact postal code | ✓ | ✓; stored address, investigator, reference, email, tracking |
| Report course, 2 steps, lookup selection, required fields, linked or manually entered course | ✓ | ✓; linked IDs or manual description, assigned investigator, acknowledgement emails |
| Report status help, empty/unknown/deleted references, valid case-insensitive reference | ✓ | ✓; status email and new report tracking |
| Network errors | ✓; directory error and retry | ✓; unreachable contact endpoint and zero persistence |
| Populated directories, province/accreditation filters, multiple campuses and course-provider links | | ✓; volume and access checks, realistic fixture captures |
| Smaller screen | ✓; 360×800 layout in widget runner | Run on additional clean AVDs |
| Session identity, validation boundaries, institution image fallback | ✓ | Covered via UI |

All eight active named routes, wizard steps, expanded results, empty states,
reference-number dialog, validation and success/failure sheets are exercised.
The privacy link is verified as available; opening an external browser and
third-party institution/application links are not automated. The live test
does not exercise Angular-only sign-in, administrative approval or user editing
pages, which remain covered by the web suites.

## Results

Each run writes an independent directory (only the latest run is retained):
`test-results/mobile/tv-e2e-<run-id>/`.

- `index.html` – open in a browser for the screenshot gallery, pass/fail
  indicator and links to logs.
- `screenshots/*.png` – actual Android display screenshots, saved immediately by
  the host driver using `adb exec-out screencap -p`. The driver listens only on
  loopback and accepts named checkpoints for the current run. This avoids Android
  Flutter surface conversion stalls; the suite fails if a capture is missing.
- `widget-results.jsonl`, `integration_response_data.json` – machine-readable
  results (the latter is additional driver response information, when returned).
- `logs/flutter-drive.log`, `logs/android.log`, `logs/persistence.log`,
  `logs/startup.log`, `logs/readiness.log`, `logs/stack.log` – diagnostics.

When a run ends, older generated `tv-e2e-*` directories are removed, including
older screenshot galleries. Unfinished-run ownership metadata is kept separately
in a hidden recovery directory until the next live run can remove its leftover
containers and mappings. No user files or other test-result folders are pruned.
Copy the latest gallery elsewhere before starting another run if you want to keep it.

The unit-only command emits the widget JSONL report and dependency/test logs;
it doesn't create device screenshots. Screenshots available only after
device test execution are not substituted with browser screenshots.

## Safety and fixture design

The mobile overlay uses the existing E2E backend, MySQL and Mailpit Compose
services, but builds a small Nginx proxy rather than Angular. The backend and
database live on an internal Docker network, with only loopback proxy ports
published. The device's app endpoint is overridden by the test harness only
after verifying the exact generated readiness marker and database name.
The production default remains unchanged. The only cleartext exception is
the Android debug manifest, scoped to loopback; the release manifest and
signing config are untouched. Every email is synthetic and sent to Mailpit
rather than any actual recipient. The runner checks existing ADB forwarding
rules before adding its own API, Mailpit and screenshot mappings, removes stale
test mappings on the dedicated emulator, and leaves unrelated mappings intact.

The native Android/MySQL execution must be verified on a computer with Docker
and an Android emulator. The Flutter widget suite uses the same UI helper
flows with deterministic HTTP payloads; it is not evidence of native device or
MySQL success on its own.


