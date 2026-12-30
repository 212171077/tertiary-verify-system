# Tertiary Verify automated coverage

Scope: actual Angular builds, deterministic isolated API fixtures for browser tests, and actual Spring Boot/MySQL/Mailpit for integrated workflows. Each scenario runs on desktop Chromium and Pixel 7 mobile browser emulation. Flutter and production data remain untouched.

| Area | Browser and integrated assertions |
|---|---|
| Authentication and session | Valid/invalid login/logout, first-login enforced, recovery success/error, reset mail, current and old credentials, session expiry/renewal/exit, reject foreign account IDs and token renewal, private profile/task/mail access |
| Dashboard | Real counts and statistics, chart date boundaries, retry after transport errors, stop polling after navigation, role-scoped mail logs, sorting/pagination |
| Lookups | All 13 screens; CRUD for existing ten lookups plus Events, Faculties and News; field/date/duplicate validation, cancellation, non-admin mutation denial, sort/pagination, empty/transport-error recovery |
| Institution workflow | Register, edit through actual UI, multiple campus/course associations, add/edit/delete campus, course removal, confirmation/cancel, real pointer actions desktop/mobile, incomplete/invalid requests, correct supervisor and identity, approve/reject with reasons, atomic rejection validation, reapproval after changes, accreditation date renewals/scheduled expiry, all four priority decisions and task replay/mismatch denial |
| Users/profile | Create/edit/delete with actual UI, preserve existing values, role grant and removal with new token, invalid and duplicate roles, last-admin protection, duplicate validation, own profile/password and local profile/institution image upload restrictions and persistence |
| Public APIs and reports | Public accredited/active directory and course visibility; report bogus institutions or courses, valid/invalid reference tracking, authorized assigned investigator workflow, repeated feedback, close and block reopening/cross-assignment changes, admin reporter/investigator/history dialogs and mail capture |
| Visual review | Public/login/recovery/privacy/support/exception screens, all lookup and business routes by role, four wizard steps, prioritisations, retired template route denials, named step/dialog images plus final-page screenshot on browser tests |

The old TV-001 recovery feedback, TV-002 duplicate completion popup, TV-003 Events/Faculties false deletion and TV-004 obstructed mobile sign-in are now real regression tests; no expected failure markers remain. The mobile confirmation candidate is exercised using normal pointer actions and centered modal confirmations.

## Run and review
Run the repository root `./run-e2e-tests.sh --headless` and `./run-e2e-live-tests.sh --headless`. Gallery paths: `test-results/reports/screenshots/index.html` and `test-results/live/reports/screenshots/index.html`. The Playwright HTML reports continue to include test status, attachments and failure traces. Partial runs only capture pages they exercise; API-only checks do not have browser images.

## Coverage boundaries
These are scenario assertions, not proof of every possible combination or production deployment. Browser tests use mock responses and are not substitutes for authorization or persistence checks. Integrated tests use a disposable schema and mail sink; they do not access production MySQL, real SMTP, cloud storage, physical Android/iOS devices or Flutter UI. The actual Docker/MySQL suite is required before merge/deployment. Existing databases require the documented task-index migration before rollout. See [live test instructions](../e2e-live/README.md).

## Visual review
The web design uses the Tertiary Verify green palette for the public authentication/support/privacy pages,
workspace, cards, fields, actions, and status badges. Mobile directories and lookups show labelled records
with the actual sorting, filtering and action controls retained. Each named gallery screenshot also checks
horizontal viewport boundaries (including modal edges), so screenshots remain useful for visual review.
Review both projects' gallery after a UI change: login/recovery, dashboard, sidebar and task menu, user/profile
dialogs, all lookups, institution wizard, approval and priority pages, reporting, exception routes. The screenshot mask is deliberately neutral and still hides entered passwords.

### Professional screen review

- Public account screens use descriptive feedback headings, error/success/status roles, a consistent field rhythm and uncropped original branding. Support form contacts are labelled, accessible and readable against the dark brand surface; privacy sections retain the existing policy text.
- Profile, supervisor institution confirmation/approval/priority and reporting dialogs use labelled definition grids instead of disabled editing controls. Missing values are explicit and status badges remain distinguishable.
- Registration and campus/course workflows use a compact wizard, consistent field spacing, responsive data cards and retained sorting and pointer actions; lookup forms have the same control dimensions and outlined secondary actions.
- The additional screen-polish spec checks error/recovery messages, support-link contrast, form geometry after dialog entry transitions, and read-only data semantics.
- Review the named desktop and mobile screenshots for each production route. Removed Roma demo routes must show the branded not-found page. Verify the user/role, institution and reporting workflows against the isolated backend as well.

### Latest-action notification policy

All screen-scoped PrimeNG message providers share the latest-notification service.
A newer result replaces the previous toast, even when its text or severity differs.
Repeated messages renew feedback instead of stacking or permanently suppressing it.
Desktop/mobile regressions reproduce a still-visible App Config save followed by
delete, repeated and changed validation errors, dismissal and subsequent saves.
The live lookup CRUD suite checks a single delete toast and removal of prior
success feedback alongside persisted deletion.

### Single card headings

All 13 lookup routes use one editor heading (Add / Edit) and one directory
heading; no redundant nested panel titles. The same rule removes the duplicate
user editor, role dialog, institution creation dialog and priority review
headings, while retaining distinct profile sections and wizard step labels.
Desktop/mobile checks cover the exact heading, card heading counts, editor mode
changes, dialog content and the existing CRUD/approval workflows.

### Course-campus overlay and institution logo

The course editor, institution confirmation and supervisor approval use a
body-mounted campus popover with standalone desktop table / small-screen
record-card styling. Tests verify all address values, no horizontal overflow,
desktop label suppression, mobile labels, sorting and accessible close.
Institution thumbnails remain square with rounded corners and contain the whole
image; resizing and image selection do not change the circular user avatar.
The live suite retains multi-campus persistence and image normalization checks.

### Role selector and profile photo

The user-role dialog uses the School Verify-style multi-select with named role
chips and numeric role IDs. Browser and live tests use the real dropdown to
grant/revoke privileges, cancel a draft, restore the saved selection on reopen,
and reject removing the General user role. The server's authorization and
last-administrator safeguards remain unchanged. The larger circular profile
photo keeps its existing upload validation and persisted image.
Profile and password updates must show only the latest success toast, checked in
both mocked and integrated browser scenarios.

The directory now uses matching rounded-square institution thumbnails and a
building placeholder for missing/generic-person images. Desktop and mobile
tests verify both uploaded images and fallback shapes. The role selector has
a Done action so its overlay remains easy to dismiss on narrow screens,
including after invalid-role feedback changes.

Both priority review variants verify a consistent 16px gap between the
information banner and institution details, with actual approval controls.

### Template cleanup

The real dashboard remains at the home route and uses exactly the same live API calls.
All 13 lookups, users, profile, institution registration, four wizard steps,
approval/priority/investigator pages, login, recovery, support, privacy and
exception screens remain covered. Removed UI-kit, template utilities, mock CRUD,
calendar, timeline, invoice, help, empty, documentation, blocks, and nested demo
menu routes are individually verified to resolve to the branded not-found screen.
Sample data and assets are no longer shipped.
