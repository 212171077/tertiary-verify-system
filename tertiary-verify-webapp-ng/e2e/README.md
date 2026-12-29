# Tertiary Verify web Playwright tests

Inspired by Poultry Pal Plus's mock-API Playwright suite: build the real Angular app, start a dedicated loopback server, use deterministic synthetic data, run Chromium at desktop and mobile sizes, keep screenshots and traces on failure and attach review screenshots to the HTML report. No Flutter, production server, production database, actual user data, external email or cloud-storage access is required.

## Run

From the repository root:

```bash
./run-e2e-tests.sh                             # headed if a display is available; otherwise headless
./run-e2e-tests.sh --headless                  # both desktop and mobile
./run-e2e-tests.sh --headless --project=mobile
./run-e2e-tests.sh --headless 03-institutions
./run-e2e-tests.sh --headless -g "approve"
./run-e2e-tests.sh --headless 06-defects
```

Prerequisites: Node 22.22.2+ on the 22.x release line (same as the repository Dockerfile), npm, Chromium dependencies (`npx playwright install --with-deps chromium` on Linux when needed). The runner installs npm dependencies and Chromium if necessary, builds the app and starts the server; it never launches the production Dockerfile. `E2E_SLOWMO=1000` controls action speed for a headed run; `E2E_PORT` defaults to 4300. From the web directory, `npm run e2e` runs the same suite, and `npm run e2e:report` opens the HTML report. A previously built app can be tested with `npx playwright test`. Optional `E2E_CHROMIUM_EXECUTABLE` allows an existing Chromium executable (video capture disabled in that mode; screenshots and traces still captured).

## Test isolation & diagnostics

Each Playwright test gets its own browser context and in-memory API fixture. The actual Angular service's API requests are intercepted at the browser-context boundary. All non-local network requests are intercepted or blocked, even when an API is missing; unimplemented calls fail with 501 and are reported as test failures. No production endpoint is ever forwarded. The fixture records request method/path and supports failure simulation; test reports attach the method/path only. Synthetic credentials are valid only in the mock. Tests use actual UI controls, verify rendered records, assert submitted payloads, and check persisted fixture state after refresh. Test server refuses API requests and listens only on loopback; it serves the production build with SPA fallback. The suite checks uncaught browser exceptions and unimplemented endpoints, with expected application defects marked individually as in Poultry Pal.

The server-side permission model and real backend are **not** proved by a mock; role tests cover server-supplied menus and UI response to a denied API. The separate live suite uses real Spring Boot, MySQL and Mailpit with a disposable test schema and synthetic seed data. See [e2e-live/README.md](../e2e-live/README.md) and run the root `./run-e2e-live-tests.sh --headless` script. Never use the production Dockerfile or database with destructive automation. See TEST_PLAN.md for mock-suite gaps and expected defects.

## Artifacts

- `test-results/reports/html/index.html` – interactive report including named review screenshots.
- `test-results/reports/results.json` – machine-readable test outcomes.
- `test-results/artifacts/` – failure screenshots, videos (standard Chromium installation) and traces.

All output is ignored by Git. CI runs on pull requests and pushes to `master`, plus manual dispatch.
