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
fictional institutions across all nine South African provinces, 73 qualification
names, 698 linked course offerings and 135 campuses. The 18 pending or expired
institutions are intentionally excluded from the public directory, leaving 90
eligible institutions and 590 public course-provider links. A separate demo qualification is offered by exactly 50 eligible institutions across all nine provinces. Its dedicated workflow checks the three-provider preview, opens the full list, scrolls to the last provider, searches by reference, and opens the selected institution. Demo records carry
the "(Demo)" label, use non-routable contact details and are never seeded into
production or web-only E2E runs.

One fictional institution also has a working test-only Apply link to the local proxy’s `/demo-apply` page; the page explicitly accepts no actual applications.

The full mobile suite now includes 17 integration scenarios and 73 named screen
captures: the existing workflow and validation screenshots plus populated
directory results, regional filters, multi-campus institutions, course-provider
choices, the searchable full provider directory, the isolated demo application link, independently captured expanded institution/course details, and field-width-aligned institution, course and province dropdowns, failure/retry states, linked/manual course tracking, all four investigation statuses and directory-help dialogs. The standalone persistence check verifies
the exact seeded counts in the disposable database.

## Shared mobile → web → mobile integration

When you are ready to test both applications together, boot a dedicated
Android emulator and run from the monorepo root:

```bash
bash run-mobile-e2e-tests.sh --cross-platform
# or select a specific emulator:
bash run-mobile-e2e-tests.sh --cross-platform --device emulator-5554
```

This opt-in mode uses one randomly identified Docker Compose stack, including
the real Angular web build, the real Flutter app, Spring Boot, disposable MySQL
and Mailpit. It prepares the host Playwright browser first. No production
credentials, database, mail server or externally accessible website is used.

1. Run the existing mobile unit/widget + live suite. Flutter submits the
   institution, selected/linked course and manual course reports and a Contact
   us message. Acknowledgement emails supply the generated references. The
   suite verifies Submitted status and exact initial database persistence.
2. Playwright signs in as the assigned investigator and locates each existing
   mobile report by its exact reference (even when two rows have the same
   institution name). It enters feedback and sets distinct statuses (Under
   Investigation, Investigation Pending and Closed) through the actual web
   form. It signs in as admin and verifies the status/history and submitted
   Additional Info. All writes are UI actions, not test API mutations.
3. Verify the mobile Contact us message reached the shared support mailbox,
   submit a separate Contact us message through Angular, and verify both
   messages in the database, support emails in the actual local Mailpit web
   UI, and the two sender acknowledgements. The current application handles
   contact through email; it has no authenticated contact inbox, reply or
   mobile message tracking screen.
4. Launch Flutter again on the same dedicated emulator and stack, using the
   original acknowledgement references. Assert the new status, matching
   institution/report type, and the updated feedback email for each report.
   The status screen directs the user to their email for investigation details.
5. Independently confirm exact persisted reports, statuses, one feedback row
   per reference, and exactly one contact message from each client using the
   guarded read-only database user. Finally clean up only this run.

The normal mobile suite is unchanged without the flag; the ordinary web suite
does not include the cross-platform spec. The optional mode requires all 76
mobile screenshot checkpoints plus 12 browser/Mailpit screenshots. The single
`test-results/mobile/tv-e2e-<run-id>/index.html` gallery links the Playwright
HTML report, original and second mobile phase results and separate logs.
The second launch can take extra time for the Android build. Do not close the
emulator until the final report is produced.

## Test coverage

| Feature | Widget / unit | Live device / database |
| --- | --- | --- |
| Welcome and home, all six menu entries, back/home stack, close buttons | ✓; compact phone/tablet and enlarged text | ✓; real route navigation |
| Data privacy and institution Apply links | ✓; valid, unsafe, false and thrown launches mocked at plugin boundary | ✓; test-only Apply link and demo page response |
| Institution name, alias, accreditation number, province/address filters; visibility; empty/missing data | ✓ | ✓; eligibility, region, accreditation, multi-campus |
| Course name/type/level filters, provider sheet name/alias/reference/address search, no results/providers; institution profile and help dialogs | ✓ | ✓; real catalogue and provider links, help captures |
| Contact form, required/invalid/boundary values, duplicate-submit guard, failed or malformed response and retry | ✓ | ✓; offline failure/retry, persistence once and support/reporter emails |
| Report institution, three steps, previous/next, preserved address/province, stale choice, validation, duplicate guard, failed/retry | ✓ | ✓; offline failure/retry, stored address, investigator, reference, email and tracking |
| Report course, two steps, preserved/stale lookup selections, lookup errors and retry, linked/manual course, Additional Info | ✓ | ✓; offline failure/retry, IDs or manual description, Additional Info, investigator and acknowledgement/status emails |
| Report tracking, empty/unknown/deleted/case-insensitive/encoded references, duplicate guard, all four investigation statuses | ✓ | ✓; offline failure/retry, linked/manual course tracking, four seeded/created status variants and status emails |
| Mobile layout and accessibility | ✓; 320×568, 360×640/760, 412×915, 800×1000 and 900×600, enlarged text, aligned autocomplete geometry | Run on additional clean Android AVDs |
| Independent persistence checks | Payload assertions and one-request guards | ✓; actual report/contact records, addresses, linked/manual course, Additional Info, fixture counts and mobile statistics |

All nine named routes, wizard steps, expanded results, empty states, help
dialogs, validation, success and recoverable failure sheets are exercised.
The exact 73 named screenshots are required by the live gallery; a
mistitled capture with the same number does not satisfy the check.

Remaining platform verification: run on a smaller and newer/older supported
Android AVD (for example minSdk 24 and API 35/36). Check the native keyboard,
back gesture, TalkBack and the actual external browser handoff. The iOS
simulator/VoiceOver and App Store signing require a Mac and separate tooling.
Widget tests intercept external launches so no real third-party website is
contacted. The existing local demo apply page is verified by the live test but
the browser itself is not driven. The suite does not verify server-side
idempotency for a timeout after the server has already committed a write.
Angular-only login, administration and investigator workflows stay in the web
suite, which uses separate fixtures.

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






### Student tools

The live mobile run also opens both advanced filter sheets, bookmarks a real synthetic institution and course, checks native bookmark persistence, previews the verification card without sending anything externally, and simulates directory disconnection with the same isolated server identity to verify the saved-data warning. The My reports scenario reopens the three references from actual previous mobile submissions and checks that the tracking screen is prefilled. The gallery requires eight additional named captures (69–76). Cross-platform mode still runs all three web investigation updates and the final mobile rechecks.

## Student features and local data safety

- Institution filters match the province of any campus (the API provides it in
  the final address component) and accreditation status. Courses filter by
  qualification type and NQF level. The result count reflects all active filters
  and the search term. Saved course reopening matches its name, type and level.
- Bookmarks store only institution IDs/names or qualification identities on the
  device (200 maximum). Opening a bookmark consults the available directory;
  the bookmark itself is not an accreditation decision.
- Report history stores only the server-issued reference, submission type and
  timestamp. Android uses an app-private, no-backup AES-GCM file with Android
  Keystore; iOS uses device-only Keychain. Old servers without a reference
  still submit successfully; delivery via acknowledgement email is unchanged.
  Removing local history does not delete a server report.
- The verification card is a PNG with actual accreditation status/number,
  validity dates and directory retrieval timestamp. It explicitly is not an
  official certificate. Native sharing opens the OS chooser; WhatsApp appears
  if installed. Copy details is a fallback. No external message is sent by tests.
- The public-data cache is limited to 8 MiB, 30 days, and 50 detail lists plus
  two catalogues. Cached directory results are labelled stale with the actual
  successful retrieval time. Reconnect to check current accreditation. Reports,
  contact messages, tracking responses and other writes are never queued/cached.
  The cache and bookmark bridge use app-private files excluded from backup.
- For manual device smoke testing, use a clean Android emulator and a physical
  Android/iOS phone: save a bookmark, terminate/reopen the app, disconnect and
  verify cached results, reconnect/refresh, submit a synthetic report against
  the isolated stack and test secure history, preview/share the verification PNG
  to a local app and cancel the chooser. Never submit synthetic reports in
  production. Native bridge behavior is not covered by host widget mocks.
