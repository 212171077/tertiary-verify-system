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
| 20-lookups | 10 editing modules: create/update/delete with independent DB checks; Events and Faculties list reads |
| 30-institutions | Admin registration, asynchronous task creation, address/course associations, submit for review, supervisor approval/rejection, notification emails; incomplete submission validation and real protected deletion; prioritisation request and decision |
| 40-users-profile | User registration and welcome email, role update and fresh JWT, profile edit, password update, soft-delete by actual protected API |
| 50-investigations | Admin visibility, real investigator feedback API, persisted status and audit history; expected role-access defect |

**Known live defect TV-LIVE-001:** the investigator’s web menu opens `find_open_reported_institution`, but the controller authorises ADMIN/SPVS and denies INV. The test asserts the desired investigator access and marks only the existing verified 403 as expected failure. Feedback persistence is exercised through the investigator-authorised write endpoint and the administrator’s real history view.

The UI-only suite also covers legacy template routes and documented UI defects. The live suite focuses on functional integrations, not combinatorial or physical-device coverage. Actual institution/user image storage, accreditation date scheduler edge cases and other external/mobile workflows can be added with safe local dependencies and fixtures.

## Reports

- `test-results/live/reports/html/index.html` (open with `npx playwright show-report ../test-results/live/reports/html` from web directory)
- `test-results/live/reports/results.json`
- `test-results/live/artifacts/` failure screenshots, traces and videos; named review screenshots are attached to HTML.
- `test-results/live/logs/startup.log`, `readiness.log`, `containers.log` and `stack.log` (the Spring logs may contain generated **synthetic** credentials; keep artifacts private).

GitHub Actions runs this separately from the mock suite on pull requests, master pushes and manual dispatch. Never point the script at a running development or production container. If the local Docker daemon is stopped, the runner fails before creating or deleting anything.

The readiness probe checks the Nginx proxy, seeded Spring run/database marker, and Mailpit API separately. On a failure, the runner prints container status and recent stack logs before cleanup. Set `E2E_READY_TIMEOUT_SECONDS=300` for a slow machine (15–600 seconds). To run the readiness regression tests without Docker: `node --test e2e-live/wait-ready.test.mjs`.

The web package uses the security-patched Angular 20 / PrimeNG 20 stack shared with School Verify. Both Docker images and host test setup use Node 22; the runners reinstall dependencies when the package manifest or lockfile changes. Run `npm audit` from the web directory to verify the dependency audit.
