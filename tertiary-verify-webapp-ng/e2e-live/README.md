# Docker-backed live integration tests

This suite tests the actual Angular app, Spring Boot 2.2 / Java 8 backend, MySQL 8 and SMTP delivery to Mailpit. It is separate from the faster mocked browser suite in `../e2e`. Both use desktop Chromium and Pixel 7 mobile browser emulation.

## Run locally

Prerequisites: Docker Engine with Docker Compose v2, Node 22.22.2+ on the 22.x release line (or supported Node 24), free loopback ports 4310 (web) and 8126 (Mailpit), and Playwright's Chromium system dependencies (`npx playwright install --with-deps chromium` from the web directory if needed).

From the **repository root**:

```bash
./run-e2e-live-tests.sh --headless
./run-e2e-live-tests.sh --headless --project=desktop
./run-e2e-live-tests.sh --headless --project=mobile
./run-e2e-live-tests.sh --headless 30-institutions
./run-e2e-live-tests.sh --headless -g "password reset"
E2E_WEB_PORT=4315 E2E_MAIL_PORT=8127 ./run-e2e-live-tests.sh --headless
```

If a desktop display is present, omit `--headless` to watch the browser. Use `E2E_SLOWMO` to adjust the action delay. The runner:
1. Generates a fresh, unguessable Compose project name and run marker.
2. Builds web and backend from the **monorepo source** using the same Angular and Java versions as production, but not the production Dockerfile's private SQL/certificates.
3. Starts an empty, dedicated MySQL schema, real Spring app and Mailpit; waits for schema, seed data and mail readiness.
4. Runs live Playwright with no API mocks; verifies actual HTTP responses, DB rows using a read-only test DB account, and recipient-specific mail received by Mailpit.
5. Captures logs and HTML/JSON reports and tears down only that run's containers and volumes, including on failure or interrupt.

## Test data and safety

- `Dockerfile.e2e` uses separate backend/web build targets so services can start and fail independently, but builds the same source deployed in the combined production image. No production configuration, dumps, certs, keys or Flutter files enter the E2E build context.
- The Angular E2E configuration uses relative same-origin `/api` requests; Nginx proxies to real Spring. Production and development API URLs are unchanged. Playwright refuses requests to any off-origin host.
- MySQL has a fresh `tertiary_verify_e2e` schema and marker created by the official image's initialization script. A test-only Spring EnvironmentPostProcessor verifies the exact URL, schema, user, run marker and allowed SMTP host **before Hibernate runs any DDL**. No real credentials are accepted. The test-only seed/health controller is copied only into the E2E jar, not packaged with production.
- Spring's real mail scheduler stays enabled; Mailpit receives and stores synthetic emails locally. The production SMTP sender is excluded only in the E2E profile. All recipients are fictional `example.invalid` addresses. MySQL, Spring and Mailpit remain exclusively on the internal Docker network with no external egress. Only Nginx also joins a host-access bridge to publish the web and Mailpit HTTP ports to loopback; IP forwarding is disabled and no database or SMTP port is exposed. This avoids Docker dropping port bindings for internal-only containers.
- Seed data includes ADMIN, USER, INV and SPVS users, project-specific password/profile/role/investigation fixtures, lookup rows and synthetic institutions. The test-only schema widens the generated AppConfig code column to accommodate existing long codes and explicitly creates the UserRole join table with an identity ID (Hibernate maps the same table both as a join and as an entity). Production entity mappings and schema are unchanged.
- Tests run serially, mutate unique project-specific fixtures and do not require real farm/school/user data. Password assertions compare numeric row counts for the required MySQL boolean state (not binary BIT values); registration checks wait for the DB row, open task and fresh directory response before applying the UI filter. The registration POST is never repeated. Retries are intentionally disabled as a real DB mutation may have partially succeeded. Re-run the root script for a fresh database.

## Coverage

| Spec | Actual integrated workflows |
|---|---|
| 10-auth | Invalid and valid JWT auth, logout, protected API permissions, first-login change, password recovery & new password email, support form + confirmation mail |
| 20/21-lookups | 13 modules: list, create, update, delete and database checks, including Events, Faculties, News and role denial |
| 30/31-institutions | Registration, campus/course management, safe deletion, image storage, review/reapproval, assigned supervisor/actor checks, invalid-decision atomicity, date/expiry scheduler, all prioritisation outcomes, task replay protection |
| 40/41-users-profile | User registration/edit and welcome mail, role grant/revoke and fresh JWT, own profile/password, UI soft-delete, role constraints, local image persistence and authorization |
| 50/56-investigations | Assigned investigator access, cross-user denial, reporter/investigator details, real repeated feedback/closure, status and history, invalid transitions |
| 11-account-security | Signed-account restrictions for password change, profile, token renewal, temporary password flow and invalid recovery |
| 55-public-reporting | Public accredited directory and course visibility, public report creation, reference tracking, assigned investigation and captured mail |
| 60-dashboard | Real statistics, own task scope and admin-only mail logs, date validation |
| 90-page-gallery | Read-only visual review of public, admin, supervisor, investigator, wizard, lookup and legacy template pages |

**Investigator access regression (TV-LIVE-001):** signed investigator tokens can list only their own open, non-deleted assignments. The suite checks cross-investigator and ordinary-user denials, rejects feedback on another investigator's report, submits assigned feedback through the real UI, and verifies persistence and administrator history.

Both suites now capture named screenshots of every routed page and exercise role-specific product workflows. Real backend tests cover local image storage, expiry boundaries and mobile-client-facing public APIs without editing the Flutter application. This remains scenario-based coverage, not exhaustive validation of every input combination, external service, browser or physical device. No expected-failure markers remain.

## Reports

- `test-results/live/reports/screenshots/index.html` – portable desktop/mobile screenshot gallery; click images for PNGs.
- `test-results/live/reports/html/index.html` (open with `npx playwright show-report ../test-results/live/reports/html` from web directory)
- `test-results/live/reports/results.json`
- `test-results/live/artifacts/` failure screenshots, traces and videos; named review screenshots are attached to HTML.
- `test-results/live/logs/startup.log`, `readiness.log`, `containers.log` and `stack.log` (the Spring logs may contain generated **synthetic** credentials; keep artifacts private).

GitHub Actions runs this separately from the mock suite on pull requests, master pushes and manual dispatch. Never point the script at a running development or production container. If the local Docker daemon is stopped, the runner fails before creating or deleting anything.

The readiness probe checks the Nginx proxy, seeded Spring run/database marker, and Mailpit API separately. On a failure, the runner prints container status and recent stack logs before cleanup. Set `E2E_READY_TIMEOUT_SECONDS=300` for a slow machine (15–600 seconds). To run the readiness regression tests without Docker: `node --test e2e-live/wait-ready.test.mjs`.

The web package uses the security-patched Angular 20 / PrimeNG 20 stack shared with School Verify. Both Docker images and host test setup use Node 22; the runners reinstall dependencies when the package manifest or lockfile changes. Run `npm audit` from the web directory to verify the dependency audit.

**Production upgrade note:** before deploying, follow [the task index migration](../../docs/PR2-institution-task-migration.md) on an authorized backup-tested database. This is not required for disposable E2E schemas. Configure your production reverse proxy to allow an 8 MB request body for JSON-encoded images up to the application’s 5 MiB file limit. No production deployment is performed by the test runner.
