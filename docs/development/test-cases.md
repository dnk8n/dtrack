# Test case catalog

Every automated test references a test case id from this catalog, and every
id here is cited by at least one requirement in the
[specification](../spec/README.md) (both enforced in CI by
[tests/check-test-case-ids.sh](../../tests/check-test-case-ids.sh)). The spec
says *what* the system promises; this catalog says *how each promise is
checked*, in plain language; the automated suites are its executable form. It intentionally lives
in-repo as markdown — reviewable in PRs, greppable, zero extra infrastructure —
rather than in an external test-management system (see
[testing.md](testing.md) for that trade-off).

**Id scheme**: `TC-<AREA>-<NNN>`. Within an area, `0xx` are database-level
cases (pgTAP), `1xx`+ are HTTP/API-level cases, `TC-E2E-*` are browser
journeys, `TC-UI-*` UI unit tests and `TC-OPS-*` operations checks (manual,
the ops suite, or the bundle workflow). Ids are never reused. A journey may be implemented as several serial specs
(`TC-E2E-010a…e`).

**Status values**
- `automated` — implemented and expected to pass
- `xfail` — implemented and expected to **fail**: it documents a genuine bug
  in the application, kept per the testing policy until the bug is fixed
- `manual` — a documented procedure, not automatable in local/CI environments
- `planned` — worth automating, not yet implemented

## Schema & roles (database)

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-sch-001"></a>TC-SCH-001 | All base tables exist in `auth`/`internal` | automated | [00-schema.sql](../../tests/db/00-schema.sql) |
| <a id="tc-sch-002"></a>TC-SCH-002 | All `api` views that PostgREST serves exist | automated | [00-schema.sql](../../tests/db/00-schema.sql) |
| <a id="tc-sch-003"></a>TC-SCH-003 | API entry-point functions exist (`api.onboard`, `pre.request`, `api.timetracking_summary`) | automated | [00-schema.sql](../../tests/db/00-schema.sql) |
| <a id="tc-sch-004"></a>TC-SCH-004 | Row-level security is enabled on `auth.users` and every `internal` table | automated | [00-schema.sql](../../tests/db/00-schema.sql) |
| <a id="tc-sch-005"></a>TC-SCH-005 | Access roles `anon`, `basic`, `pm`, `lead`, `power` exist | automated | [00-schema.sql](../../tests/db/00-schema.sql) |
| <a id="tc-sch-006"></a>TC-SCH-006 | Privilege tiers are cumulative: pm/lead inherit basic, power inherits pm and lead | automated | [00-schema.sql](../../tests/db/00-schema.sql) |
| <a id="tc-sch-007"></a>TC-SCH-007 | `power` bypasses row-level security | automated | [00-schema.sql](../../tests/db/00-schema.sql) |
| <a id="tc-sch-008"></a>TC-SCH-008 | `anon` has no SELECT on data views — API access is opt-in per role | automated | [00-schema.sql](../../tests/db/00-schema.sql) |
| <a id="tc-sch-009"></a>TC-SCH-009 | `anon`'s whole surface: no privilege on any `api`/`pre` table, view, column or sequence; EXECUTE only on `api.favicon`, `api.onboard` and `pre.request`; no usage on `internal`/`auth`; member of no role | automated | [06-anonymous.sql](../../tests/db/06-anonymous.sql) |
| <a id="tc-sch-010"></a>TC-SCH-010 | `pre.request()` skips the user lookup for `anon` (no permission WARNING on anonymous requests) and still sets `cyanaudit.uid` for a signed-in user | automated | [06-anonymous.sql](../../tests/db/06-anonymous.sql) |

## Authentication & onboarding

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-auth-001"></a>TC-AUTH-001 | Membership predicates (`is_project_member`, `is_pm_of`) answer correctly for members and leads | automated | [02-user-management.sql](../../tests/db/02-user-management.sql) |
| <a id="tc-auth-101"></a>TC-AUTH-101 | Anonymous requests to data endpoints are refused | automated | [auth.test.ts](../../tests/api/auth.test.ts) |
| <a id="tc-auth-102"></a>TC-AUTH-102 | A JWT with an invalid signature is rejected with 401 | automated | [auth.test.ts](../../tests/api/auth.test.ts) |
| <a id="tc-auth-103"></a>TC-AUTH-103 | A valid JWT naming a non-existent user is rejected (role does not exist) | automated | [auth.test.ts](../../tests/api/auth.test.ts) |
| <a id="tc-auth-104"></a>TC-AUTH-104 | An authenticated user retrieves themself via `current_employee`, including roles and `is_power` | automated | [auth.test.ts](../../tests/api/auth.test.ts) |
| <a id="tc-auth-105"></a>TC-AUTH-105 | The OpenAPI description is served at the API root | automated | [auth.test.ts](../../tests/api/auth.test.ts) |
| <a id="tc-auth-106"></a>TC-AUTH-106 | A user whose sign-in name (UPN) has capitals is created with that exact email and authenticates as itself | automated | [auth.test.ts](../../tests/api/auth.test.ts) |
| <a id="tc-auth-107"></a>TC-AUTH-107 | Role matching is exact-case: a token whose name differs from the employee email only in case is refused (role does not exist) | automated | [auth.test.ts](../../tests/api/auth.test.ts) |
| <a id="tc-auth-108"></a>TC-AUTH-108 | Without a token, every operation on every endpoint in the OpenAPI description is refused (401/403, `42501`), except onboarding and reading the favicon | automated | [auth.test.ts](../../tests/api/auth.test.ts) |
| <a id="tc-onb-101"></a>TC-ONB-101 | `POST /rpc/onboard` is callable anonymously and rejects invalid id tokens | automated | [auth.test.ts](../../tests/api/auth.test.ts) |
| <a id="tc-onb-002"></a>TC-ONB-002 | `auth.create_user` succeeds under PostgREST's request search_path (`api, public`) with no `cyanaudit.uid`, as in anonymous onboarding ([#70](https://github.com/dnk8n/dtrack/issues/70)) | automated | [02-user-management.sql](../../tests/db/02-user-management.sql) |
| <a id="tc-onb-001"></a>TC-ONB-001 | First login of an unknown Azure user onboards them (role + `auth.users` row) and the SPA proceeds | manual — needs a real Azure id token; verified in staging | — |

## Employees & user management

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-emp-001"></a>TC-EMP-001 | `auth.create_user` creates a NOLOGIN role, grants `basic`, inserts the users row, derives the username from the email | automated | [02-user-management.sql](../../tests/db/02-user-management.sql) |
| <a id="tc-emp-002"></a>TC-EMP-002 | `auth.create_user` upserts: re-creating an existing username updates profile fields without duplicating rows | automated | [02-user-management.sql](../../tests/db/02-user-management.sql) |
| <a id="tc-emp-003"></a>TC-EMP-003 | First/last name default from the dotted email local part | automated | [02-user-management.sql](../../tests/db/02-user-management.sql) |
| <a id="tc-emp-004"></a>TC-EMP-004 | `auth.del_user` rejects anything that is not an application user (unknown emails, system roles such as `power`) | automated | [02-user-management.sql](../../tests/db/02-user-management.sql) |
| <a id="tc-emp-005"></a>TC-EMP-005 | `auth.del_user` drops the role and deletes the users row of an application user | automated | [02-user-management.sql](../../tests/db/02-user-management.sql) |
| <a id="tc-emp-006"></a>TC-EMP-006 | An employee created without an email gets the creating user's email domain | automated | [02-user-management.sql](../../tests/db/02-user-management.sql) |
| <a id="tc-emp-007"></a>TC-EMP-007 | Creating an employee with no email and no caller domain to derive raises an error | automated | [02-user-management.sql](../../tests/db/02-user-management.sql) |
| <a id="tc-emp-008"></a>TC-EMP-008 | A username that is not `FirstName.LastName` (special accounts) is accepted by `auth.create_user`, names default from the local part, and the account can be granted power | automated | [02-user-management.sql](../../tests/db/02-user-management.sql) |
| <a id="tc-emp-101"></a>TC-EMP-101 | A power user can create an employee through `POST /employees` | automated | [employees.test.ts](../../tests/api/employees.test.ts) |
| <a id="tc-emp-102"></a>TC-EMP-102 | A newly created employee can authenticate and see themself | automated | [employees.test.ts](../../tests/api/employees.test.ts) |
| <a id="tc-emp-103"></a>TC-EMP-103 | A basic user cannot create employees | automated | [employees.test.ts](../../tests/api/employees.test.ts) |
| <a id="tc-emp-104"></a>TC-EMP-104 | An unrelated user sees only themself in the employees list | automated | [employees.test.ts](../../tests/api/employees.test.ts) |
| <a id="tc-emp-105"></a>TC-EMP-105 | A power user can update another employee's profile | automated | [employees.test.ts](../../tests/api/employees.test.ts) |
| <a id="tc-emp-107"></a>TC-EMP-107 | A power user can create an account with a non-standard username through the API and promote/demote it to power | automated | [employees.test.ts](../../tests/api/employees.test.ts) |
| <a id="tc-emp-106"></a>TC-EMP-106 | An employee can update their own profile fields | **xfail** — `internal.employees_upsert` writes via `INSERT … ON CONFLICT`, and only `power` has INSERT on `auth.users`, so self-updates 403 despite `update_users_policy` intending them | [employees.test.ts](../../tests/api/employees.test.ts) |

## Projects

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-proj-001"></a>TC-PROJ-001 | Creating a project through `api.projects` with a lead creates membership rows and grants the lead `pm` | automated | [04-role-automation.sql](../../tests/db/04-role-automation.sql) |
| <a id="tc-proj-002"></a>TC-PROJ-002 | Removing a project's lead revokes `pm` when they lead no other project | automated | [04-role-automation.sql](../../tests/db/04-role-automation.sql) |
| <a id="tc-proj-101"></a>TC-PROJ-101 | A project created with lead, member, AoW and activity links reads back with all of them | automated | [projects.test.ts](../../tests/api/projects.test.ts) |
| <a id="tc-proj-102"></a>TC-PROJ-102 | Being made project lead is visible as the `pm` role on `current_employee` | automated | [projects.test.ts](../../tests/api/projects.test.ts) |
| <a id="tc-proj-103"></a>TC-PROJ-103 | The project lead can update their project | automated | [projects.test.ts](../../tests/api/projects.test.ts) |
| <a id="tc-proj-104"></a>TC-PROJ-104 | Unrelated users cannot see the project | automated | [projects.test.ts](../../tests/api/projects.test.ts) |
| <a id="tc-proj-105"></a>TC-PROJ-105 | A non-lead member cannot update the project | **xfail** — `select_projects_policy` lacks `FOR SELECT`, so as a permissive FOR ALL policy it authorizes member updates too (same bug as TC-RLS-012) | [projects.test.ts](../../tests/api/projects.test.ts) |
| <a id="tc-proj-106"></a>TC-PROJ-106 | Members see their project in the list | automated | [projects.test.ts](../../tests/api/projects.test.ts) |

## Teams / areas of expertise

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-team-001"></a>TC-TEAM-001 | A member cannot belong to two teams within one area of expertise | automated | [01-constraints.sql](../../tests/db/01-constraints.sql) |
| <a id="tc-team-002"></a>TC-TEAM-002 | The same member may join teams in different areas of expertise | automated | [01-constraints.sql](../../tests/db/01-constraints.sql) |
| <a id="tc-team-010"></a>TC-TEAM-010 | Upserting a team through `api.aoe_teams` creates hierarchy rows and grants its supervisor `lead` | automated | [04-role-automation.sql](../../tests/db/04-role-automation.sql) |
| <a id="tc-team-011"></a>TC-TEAM-011 | Deleting a team as power removes its rows and revokes `lead` | automated | [04-role-automation.sql](../../tests/db/04-role-automation.sql) |

## Reference data (areas of work, activities)

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-aow-101"></a>TC-AOW-101 | Power can create an area of work | automated | [refdata.test.ts](../../tests/api/refdata.test.ts) |
| <a id="tc-aow-102"></a>TC-AOW-102 | Basic users cannot create areas of work | automated | [refdata.test.ts](../../tests/api/refdata.test.ts) |
| <a id="tc-aow-103"></a>TC-AOW-103 | Areas of work are readable by all authenticated users | automated | [refdata.test.ts](../../tests/api/refdata.test.ts) |
| <a id="tc-act-101"></a>TC-ACT-101 | Power can create an activity | automated | [refdata.test.ts](../../tests/api/refdata.test.ts) |
| <a id="tc-act-102"></a>TC-ACT-102 | Basic users cannot create activities | automated | [refdata.test.ts](../../tests/api/refdata.test.ts) |

## Time tracking

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-tt-001"></a>TC-TT-001 | Durations that are multiples of 15 minutes are accepted (including zero) | automated | [01-constraints.sql](../../tests/db/01-constraints.sql) |
| <a id="tc-tt-002"></a>TC-TT-002 | Durations that are not multiples of 15 minutes are rejected | automated | [01-constraints.sql](../../tests/db/01-constraints.sql) |
| <a id="tc-tt-003"></a>TC-TT-003 | The UI's `"N.NN hrs"` duration format parses to the intended interval | automated | [01-constraints.sql](../../tests/db/01-constraints.sql) |
| <a id="tc-tt-101"></a>TC-TT-101 | A member can log their own time through the API in UI duration format | automated | [timetracking.test.ts](../../tests/api/timetracking.test.ts) |
| <a id="tc-tt-102"></a>TC-TT-102 | A member cannot log time for someone else | automated | [timetracking.test.ts](../../tests/api/timetracking.test.ts) |
| <a id="tc-tt-103"></a>TC-TT-103 | A team lead sees and can log their members' entries | automated | [timetracking.test.ts](../../tests/api/timetracking.test.ts) |
| <a id="tc-tt-104"></a>TC-TT-104 | Outsiders see none of these entries | automated | [timetracking.test.ts](../../tests/api/timetracking.test.ts) |
| <a id="tc-tt-105"></a>TC-TT-105 | The API rejects durations that are not multiples of 15 minutes | automated | [timetracking.test.ts](../../tests/api/timetracking.test.ts) |

## Row-level security (cross-cutting)

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-rls-001"></a>TC-RLS-001 | Members see only their own time trackings | automated | [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-rls-002"></a>TC-RLS-002 | Members cannot insert time trackings for others | automated | [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-rls-003"></a>TC-RLS-003 | Writes through `api.time_trackings` respect RLS and parse the UI duration format | automated | [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-rls-004"></a>TC-RLS-004 | Team leads see their members' time trackings | automated | [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-rls-005"></a>TC-RLS-005 | Team leads can log time for their members | automated | [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-rls-006"></a>TC-RLS-006 | Outsiders see no time trackings of others | automated | [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-rls-010"></a>TC-RLS-010 | Outsiders cannot see a project they don't belong to | automated | [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-rls-011"></a>TC-RLS-011 | Members see their own project | automated | [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-rls-012"></a>TC-RLS-012 | Non-lead members cannot update the project | **xfail** — see TC-PROJ-105 | [projects.test.ts](../../tests/api/projects.test.ts), [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-rls-013"></a>TC-RLS-013 | Project leads can update their project | automated | [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-rls-014"></a>TC-RLS-014 | Non-power users cannot create brand-new projects | automated | [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-rls-020"></a>TC-RLS-020 | Basic users cannot create reference data | automated | [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-rls-021"></a>TC-RLS-021 | Power users can create reference data | automated | [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-rls-030"></a>TC-RLS-030 | Unrelated users see only themselves in `auth.users` | automated | [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-rls-031"></a>TC-RLS-031 | Members also see their team lead | automated | [03-rls.sql](../../tests/db/03-rls.sql) |

## FAQs

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-faq-001"></a>TC-FAQ-001 | Only published FAQs are visible to regular users (database level) | automated | [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-faq-002"></a>TC-FAQ-002 | Regular users cannot create FAQs (database level) | automated | [03-rls.sql](../../tests/db/03-rls.sql) |
| <a id="tc-faq-101"></a>TC-FAQ-101 | Power can create published and draft FAQs | automated | [faqs.test.ts](../../tests/api/faqs.test.ts) |
| <a id="tc-faq-102"></a>TC-FAQ-102 | Basic users see only published FAQs | automated | [faqs.test.ts](../../tests/api/faqs.test.ts) |
| <a id="tc-faq-103"></a>TC-FAQ-103 | Basic users cannot create FAQs | automated | [faqs.test.ts](../../tests/api/faqs.test.ts) |
| <a id="tc-faq-104"></a>TC-FAQ-104 | Power sees drafts too | automated | [faqs.test.ts](../../tests/api/faqs.test.ts) |

## Site settings (favicon)

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-fav-001"></a>TC-FAV-001 | `internal.favicon` and `api.favicon` / `api.set_favicon` / `api.clear_favicon` exist | automated | [07-favicon.sql](../../tests/db/07-favicon.sql) |
| <a id="tc-fav-002"></a>TC-FAV-002 | Anyone (including `anon`) can read the favicon; only `power` can set or clear it, and `basic` cannot write the table directly | automated | [06-anonymous.sql](../../tests/db/06-anonymous.sql), [07-favicon.sql](../../tests/db/07-favicon.sql) |
| <a id="tc-fav-003"></a>TC-FAV-003 | With no custom favicon, `api.favicon()` raises `PT404` (HTTP 404) | automated | [07-favicon.sql](../../tests/db/07-favicon.sql) |
| <a id="tc-fav-004"></a>TC-FAV-004 | A power user uploads a PNG; its type is derived from the file signature and the bytes read back unchanged | automated | [07-favicon.sql](../../tests/db/07-favicon.sql) |
| <a id="tc-fav-005"></a>TC-FAV-005 | An ICO upload replaces the PNG; there is only ever one favicon row | automated | [07-favicon.sql](../../tests/db/07-favicon.sql) |
| <a id="tc-fav-006"></a>TC-FAV-006 | SVG or other non-PNG/ICO files, files over 64 KiB, and invalid base64 are refused | automated | [07-favicon.sql](../../tests/db/07-favicon.sql) |
| <a id="tc-fav-007"></a>TC-FAV-007 | The image bytes are excluded from the Cyan Audit log | automated | [07-favicon.sql](../../tests/db/07-favicon.sql) |
| <a id="tc-fav-101"></a>TC-FAV-101 | Over HTTP, basic users (403) and anonymous callers (401) cannot set or clear the favicon | automated | [favicon.test.ts](../../tests/api/favicon.test.ts) |
| <a id="tc-fav-102"></a>TC-FAV-102 | An uploaded PNG or ICO is served anonymously by `GET /rpc/favicon` with the matching Content-Type | automated | [auth.test.ts](../../tests/api/auth.test.ts), [favicon.test.ts](../../tests/api/favicon.test.ts) |
| <a id="tc-fav-103"></a>TC-FAV-103 | Bad uploads (SVG, over 64 KiB, not base64) get 400 and leave the current favicon untouched | automated | [favicon.test.ts](../../tests/api/favicon.test.ts) |
| <a id="tc-fav-104"></a>TC-FAV-104 | Clearing the favicon makes `GET /rpc/favicon` answer 404 again | automated | [favicon.test.ts](../../tests/api/favicon.test.ts) |

## Dashboard plots

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-plot-101"></a>TC-PLOT-101 | `duration_calendar` aggregates a user's entries | automated | [timetracking.test.ts](../../tests/api/timetracking.test.ts) |
| <a id="tc-plot-102"></a>TC-PLOT-102 | The `timetracking_summary` RPC responds for the calling user | automated | [timetracking.test.ts](../../tests/api/timetracking.test.ts) |
| <a id="tc-plot-001"></a>TC-PLOT-001 | `timetracking_summary` totals equal the sum of the underlying entries across zoom levels | planned — pgTAP | — |

## UI ↔ API contract

The PostgREST features `@raphiniert/ra-data-postgrest` and the UI's queries
rely on; they must keep working across PostgREST upgrades.

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-api-201"></a>TC-API-201 | Column aliasing via `select=id,name:username` | automated | [contract.test.ts](../../tests/api/contract.test.ts) |
| <a id="tc-api-202"></a>TC-API-202 | JSONB containment filters on embedded relations (`areas_of_work=cs.[{"id":N}]`) | automated | [contract.test.ts](../../tests/api/contract.test.ts) |
| <a id="tc-api-203"></a>TC-API-203 | Exact counts via `Prefer: count=exact` (Content-Range) | automated | [contract.test.ts](../../tests/api/contract.test.ts) |
| <a id="tc-api-204"></a>TC-API-204 | Ordering by nested JSONB fields (`order=user->name.asc`) | automated | [contract.test.ts](../../tests/api/contract.test.ts) |
| <a id="tc-api-205"></a>TC-API-205 | `Prefer: return=representation` returns the created row, with its generated id | automated | [contract.test.ts](../../tests/api/contract.test.ts) |
| <a id="tc-api-206"></a>TC-API-206 | JSONB arrow filters used by list filters (`user->>id=eq.N`) | automated | [contract.test.ts](../../tests/api/contract.test.ts) |
| <a id="tc-api-207"></a>TC-API-207 | Creates made the way the data provider makes them (single-object `Accept`, `return=representation`) return the generated id for areas of work, activities, AoEs, projects and time trackings (react-admin 5 rejects a create without one) | automated | [contract.test.ts](../../tests/api/contract.test.ts), [helpers.ts](../../tests/api/helpers.ts) |

## Security posture

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-sec-001"></a>TC-SEC-001 | `internal.aoe_teams_grant_or_revoke_privs` is not executable by `basic` | **xfail** — it currently is (SECURITY DEFINER; flagged `TODO: potentially insecure` in the source) | [05-security-observations.sql](../../tests/db/05-security-observations.sql) |

## End-to-end journeys (browser)

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-e2e-001"></a>TC-E2E-001 | The power user logs in via the demo login, sees the navigation, and can log out | automated | [auth.spec.ts](../../tests/e2e/auth.spec.ts) |
| <a id="tc-e2e-002"></a>TC-E2E-002 | An unknown user cannot reach the workspace | automated | [auth.spec.ts](../../tests/e2e/auth.spec.ts) |
| <a id="tc-e2e-010"></a>TC-E2E-010 | Core journey (serial specs a–e): create AoW → activity → project (linked, with manager) → log time through the cascading selects → entry appears in the list | automated | [journey.spec.ts](../../tests/e2e/journey.spec.ts) |
| <a id="tc-e2e-020"></a>TC-E2E-020 | The dashboard renders for a user with data | automated | [journey.spec.ts](../../tests/e2e/journey.spec.ts) |
| <a id="tc-e2e-021"></a>TC-E2E-021 | The dashboard sunburst zooms into an arc on click and back out on a centre click, without page errors | automated | [journey.spec.ts](../../tests/e2e/journey.spec.ts) |
| <a id="tc-e2e-050"></a>TC-E2E-050 | Non-standard usernames (serial specs a–b): the employee form warns that the username is not `FirstName.LastName` but still saves; such an account can be created and promoted to power | automated | [employees.spec.ts](../../tests/e2e/employees.spec.ts) |
| <a id="tc-e2e-030"></a>TC-E2E-030 | Role-based UI: a plain member does not see other employees' entries or admin-only actions | planned — needs multi-user browser personas | — |
| <a id="tc-e2e-040"></a>TC-E2E-040 | FAQ lifecycle through the UI: create draft, publish, verify member visibility | planned | — |
| <a id="tc-e2e-070"></a>TC-E2E-070 | The UI serves the app for app routes, but missing files (`/wp-login.php`, `/backup.sql`) and hidden paths (`/.env`, `/.git/HEAD`) are real 404s, not the app | automated | [static.spec.ts](../../tests/e2e/static.spec.ts) |
| <a id="tc-e2e-060"></a>TC-E2E-060 | A power user uploads a favicon on the Settings page, the UI serves it at `/favicon.png`, and Restore default brings back the built-in one | automated | [favicon.spec.ts](../../tests/e2e/favicon.spec.ts) |
| <a id="tc-e2e-061"></a>TC-E2E-061 | Fetching `/favicon.png` anonymously, opening Settings and uploading a favicon as the power user log no `WARNING` or `permission denied` lines in the postgres log (anonymous requests run `pre.request()` as `anon`) | automated | [06-anonymous.sql](../../tests/db/06-anonymous.sql), [favicon.spec.ts](../../tests/e2e/favicon.spec.ts) |
| <a id="tc-e2e-062"></a>TC-E2E-062 | After an upload, the tab icon is the uploaded favicon after a reload and in a new tab, even in a browser that cached the built-in one earlier | automated | [favicon.spec.ts](../../tests/e2e/favicon.spec.ts) |

## UI unit level

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-ui-001"></a>TC-UI-001 | CSV export mapping and id generation in `dtrack/ui/src/utils/utils.tsx` behave as specified | planned | — |
| <a id="tc-ui-002"></a>TC-UI-002 | Date-range helpers in `utils/Dropdowns.tsx` compute correct default ranges per granularity | planned | — |
| <a id="tc-ui-003"></a>TC-UI-003 | The sunburst chart draws its rings and centre total, zooms in on an arc with children and out on the centre, ignores leaf clicks, shows the hover tooltip, shortens long labels and redraws once on new data | automated | [SunburstZoomChart.test.tsx](../../dtrack/ui/src/charts/SunburstChart/SunburstZoomChart.test.tsx) |
| <a id="tc-ui-004"></a>TC-UI-004 | The production bundle of the sunburst chart keeps d3-transition, which the zoom needs | automated | [bundle.test.ts](../../dtrack/ui/src/charts/SunburstChart/bundle.test.ts) |

## Operational procedures

| Id | Test case | Status | Implemented in |
| --- | --- | --- | --- |
| <a id="tc-ops-001"></a>TC-OPS-001 | A production backup restores onto a fresh instance and the app works against it | manual — [backup-restore.md](../operations/backup-restore.md) section 2; the automated round trip is TC-OPS-002 to TC-OPS-006 | — |
| <a id="tc-ops-002"></a>TC-OPS-002 | `ops backup` writes one `dtrack-<UTC>.tar` (mode 640) holding the data dump and the audit log | automated (ops suite) | [run-ops-tests.sh](../../tests/run-ops-tests.sh) |
| <a id="tc-ops-003"></a>TC-OPS-003 | `ops restore` refuses a database that already has users | automated (ops suite) | [run-ops-tests.sh](../../tests/run-ops-tests.sh) |
| <a id="tc-ops-004"></a>TC-OPS-004 | Wipe, `ops init`, `ops restore`: the same users, their roles recreated, and the audit history kept | automated (ops suite) | [run-ops-tests.sh](../../tests/run-ops-tests.sh) |
| <a id="tc-ops-005"></a>TC-OPS-005 | `ops power-user` grants power after a restore | automated (ops suite) | [run-ops-tests.sh](../../tests/run-ops-tests.sh) |
| <a id="tc-ops-006"></a>TC-OPS-006 | `ops rotate-keys` writes the tenant's keys (mode 600, PostgREST's uid), and a second run reports them unchanged | automated (ops suite) | [run-ops-tests.sh](../../tests/run-ops-tests.sh) |
| <a id="tc-ops-007"></a>TC-OPS-007 | The release bundle verifies, and `install.sh` creates `.env`, `acme.json`, the backup directory and the cron file with the right modes | automated (bundle workflow) | [bundle.yml](../../.github/workflows/bundle.yml) |
| <a id="tc-ops-008"></a>TC-OPS-008 | Re-running `install.sh` (an upgrade) leaves `.env` untouched and replaces the cron file, with GNU and Rust coreutils | automated (bundle workflow) | [bundle.yml](../../.github/workflows/bundle.yml) |
| <a id="tc-ops-009"></a>TC-OPS-009 | `install.sh` refuses a `.env` with an empty or missing required value, the template's `HOST`, or a tenant domain instead of a GUID | automated (bundle workflow) | [bundle.yml](../../.github/workflows/bundle.yml) |
| <a id="tc-ops-010"></a>TC-OPS-010 | On the installed stack: `ops init` (fetching the keys), `ops status`, `ops power-user`, `ops backup` (mode 640, backup group) | automated (bundle workflow) | [bundle.yml](../../.github/workflows/bundle.yml) |
| <a id="tc-ops-011"></a>TC-OPS-011 | On the installed stack: `ops rotate-keys` with changed keys tells PostgREST to reload, and it does | automated (bundle workflow) | [bundle.yml](../../.github/workflows/bundle.yml) |
