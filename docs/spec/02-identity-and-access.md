# 2. Identity and access

Who someone is comes from the organisation's identity provider. What they may
see and do comes from DTrack's own role model and the relationships in the
data (projects and teams). All of it is enforced by the server for every
request; the UI only hides what a user can't use.

## 2.1 Identity

**IDN-001** Users MUST sign in through the organisation's OpenID Connect
identity provider. The reference provider is Microsoft Entra ID, single
tenant: the installation is configured with one tenant id and one
application (client) id, and accepts no other tenant.
*Verified by:* TC-ONB-001 (manual).

**IDN-002** A user's identity on every request MUST be the
`preferred_username` claim of an ID token issued for the configured client,
sent as `Authorization: Bearer <token>`. The value is used verbatim: it is
compared exactly, case included, with the employee's `email`.
*Verified by:* TC-AUTH-104, TC-AUTH-106, TC-AUTH-107.

**IDN-003** A request whose token has an invalid signature, or a signature
not made by the configured tenant's current signing keys, MUST be refused
as unauthenticated (HTTP 401).
*Verified by:* TC-AUTH-102.

**IDN-004** A request whose valid token names a sign-in name with no employee
MUST be refused, and the refusal MUST be distinguishable by the client as
"unknown user" so the client can start onboarding (ONB-001).
*Verified by:* TC-AUTH-103, TC-AUTH-107.

**IDN-005** The server MUST check that a token's audience is the configured
client id and its issuer the configured tenant before trusting
`preferred_username` on ordinary requests.
*Verified by:* Not yet verified (#37). *Deviation:* ordinary requests check
the signature only; any token signed by the tenant's keys is accepted (#8).

**IDN-006** The server MUST pick up the identity provider's signing key
rotation without a restart and without accepting tokens signed by keys the
provider no longer publishes for longer than the refresh interval (OPS-031).
*Verified by:* TC-OPS-006, TC-OPS-011.

**IDN-007 Demo mode.** An implementation MAY offer a *demo mode* for local
development, demonstrations and automated tests, in which tokens are signed
with a shared secret and the sign-in screen accepts any existing employee's
sign-in name without a password. Demo mode MUST be selected explicitly at
build or start time, MUST say on the sign-in screen that it is not for real
data, and MUST NOT be offered by a production deployment. Onboarding
(ONB-001) is not available in demo mode, since there is no identity provider
token to validate.
*Verified by:* TC-E2E-001, TC-E2E-002.

## 2.2 Onboarding

**ONB-001** The first time a user signs in with a valid ID token and no
employee exists for their sign-in name, the client MUST be able to call
onboarding with that ID token. The server MUST validate the token itself
(signature against the tenant's published keys, issuer
`https://login.microsoftonline.com/<tenant id>/v2.0`, audience = client id),
then create the employee with role `basic` (EMP-001). The user then proceeds
without signing in again.
*Verified by:* TC-ONB-001 (manual), TC-ONB-101.

**ONB-002** Onboarding MUST be callable without authentication, MUST refuse
an invalid token without creating anything, and MUST work when no user
context exists for the audit log yet.
*Verified by:* TC-ONB-101, TC-ONB-002.

**ONB-003** Anyone the identity provider lets sign in to the application is
onboarded. Restricting who may sign in is the identity provider's job
(Entra ID: *Assignment required* on the enterprise application).
*Verified by:* TC-ONB-001 (manual).

**ONB-004** Onboarding an employee who already exists MUST NOT create a
duplicate. Case variants of a sign-in name are different identities
(IDN-002).
*Verified by:* TC-EMP-002. *Deviation:* an employee pre-created with a
different-case username is duplicated on first sign-in (#83).

## 2.3 Roles

**ROLE-001** There MUST be exactly these capability tiers:

| Role | Who has it | Grants |
| --- | --- | --- |
| *anonymous* | requests without a token | ACC-001 only |
| `basic` | every employee, always | log and see their own time; see what their projects and teams show them |
| `pm` | leads of at least one project (PRIV-001) | manage their projects (ACC-024) |
| `lead` | supervisors (PRIV-002) | list all employees for staffing (ACC-011); time filters by team in the UI |
| `power` | administrators, granted explicitly (ROLE-003) | everything, bypassing every visibility rule |

`pm` and `lead` each include `basic`; `power` includes `pm` and `lead`.
*Verified by:* TC-SCH-005, TC-SCH-006, TC-SCH-007.

> Note the distinction: being *a team lead* (leading any team) gives the
> data access in ACC-050; holding the `lead` *role* additionally requires
> being a supervisor (DOM-034). Data access follows relationships; roles
> gate capabilities.

**ROLE-002** Every employee MUST hold `basic` from the moment they exist
until they are deleted.
*Verified by:* TC-EMP-001.

**ROLE-003** `power` MUST only be granted or revoked explicitly: by an
operator command run on the server (OPS-022), or by a power user setting an
employee's `is_power` flag (EMP-006). It is never granted automatically and
is not part of a backup (OPS-043).
*Verified by:* TC-EMP-008, TC-EMP-107, TC-E2E-050.

**ROLE-004** An employee's current roles MUST be readable by that employee
(`current_employee.roles`, `is_power`) and by anyone who can see the
employee (`employees.roles`). The list holds the roles granted to the employee
directly, ordered `basic`, `pm`, `lead`, `power`, and omits `basic` when the
employee has any other role (so a power user's list is `["power"]`).
*Verified by:* TC-AUTH-104, TC-PROJ-102.

## 2.4 Automatic privileges

**PRIV-001** An employee MUST hold `pm` exactly while they lead at least one
project: it is granted when they are made lead of their first project and
revoked when they stop leading their last one (lead removed, or project
deleted).
*Verified by:* TC-PROJ-001, TC-PROJ-002, TC-PROJ-102.

**PRIV-002** An employee MUST hold `lead` exactly while they are a
supervisor (DOM-034): granted when a team change makes them one, revoked when
one makes them stop (members removed, team deleted, or they join another
lead's team in that area).
*Verified by:* TC-TEAM-010, TC-TEAM-011.

**PRIV-003** No role other than `power` may grant or revoke roles directly,
or trigger the automatic grant/revoke for an arbitrary employee outside the
record changes in PRIV-001/002.
*Verified by:* TC-SEC-001 (expected to fail). *Deviation:* `basic` can call
the routine that synchronises another employee's `lead` role (#105).

## 2.5 Access

The rules below apply to every signed-in non-power user. **Power users see
and may change everything** (ROLE-001); the rules don't repeat it. "Lead-of"
is DOM-033; "PM-of A over B" means A leads a project that B is a member or
lead of (which includes A's co-leads).

### Anonymous

**ACC-001** Without a token, a client MUST be refused (401, or 403 with
the insufficient-privilege code) on every operation of every resource,
except: onboarding (ONB-002), reading the favicon (FAV-001), and the API
description (API-001).
*Verified by:* TC-AUTH-101, TC-AUTH-105, TC-AUTH-108, TC-SCH-008,
TC-SCH-009, TC-SCH-010.

### Employees

**ACC-010** A user MUST see exactly these employees: themself; everyone they
are lead-of or PM-of; everyone who is lead-of or PM-of them.
*Verified by:* TC-AUTH-001, TC-EMP-104, TC-RLS-030, TC-RLS-031.

**ACC-011** Holders of `pm` or `lead` MUST be able to list every employee's
id and username (and nothing else) to staff projects and teams, regardless
of ACC-010. `basic` users MUST NOT.
*Verified by:* Not yet verified. See #74 on how far this goes for newly
joined people.

**ACC-012** Only power users may create or delete employees, change anyone's
roles, or change another employee's profile.
*Verified by:* TC-EMP-101, TC-EMP-103, TC-EMP-105.

**ACC-013** An employee MAY update their own `first_name`, `last_name` and
`position`, and nothing else about themself.
*Verified by:* TC-EMP-106 (expected to fail). *Deviation:* self-updates are
refused because the update path needs a privilege only power has (#106).

### Projects

**ACC-020** A user MUST see a project when they are a member or lead of it,
or are lead-of any of its members or leads.
*Verified by:* TC-RLS-010, TC-RLS-011, TC-PROJ-104, TC-PROJ-106.

**ACC-021** Only power users may create a project.
*Verified by:* TC-RLS-014.

**ACC-022** A project's leads may change its name, description and dates.
Its plain members MUST NOT.
*Verified by:* TC-RLS-013, TC-PROJ-103, TC-RLS-012 and TC-PROJ-105
(expected to fail). *Deviation:* any user who can see a project can update
it (#13).

**ACC-023** Only power users may delete a project.
*Verified by:* Not yet verified (#39).

**ACC-024** A project's leads may add and remove its plain members, and
link and unlink areas of work and activities. Only power users may add or
remove a project's leads.
*Verified by:* TC-PROJ-101 (as power). Lead-side not yet verified (#39).

### Areas of work, activities

**ACC-030** Every signed-in user MUST be able to list all areas of work and
activities. Only power users may create, rename or delete them.
*Verified by:* TC-AOW-101, TC-AOW-102, TC-AOW-103, TC-ACT-101, TC-ACT-102,
TC-RLS-020, TC-RLS-021.

**ACC-031** The list of projects shown on an area of work or activity MUST
contain only projects the user can see (ACC-020).
*Verified by:* Not yet verified.

### Areas of expertise and teams

**ACC-040** A user MUST see an area of expertise when they lead or are a
member of a team in it. Only power users may create, change or delete areas
of expertise.
*Verified by:* Not yet verified (#39).

**ACC-041** A user MUST see the team membership triples where they are the
lead or the member. (A plain member sees their own membership and their
lead, not their teammates.)
*Verified by:* TC-RLS-031.

**ACC-042** A team's lead may add members to and remove members from their
own team. Only power users may create a team for someone else, change a
team's area of expertise or lead, or delete a team outright; when a lead
deletes their team, only its members are removed and the team remains
(DOM-031).
*Verified by:* TC-TEAM-010, TC-TEAM-011. Lead-side not yet verified (#39).

### Time entries

**ACC-050** A user MUST see, create, change and delete exactly the time
entries that are their own or belong to someone they are lead-of. A new or
changed entry MUST belong to the user or to someone they are lead-of.
*Verified by:* TC-RLS-001, TC-RLS-002, TC-RLS-003, TC-RLS-004, TC-RLS-005,
TC-RLS-006, TC-TT-101, TC-TT-102, TC-TT-103, TC-TT-104.

**ACC-051** A time entry's user MUST be a member or lead of its project.
*Verified by:* Not yet verified (#41). *Deviation:* not enforced (#12).

### FAQs, favicon

**ACC-060** Every signed-in user MUST see published FAQs. Only power users
see unpublished ones, and only power users create, change or delete FAQs.
*Verified by:* TC-FAQ-001, TC-FAQ-002, TC-FAQ-101, TC-FAQ-102, TC-FAQ-103,
TC-FAQ-104.

**ACC-070** Anyone, signed in or not, may read the favicon. Only power users
may set or clear it.
*Verified by:* TC-FAV-002, TC-FAV-101.

## 2.6 Cross-cutting security

**SEC-001** Every rule in this chapter MUST be enforced by the server on
every request, whatever the client. Hiding something in the UI is a
convenience, never the control.
*Verified by:* TC-SCH-004 (every table carries row rules); the API and
database suites exercise every rule without the UI.

**SEC-002** Privileged server routines MUST NOT be steerable through the
caller's object search path or through caller-supplied text that becomes
SQL.
*Verified by:* TC-ONB-002 (one routine). *Deviations:* #14 (search path),
#94 (summary parameters).

**SEC-003** The server MUST record which employee made each change
(chapter 5) from the authenticated identity, not from anything the client
sends.
*Verified by:* TC-SCH-010.
