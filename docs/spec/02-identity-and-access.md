# 2. Identity and access

Who someone is comes from the organisation's identity provider. What they may
see and do comes from DTrack's own role model and the relationships in the
data (projects and teams). All of it is enforced by the server for every
request; the UI only hides what a user can't use.

## 2.1 Identity

<a id="idn-001"></a>**IDN-001** Users MUST sign in through the organisation's OpenID Connect
identity provider. The reference provider is Microsoft Entra ID, single
tenant: the installation is configured with one tenant id and one
application (client) id, and accepts no other tenant.
*Verified by:* [TC-ONB-001](../development/test-cases.md#tc-onb-001) (manual).

<a id="idn-002"></a>**IDN-002** A user's identity on every request MUST be the
`preferred_username` claim of an ID token issued for the configured client,
sent as `Authorization: Bearer <token>`. The value is used verbatim: it is
compared exactly, case included, with the employee's `email`.
*Verified by:* [TC-AUTH-104](../development/test-cases.md#tc-auth-104), [TC-AUTH-106](../development/test-cases.md#tc-auth-106), [TC-AUTH-107](../development/test-cases.md#tc-auth-107).

<a id="idn-003"></a>**IDN-003** A request whose token has an invalid signature, or a signature
not made by the configured tenant's current signing keys, MUST be refused
as unauthenticated (HTTP 401).
*Verified by:* [TC-AUTH-102](../development/test-cases.md#tc-auth-102).

<a id="idn-004"></a>**IDN-004** A request whose valid token names a sign-in name with no employee
MUST be refused, and the refusal MUST be distinguishable by the client as
"unknown user" so the client can start onboarding ([ONB-001](#onb-001)).
*Verified by:* [TC-AUTH-103](../development/test-cases.md#tc-auth-103), [TC-AUTH-107](../development/test-cases.md#tc-auth-107).

<a id="idn-005"></a>**IDN-005** The server MUST check that a token's audience is the configured
client id and its issuer the configured tenant before trusting
`preferred_username` on ordinary requests.
*Verified by:* Not yet verified ([#37](https://github.com/dnk8n/dtrack/issues/37)). *Deviation:* ordinary requests check
the signature only; any token signed by the tenant's keys is accepted ([#8](https://github.com/dnk8n/dtrack/issues/8)).

<a id="idn-006"></a>**IDN-006** The server MUST pick up the identity provider's signing key
rotation without a restart and without accepting tokens signed by keys the
provider no longer publishes for longer than the refresh interval ([OPS-031](08-operations.md#ops-031)).
*Verified by:* [TC-OPS-006](../development/test-cases.md#tc-ops-006), [TC-OPS-011](../development/test-cases.md#tc-ops-011).

<a id="idn-007"></a>**IDN-007 Demo mode.** An implementation MAY offer a *demo mode* for local
development, demonstrations and automated tests, in which tokens are signed
with a shared secret and the sign-in screen accepts any existing employee's
sign-in name without a password. Demo mode MUST be selected explicitly at
build or start time, MUST say on the sign-in screen that it is not for real
data, and MUST NOT be offered by a production deployment. Onboarding
([ONB-001](#onb-001)) is not available in demo mode, since there is no identity provider
token to validate.
*Verified by:* [TC-E2E-001](../development/test-cases.md#tc-e2e-001), [TC-E2E-002](../development/test-cases.md#tc-e2e-002).

## 2.2 Onboarding

<a id="onb-001"></a>**ONB-001** The first time a user signs in with a valid ID token and no
employee exists for their sign-in name, the client MUST be able to call
onboarding with that ID token. The server MUST validate the token itself
(signature against the tenant's published keys, issuer
`https://login.microsoftonline.com/<tenant id>/v2.0`, audience = client id),
then create the employee with role `basic` ([EMP-001](03-records.md#emp-001)). The user then proceeds
without signing in again.
*Verified by:* [TC-ONB-001](../development/test-cases.md#tc-onb-001) (manual), [TC-ONB-101](../development/test-cases.md#tc-onb-101).

<a id="onb-002"></a>**ONB-002** Onboarding MUST be callable without authentication, MUST refuse
an invalid token without creating anything, and MUST work when no user
context exists for the audit log yet.
*Verified by:* [TC-ONB-101](../development/test-cases.md#tc-onb-101), [TC-ONB-002](../development/test-cases.md#tc-onb-002).

<a id="onb-003"></a>**ONB-003** Anyone the identity provider lets sign in to the application is
onboarded. Restricting who may sign in is the identity provider's job
(Entra ID: *Assignment required* on the enterprise application).
*Verified by:* [TC-ONB-001](../development/test-cases.md#tc-onb-001) (manual).

<a id="onb-004"></a>**ONB-004** Onboarding an employee who already exists MUST NOT create a
duplicate. Case variants of a sign-in name are different identities
([IDN-002](#idn-002)).
*Verified by:* [TC-EMP-002](../development/test-cases.md#tc-emp-002). *Deviation:* an employee pre-created with a
different-case username is duplicated on first sign-in ([#83](https://github.com/dnk8n/dtrack/issues/83)).

## 2.3 Roles

<a id="role-001"></a>**ROLE-001** There MUST be exactly these capability tiers:

| Role | Who has it | Grants |
| --- | --- | --- |
| *anonymous* | requests without a token | [ACC-001](#acc-001) only |
| `basic` | every employee, always | log and see their own time; see what their projects and teams show them |
| `pm` | leads of at least one project ([PRIV-001](#priv-001)) | manage their projects ([ACC-024](#acc-024)) |
| `lead` | supervisors ([PRIV-002](#priv-002)) | list all employees for staffing ([ACC-011](#acc-011)); time filters by team in the UI |
| `power` | administrators, granted explicitly ([ROLE-003](#role-003)) | everything, bypassing every visibility rule |

`pm` and `lead` each include `basic`; `power` includes `pm` and `lead`.
*Verified by:* [TC-SCH-005](../development/test-cases.md#tc-sch-005), [TC-SCH-006](../development/test-cases.md#tc-sch-006), [TC-SCH-007](../development/test-cases.md#tc-sch-007).

> Note the distinction: being *a team lead* (leading any team) gives the
> data access in [ACC-050](#acc-050); holding the `lead` *role* additionally requires
> being a supervisor ([DOM-034](01-domain.md#dom-034)). Data access follows relationships; roles
> gate capabilities.

<a id="role-002"></a>**ROLE-002** Every employee MUST hold `basic` from the moment they exist
until they are deleted.
*Verified by:* [TC-EMP-001](../development/test-cases.md#tc-emp-001).

<a id="role-003"></a>**ROLE-003** `power` MUST only be granted or revoked explicitly: by an
operator command run on the server ([OPS-022](08-operations.md#ops-022)), or by a power user setting an
employee's `is_power` flag ([EMP-006](03-records.md#emp-006)). It is never granted automatically and
is not part of a backup ([OPS-043](08-operations.md#ops-043)).
*Verified by:* [TC-EMP-008](../development/test-cases.md#tc-emp-008), [TC-EMP-107](../development/test-cases.md#tc-emp-107), [TC-E2E-050](../development/test-cases.md#tc-e2e-050).

<a id="role-004"></a>**ROLE-004** An employee's current roles MUST be readable by that employee
(`current_employee.roles`, `is_power`) and by anyone who can see the
employee (`employees.roles`). The list holds the roles granted to the employee
directly, ordered `basic`, `pm`, `lead`, `power`, and omits `basic` when the
employee has any other role (so a power user's list is `["power"]`).
*Verified by:* [TC-AUTH-104](../development/test-cases.md#tc-auth-104), [TC-PROJ-102](../development/test-cases.md#tc-proj-102).

## 2.4 Automatic privileges

<a id="priv-001"></a>**PRIV-001** An employee MUST hold `pm` exactly while they lead at least one
project: it is granted when they are made lead of their first project and
revoked when they stop leading their last one (lead removed, or project
deleted).
*Verified by:* [TC-PROJ-001](../development/test-cases.md#tc-proj-001), [TC-PROJ-002](../development/test-cases.md#tc-proj-002), [TC-PROJ-102](../development/test-cases.md#tc-proj-102).

<a id="priv-002"></a>**PRIV-002** An employee MUST hold `lead` exactly while they are a
supervisor ([DOM-034](01-domain.md#dom-034)): granted when a team change makes them one, revoked when
one makes them stop (members removed, team deleted, or they join another
lead's team in that area).
*Verified by:* [TC-TEAM-010](../development/test-cases.md#tc-team-010), [TC-TEAM-011](../development/test-cases.md#tc-team-011).

<a id="priv-003"></a>**PRIV-003** No role other than `power` may grant or revoke roles directly,
or trigger the automatic grant/revoke for an arbitrary employee outside the
record changes in [PRIV-001](#priv-001)/002.
*Verified by:* [TC-SEC-001](../development/test-cases.md#tc-sec-001) (expected to fail). *Deviation:* `basic` can call
the routine that synchronises another employee's `lead` role ([#105](https://github.com/dnk8n/dtrack/issues/105)).

## 2.5 Access

The rules below apply to every signed-in non-power user. **Power users see
and may change everything** ([ROLE-001](#role-001)); the rules don't repeat it. "Lead-of"
is [DOM-033](01-domain.md#dom-033); "PM-of A over B" means A leads a project that B is a member or
lead of (which includes A's co-leads).

### Anonymous

<a id="acc-001"></a>**ACC-001** Without a token, a client MUST be refused (401, or 403 with
the insufficient-privilege code) on every operation of every resource,
except: onboarding ([ONB-002](#onb-002)), reading the favicon ([FAV-001](05-audit-settings-faqs.md#fav-001)), and the API
description ([API-001](06-http-interface.md#api-001)).
*Verified by:* [TC-AUTH-101](../development/test-cases.md#tc-auth-101), [TC-AUTH-105](../development/test-cases.md#tc-auth-105), [TC-AUTH-108](../development/test-cases.md#tc-auth-108), [TC-SCH-008](../development/test-cases.md#tc-sch-008),
[TC-SCH-009](../development/test-cases.md#tc-sch-009), [TC-SCH-010](../development/test-cases.md#tc-sch-010).

### Employees

<a id="acc-010"></a>**ACC-010** A user MUST see exactly these employees: themself; everyone they
are lead-of or PM-of; everyone who is lead-of or PM-of them.
*Verified by:* [TC-AUTH-001](../development/test-cases.md#tc-auth-001), [TC-EMP-104](../development/test-cases.md#tc-emp-104), [TC-RLS-030](../development/test-cases.md#tc-rls-030), [TC-RLS-031](../development/test-cases.md#tc-rls-031).

<a id="acc-011"></a>**ACC-011** Holders of `pm` or `lead` MUST be able to list every employee's
id and username (and nothing else) to staff projects and teams, regardless
of [ACC-010](#acc-010). `basic` users MUST NOT.
*Verified by:* Not yet verified. See [#74](https://github.com/dnk8n/dtrack/issues/74) on how far this goes for newly
joined people.

<a id="acc-012"></a>**ACC-012** Only power users may create or delete employees, change anyone's
roles, or change another employee's profile.
*Verified by:* [TC-EMP-101](../development/test-cases.md#tc-emp-101), [TC-EMP-103](../development/test-cases.md#tc-emp-103), [TC-EMP-105](../development/test-cases.md#tc-emp-105).

<a id="acc-013"></a>**ACC-013** An employee MAY update their own `first_name`, `last_name` and
`position`, and nothing else about themself.
*Verified by:* [TC-EMP-106](../development/test-cases.md#tc-emp-106) (expected to fail). *Deviation:* self-updates are
refused because the update path needs a privilege only power has ([#106](https://github.com/dnk8n/dtrack/issues/106)).

### Projects

<a id="acc-020"></a>**ACC-020** A user MUST see a project when they are a member or lead of it,
or are lead-of any of its members or leads.
*Verified by:* [TC-RLS-010](../development/test-cases.md#tc-rls-010), [TC-RLS-011](../development/test-cases.md#tc-rls-011), [TC-PROJ-104](../development/test-cases.md#tc-proj-104), [TC-PROJ-106](../development/test-cases.md#tc-proj-106).

<a id="acc-021"></a>**ACC-021** Only power users may create a project.
*Verified by:* [TC-RLS-014](../development/test-cases.md#tc-rls-014).

<a id="acc-022"></a>**ACC-022** A project's leads may change its name, description and dates.
Its plain members MUST NOT.
*Verified by:* [TC-RLS-013](../development/test-cases.md#tc-rls-013), [TC-PROJ-103](../development/test-cases.md#tc-proj-103), [TC-RLS-012](../development/test-cases.md#tc-rls-012) and [TC-PROJ-105](../development/test-cases.md#tc-proj-105)
(expected to fail). *Deviation:* any user who can see a project can update
it ([#13](https://github.com/dnk8n/dtrack/issues/13)).

<a id="acc-023"></a>**ACC-023** Only power users may delete a project.
*Verified by:* Not yet verified ([#39](https://github.com/dnk8n/dtrack/issues/39)).

<a id="acc-024"></a>**ACC-024** A project's leads may add and remove its plain members, and
link and unlink areas of work and activities. Only power users may add or
remove a project's leads.
*Verified by:* [TC-PROJ-101](../development/test-cases.md#tc-proj-101) (as power). Lead-side not yet verified ([#39](https://github.com/dnk8n/dtrack/issues/39)).

### Areas of work, activities

<a id="acc-030"></a>**ACC-030** Every signed-in user MUST be able to list all areas of work and
activities. Only power users may create, rename or delete them.
*Verified by:* [TC-AOW-101](../development/test-cases.md#tc-aow-101), [TC-AOW-102](../development/test-cases.md#tc-aow-102), [TC-AOW-103](../development/test-cases.md#tc-aow-103), [TC-ACT-101](../development/test-cases.md#tc-act-101), [TC-ACT-102](../development/test-cases.md#tc-act-102),
[TC-RLS-020](../development/test-cases.md#tc-rls-020), [TC-RLS-021](../development/test-cases.md#tc-rls-021).

<a id="acc-031"></a>**ACC-031** The list of projects shown on an area of work or activity MUST
contain only projects the user can see ([ACC-020](#acc-020)).
*Verified by:* Not yet verified.

### Areas of expertise and teams

<a id="acc-040"></a>**ACC-040** A user MUST see an area of expertise when they lead or are a
member of a team in it. Only power users may create, change or delete areas
of expertise.
*Verified by:* Not yet verified ([#39](https://github.com/dnk8n/dtrack/issues/39)).

<a id="acc-041"></a>**ACC-041** A user MUST see the team membership triples where they are the
lead or the member. (A plain member sees their own membership and their
lead, not their teammates.)
*Verified by:* [TC-RLS-031](../development/test-cases.md#tc-rls-031).

<a id="acc-042"></a>**ACC-042** A team's lead may add members to and remove members from their
own team. Only power users may create a team for someone else, change a
team's area of expertise or lead, or delete a team outright; when a lead
deletes their team, only its members are removed and the team remains
([DOM-031](01-domain.md#dom-031)).
*Verified by:* [TC-TEAM-010](../development/test-cases.md#tc-team-010), [TC-TEAM-011](../development/test-cases.md#tc-team-011). Lead-side not yet verified ([#39](https://github.com/dnk8n/dtrack/issues/39)).

### Time entries

<a id="acc-050"></a>**ACC-050** A user MUST see, create, change and delete exactly the time
entries that are their own or belong to someone they are lead-of. A new or
changed entry MUST belong to the user or to someone they are lead-of.
*Verified by:* [TC-RLS-001](../development/test-cases.md#tc-rls-001), [TC-RLS-002](../development/test-cases.md#tc-rls-002), [TC-RLS-003](../development/test-cases.md#tc-rls-003), [TC-RLS-004](../development/test-cases.md#tc-rls-004), [TC-RLS-005](../development/test-cases.md#tc-rls-005),
[TC-RLS-006](../development/test-cases.md#tc-rls-006), [TC-TT-101](../development/test-cases.md#tc-tt-101), [TC-TT-102](../development/test-cases.md#tc-tt-102), [TC-TT-103](../development/test-cases.md#tc-tt-103), [TC-TT-104](../development/test-cases.md#tc-tt-104).

<a id="acc-051"></a>**ACC-051** A time entry's user MUST be a member or lead of its project.
*Verified by:* Not yet verified ([#41](https://github.com/dnk8n/dtrack/issues/41)). *Deviation:* not enforced ([#12](https://github.com/dnk8n/dtrack/issues/12)).

### FAQs, favicon

<a id="acc-060"></a>**ACC-060** Every signed-in user MUST see published FAQs. Only power users
see unpublished ones, and only power users create, change or delete FAQs.
*Verified by:* [TC-FAQ-001](../development/test-cases.md#tc-faq-001), [TC-FAQ-002](../development/test-cases.md#tc-faq-002), [TC-FAQ-101](../development/test-cases.md#tc-faq-101), [TC-FAQ-102](../development/test-cases.md#tc-faq-102), [TC-FAQ-103](../development/test-cases.md#tc-faq-103),
[TC-FAQ-104](../development/test-cases.md#tc-faq-104).

<a id="acc-070"></a>**ACC-070** Anyone, signed in or not, may read the favicon. Only power users
may set or clear it.
*Verified by:* [TC-FAV-002](../development/test-cases.md#tc-fav-002), [TC-FAV-101](../development/test-cases.md#tc-fav-101).

## 2.6 Cross-cutting security

<a id="sec-001"></a>**SEC-001** Every rule in this chapter MUST be enforced by the server on
every request, whatever the client. Hiding something in the UI is a
convenience, never the control.
*Verified by:* [TC-SCH-004](../development/test-cases.md#tc-sch-004) (every table carries row rules); the API and
database suites exercise every rule without the UI.

<a id="sec-002"></a>**SEC-002** Privileged server routines MUST NOT be steerable through the
caller's object search path or through caller-supplied text that becomes
SQL.
*Verified by:* [TC-ONB-002](../development/test-cases.md#tc-onb-002) (one routine). *Deviations:* [#14](https://github.com/dnk8n/dtrack/issues/14) (search path),
[#94](https://github.com/dnk8n/dtrack/issues/94) (summary parameters).

<a id="sec-003"></a>**SEC-003** The server MUST record which employee made each change
(chapter 5) from the authenticated identity, not from anything the client
sends.
*Verified by:* [TC-SCH-010](../development/test-cases.md#tc-sch-010).
