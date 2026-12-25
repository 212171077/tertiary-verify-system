# Web automation coverage

Scope: all application routes declared by `app-routing.module.ts` and the lazy institution/menu modules. Test real deployed Angular bundles, isolated synthetic API fixtures, desktop Chromium (1920×1080) and Pixel 7 browser emulation. Every run starts fresh per test, with no dependency on test order. See the actual specs for exact assertions.

| Area | Coverage | Spec |
|---|---|---|
| Authentication | Successful & rejected login, logout/session cleanup, first-login password change, password reset submission, support form validation/submission, privacy page, unknown route | 01-auth |
| Dashboard | Cards, task chart, sign-in navigation and assigned task notification | 01-auth, 03-institutions |
| Lookups | All 12 list pages, keyword filtering, create/edit/delete/cancel for 10 implemented editors; News placeholder | 02-lookups |
| Institution lifecycle | Register with invalid/valid data, reload table, edit contact, institution/address/course/confirm wizard, address validation and save, course-to-campus assignment, removal, submit verification, supervisor approves/rejects (reason required), prioritise/de-prioritise | 03-institutions |
| Users and profile | User list/filter, roles editor, create (invalid/valid ID) and delete, edit own profile with validation, password mismatch, image type validation/upload, ADMIN/USER/INV/SPVS menu and denied API response | 04-users-profile |
| Investigation | Admin list/filter/details, investigator feedback validation and save | 05-investigations |
| Existing defects | Desired behavior described by executable expected-failure tests | 01-auth, 06-defects |
| Shell and template routes | Unauthenticated redirect, Not Found, Access Denied, Error, all legacy PrimeNG demo routes; render smoke only, not product behavior (these aren't part of the normal business menu) | 01-auth, 07-routes |

## Known defects

Follow the Poultry Pal convention: expected-failure tests assert correct behavior and call `test.fail` only after reaching the documented defect. A fixed defect causes an unexpected pass, prompting removal of the annotation.

| ID | Existing defect | Evidence / desired outcome |
|---|---|---|
| TV-001 | Password recovery success message is not visible on the recovery form | Real UI invokes forgot_password and receives success, but successMssg is rendered only inside the sign-in branch. Show the outcome on the active form. |
| TV-002 | Repeated confirmation popup instances use the same key | Deleting a lookup can show several Yes/No overlays simultaneously. One action should create exactly one confirmation. CRUD scenarios dismiss or reload before reconfirming, not force-click through UI. |
| TV-003 | Event/faculty deletion appears successful even though no DELETE is sent | Both handlers show a deleted toast, but leave the record in the table and do not call their backend delete endpoints. Implement persistence and verify server errors. |
| TV-004 | The password-strength popup obstructs the Sign In button on mobile | After typing the password, the overlay intercepts the click. A user should be able to click Sign In directly. Other mobile tests dismiss the overlay by keyboard Tab (normal blur), not by force-clicking. |

Candidate TV-005 (intermittent, investigate separately): the final institution submit confirmation clipped outside the mobile viewport and intercepted a pointer click during one full wizard run. A direct-route geometry check did not reproduce it consistently. Wizard submission is tested via native keyboard activation on mobile; no expected-failure marker is used for this candidate.

News is only a placeholder, not an implemented CRUD workflow. Events and Faculties also lack implemented edit forms. This PR intentionally reports those gaps instead of changing product behavior.

## Remaining real-backend and additional scenario coverage

This suite is browser-level with a mocked API. A mocked successful response is not proof of Spring authorization, database constraints, generated JWT validity, or email delivery. Real integration (including all role enforcement, persisted data, password-reset emails, notifications, scheduled jobs, image upload and accreditation edge cases) needs a separate isolated live system: configure Spring Boot for a newly created named test MySQL schema with synthetic lookup/role/user rows and Mailpit, prevent backend egress to real storage/SMTP, use local HTTP, seed per run and tear down only the dedicated test volumes. The checked-in production Dockerfile needs the ignored private SQL dump and application config/certs; Docker is not installed in the validation environment. Never run automation against the production database or use real login credentials. Mobile here is web viewport/touch emulation, not the Flutter application, Android hardware or iOS Safari.

Other lower-priority product scenarios to extend: delete an individual campus/course, accreditation date changes and image upload, report history/reporter/investigator dialogs, user-role changes with real authorization, sorting and pagination beyond the seeded filter cases, API transport failures, token timeout, and layout/accessibility checks. Do not interpret route coverage as exhaustive combinatorial coverage.
