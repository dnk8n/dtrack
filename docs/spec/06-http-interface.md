# 6. HTTP interface

The reference binding of chapters 1–5 to HTTP. The web app (chapter 7) and
any integration use it. Its conventions are those of
[PostgREST](https://postgrest.org) 12+, because the reference UI's data
provider speaks that dialect; an alternative implementation must speak the
same subset ([API-010](#api-010)) to work with the reference UI.

## 6.1 Basics

<a id="api-001"></a>**API-001** The API MUST be served under one base URI (servers:
`https://<HOST>/api`; local: `http://localhost:3000`). `GET <base>/` MUST
return an OpenAPI description of every resource, without authentication.
*Verified by:* [TC-AUTH-105](../development/test-cases.md#tc-auth-105), [TC-AUTH-108](../development/test-cases.md#tc-auth-108).

<a id="api-002"></a>**API-002** Requests authenticate with `Authorization: Bearer <ID token>`
([IDN-002](02-identity-and-access.md#idn-002)). Bodies are JSON. Resources are named collections; routines are
under `/rpc/<name>`. Every resource and routine in section 6.2 MUST exist.
*Verified by:* [TC-AUTH-104](../development/test-cases.md#tc-auth-104), [TC-SCH-002](../development/test-cases.md#tc-sch-002), [TC-SCH-003](../development/test-cases.md#tc-sch-003).

## 6.2 Resources

| Resource | Methods | Who (chapter 2) | Representation |
| --- | --- | --- | --- |
| `employees` | GET, POST, PATCH, DELETE | [ACC-010](02-identity-and-access.md#acc-010)–013 | `id`, `username`, `email`, `first_name`, `last_name`, `position`, `roles` (array or null), `is_power`, `member_of_projects` / `lead_of_projects` (`{id,name}` arrays or null), `member_of_project_ids` / `lead_of_project_ids` (arrays), `member_of_teams` / `lead_of_teams` (`{id,name}` arrays), `member_of_team_ids` / `lead_of_team_ids` (arrays of team ids) |
| `current_employee` | GET | every user | as `employees`, exactly one row: the caller |
| `all_employees` | GET | [ACC-011](02-identity-and-access.md#acc-011) | `id`, `username` |
| `projects` | GET, POST, PATCH, DELETE | [ACC-020](02-identity-and-access.md#acc-020)–024 | `id`, `name`, `description`, `start_date`, `end_date`, `leads` / `members` / `activities` / `areas_of_work` (`{id,name}` arrays or null), `lead_ids` / `member_ids` / `activity_ids` / `aow_ids` (arrays) |
| `areas_of_work` | GET, POST, PATCH, DELETE | [ACC-030](02-identity-and-access.md#acc-030) | `id`, `name`, `projects` (`{id,name}` array or null), `project_ids` |
| `activities` | GET, POST, PATCH, DELETE | [ACC-030](02-identity-and-access.md#acc-030) | `id`, `name`, `description`, `projects`, `project_ids` |
| `areas_of_expertise` | GET, POST, PATCH, DELETE | [ACC-040](02-identity-and-access.md#acc-040) | `id`, `name`, `description`, `supervisors` (`{id,name}` array or null), `supervisor_ids` |
| `aoe_teams` | GET, POST, PATCH, DELETE | [ACC-041](02-identity-and-access.md#acc-041)–042 | `id` (text, [DOM-030](01-domain.md#dom-030)), `name` ([TEAM-005](03-records.md#team-005)), `aoe`, `supervisor`, `lead` (`{id,name}`), `members` (`{id,name}` array or null), `member_ids` |
| `time_trackings` | GET, POST, PATCH, DELETE | [ACC-050](02-identity-and-access.md#acc-050) | `id`, `date`, `duration` ([TT-005](04-time-and-reporting.md#tt-005)), `description`, `user`, `project`, `activity`, `aow` (`{id,name}`), `aoe_team_ids` ([TT-006](04-time-and-reporting.md#tt-006)) |
| `faqs` | GET, POST, PATCH, DELETE | [ACC-060](02-identity-and-access.md#acc-060) | `id`, `priority`, `question`, `answer`, `is_published` |
| `duration_calendar` | GET | [ACC-050](02-identity-and-access.md#acc-050) | [RPT-010](04-time-and-reporting.md#rpt-010) |

| Routine | Method | Who | Contract |
| --- | --- | --- | --- |
| `/rpc/onboard` | POST `{"id_token": "…"}` | anyone | [ONB-001](02-identity-and-access.md#onb-001); answers `{"status":"success","message":…}` |
| `/rpc/timetracking_summary` | GET or POST | every user | [RPT-001](04-time-and-reporting.md#rpt-001)–008 |
| `/rpc/timetracking_summary_export` | GET or POST | every user | [RPT-011](04-time-and-reporting.md#rpt-011) |
| `/rpc/daterange_active` | GET or POST `dims` | every user | [RPT-012](04-time-and-reporting.md#rpt-012) (`id`, `dimensions`, `years`, `months`, `weeks`, `days`) |
| `/rpc/favicon` | GET | anyone | [FAV-001](05-audit-settings-faqs.md#fav-001); the image bytes with their `Content-Type` |
| `/rpc/set_favicon` | POST `{"image": "<base64>"}` | power | [FAV-002](05-audit-settings-faqs.md#fav-002)–004; answers `{"media_type", "bytes"}` |
| `/rpc/clear_favicon` | POST | power | [FAV-004](05-audit-settings-faqs.md#fav-004) |

<a id="api-003"></a>**API-003** Writes MUST accept the representation's relationship fields as
input: the `*_ids` arrays (projects, employees, teams) and the `{id,…}`
objects (`time_trackings.user`, `.project`, `.activity`, `.aow`;
`aoe_teams.aoe`, `.lead`). Read-only aggregate fields (`leads`, `members`,
`roles`, names inside objects) are ignored on write.
*Verified by:* [TC-PROJ-101](../development/test-cases.md#tc-proj-101), [TC-TT-101](../development/test-cases.md#tc-tt-101), [TC-TEAM-010](../development/test-cases.md#tc-team-010), [TC-EMP-101](../development/test-cases.md#tc-emp-101).

<a id="api-004"></a>**API-004** Empty relationship arrays are `[]` in the `*_ids` fields; the
matching `{id,name}` field MAY be null when empty (as listed above).
*Verified by:* [TC-PROJ-101](../development/test-cases.md#tc-proj-101).

## 6.3 Query features the UI depends on

<a id="api-010"></a>**API-010** Collections MUST support, on any field of the representation:

| Feature | Example | Test |
| --- | --- | --- |
| Column selection and renaming | `select=id,name:username` | [TC-API-201](../development/test-cases.md#tc-api-201) |
| Equality and comparison filters | `id=eq.5`, `date=gte.2026-01-01`, `date=lte.…` | [TC-API-206](../development/test-cases.md#tc-api-206) |
| Pattern filter, case-insensitive | `description=ilike.*report*` | [TC-API-206](../development/test-cases.md#tc-api-206) |
| Membership filter | `id=in.(1,2,3)` | [TC-API-206](../development/test-cases.md#tc-api-206) |
| Filter on a field inside a JSON object | `user->>id=eq.12` | [TC-API-206](../development/test-cases.md#tc-api-206) |
| JSON containment | `areas_of_work=cs.[{"id":3}]`, `aoe_team_ids=cs.["00030012"]` | [TC-API-202](../development/test-cases.md#tc-api-202) |
| Ordering, including by a field inside a JSON object | `order=user->name.asc` | [TC-API-204](../development/test-cases.md#tc-api-204) |
| Pagination | `limit`/`offset`, or `Range` headers | [TC-API-203](../development/test-cases.md#tc-api-203) |
| Exact total count | `Prefer: count=exact` → `Content-Range: 0-24/123` | [TC-API-203](../development/test-cases.md#tc-api-203) |
| Created record in the response | `Prefer: return=representation`, single-object `Accept` | [TC-API-205](../development/test-cases.md#tc-api-205), [TC-API-207](../development/test-cases.md#tc-api-207) |

Routine parameters are passed as query parameters on GET (arrays as
`{a,b}`), and routine results accept the same filters and ordering
(for example `daterange=cs.[2026-03-01,2026-04-01)` on the summary).
*Verified by:* [TC-API-201](../development/test-cases.md#tc-api-201), [TC-API-202](../development/test-cases.md#tc-api-202), [TC-API-203](../development/test-cases.md#tc-api-203), [TC-API-204](../development/test-cases.md#tc-api-204), [TC-API-205](../development/test-cases.md#tc-api-205),
[TC-API-206](../development/test-cases.md#tc-api-206), [TC-API-207](../development/test-cases.md#tc-api-207).

## 6.4 Errors

<a id="api-020"></a>**API-020** Errors MUST use these statuses, with a JSON body carrying a
`code` and a human-readable `message`:

| Situation | Status | `code` |
| --- | --- | --- |
| No token where one is required | 401 | `42501` |
| Invalid token (signature, expiry) | 401 | |
| Valid token, unknown user ([IDN-004](02-identity-and-access.md#idn-004)) | 400 or 401; `message` contains `role "<sign-in name>" does not exist` | |
| Not permitted (grant or row rule) | 403, or the write affects no rows | `42501` when refused |
| Check constraint violated ([TT-002](04-time-and-reporting.md#tt-002)) | 400 | `23514` |
| Unique name taken ([DOM-001](01-domain.md#dom-001)) | 409 | `23505` |
| Referenced record missing, or still referenced on delete ([DOM-004](01-domain.md#dom-004)) | 409 | `23503` |
| Invalid input to a routine ([FAV-003](05-audit-settings-faqs.md#fav-003)) | 400 | `22023` |
| Favicon not set ([FAV-001](05-audit-settings-faqs.md#fav-001)) | 404 | |

A row rule that hides a record makes reads omit it and updates/deletes of it
affect nothing (an empty success), rather than revealing that it exists.
*Verified by:* [TC-AUTH-102](../development/test-cases.md#tc-auth-102), [TC-AUTH-103](../development/test-cases.md#tc-auth-103), [TC-AUTH-108](../development/test-cases.md#tc-auth-108), [TC-TT-105](../development/test-cases.md#tc-tt-105),
[TC-FAV-101](../development/test-cases.md#tc-fav-101), [TC-FAV-103](../development/test-cases.md#tc-fav-103), [TC-RLS-012](../development/test-cases.md#tc-rls-012).
