# 1. Domain

DTrack records **who spent how much time on what**, for an organisation whose
people work on projects and are organised into teams by area of expertise. It
then shows each person the totals they are entitled to see.

## 1.1 Glossary

| Term | Meaning |
| --- | --- |
| **Organisation** | The one tenant an installation serves. One installation, one organisation, one identity provider tenant. |
| **Employee** (user) | A person who can sign in. Identified by their sign-in name. |
| **Sign-in name** | The identity provider's user principal name (UPN), an email-shaped string such as `Lena.Lead@example.org`. Compared exactly, case included. |
| **Username** | The part of the sign-in name before the `@`. Usually `FirstName.LastName`, but special accounts may differ. |
| **Project** | A piece of work with a name, optional dates and description, a set of members, one or more leads (project managers), and the areas of work and activities that apply to it. |
| **Project lead** | A member of a project with the right to manage it. Called *PM* in the role model. |
| **Area of work (AoW)** | *Where* work happens: an office, field sites, remote. Organisation-wide catalogue. |
| **Activity** | *What kind* of work: field research, software development. Organisation-wide catalogue. |
| **Area of expertise (AoE)** | A discipline the organisation groups people by, e.g. Engineering. |
| **Team** | Within one area of expertise, a lead (line manager) and the members who report to them. Identified by the pair (area of expertise, lead). |
| **Team lead** | The lead of a team. Sees and may correct their members' time. |
| **Supervisor** | A team lead who is not themselves a member of another team in the same area of expertise, i.e. the top of that area's hierarchy. Being a supervisor anywhere grants the `lead` role (chapter 2). |
| **Time entry** | One record of time: who, on which date, how long, on which project, in which area of work, doing which activity, with an optional description. |
| **Power user** | An administrator who bypasses all visibility rules. "God mode": for configuration only. |
| **FAQ** | A question and answer shown to users, optionally unpublished (draft). |

## 1.2 Records

Every record has a system-assigned integer `id`, except teams (see [DOM-030](#dom-030))
and the favicon (a singleton). Names below are logical; implementations MAY
store them differently as long as the HTTP interface (chapter 6) is met.

### Employee

| Field | Type | Rules |
| --- | --- | --- |
| `id` | integer | assigned |
| `email` | text | the sign-in name; required, unique |
| `username` | text | required, unique; derived from `email` ([DOM-002](#dom-002)) |
| `first_name`, `last_name` | text | optional; defaulted from the username ([DOM-003](#dom-003)) |
| `position` | text | optional job title |

### Project

| Field | Type | Rules |
| --- | --- | --- |
| `id` | integer | assigned |
| `name` | text | required, unique |
| `description` | text | optional |
| `start_date`, `end_date` | date | optional |

Relations: members and leads (each a set of employees; an employee is at most
one of the two per project), areas of work, activities.

### Area of work, activity, area of expertise

| Record | Fields |
| --- | --- |
| Area of work | `id`, `name` (required, unique) |
| Activity | `id`, `name` (required, unique), `description` |
| Area of expertise | `id`, `name` (required, unique), `description` |

### Team membership

A set of triples (area of expertise, lead, member). A team with no members
yet is represented by a placeholder triple whose member is the lead
([DOM-031](#dom-031)).

### Time entry

| Field | Type | Rules |
| --- | --- | --- |
| `id` | integer | assigned |
| `date` | date | required |
| `duration` | interval | required; see [TT-002](04-time-and-reporting.md#tt-002) and [TT-004](04-time-and-reporting.md#tt-004) |
| `user`, `project`, `activity`, `aow` | references | all required |
| `description` | text | optional ("Task" in the UI) |

### FAQ

`id`, `priority` (integer, optional), `question` (required), `answer`
(required), `is_published` (required boolean).

### Favicon

At most one: `media_type`, `content` (bytes), `updated_at`. See chapter 5.

## 1.3 Invariants

<a id="dom-001"></a>**DOM-001** Every record name marked unique above MUST be unique across the
installation (exact, case-sensitive comparison).
*Verified by:* [TC-SCH-001](../development/test-cases.md#tc-sch-001).

<a id="dom-002"></a>**DOM-002** An employee's `username` MUST equal the part of their `email`
before the first `@`. `email` MUST contain an `@`. An employee is identified
by their full `email`: two sign-in names that differ only in domain are two
employees.
*Verified by:* [TC-EMP-001](../development/test-cases.md#tc-emp-001), [TC-EMP-008](../development/test-cases.md#tc-emp-008). *Deviation:* `username` is unique, so
the second such person to sign in is merged into the first ([#104](https://github.com/dnk8n/dtrack/issues/104)).

<a id="dom-003"></a>**DOM-003** When an employee is created without a first or last name, the
first name MUST default to the username's text before its first `.` and the
last name to the text between the first and second `.` (empty when there is
no `.`). Explicit values win.
*Verified by:* [TC-EMP-003](../development/test-cases.md#tc-emp-003), [TC-EMP-008](../development/test-cases.md#tc-emp-008).

<a id="dom-004"></a>**DOM-004** A record MUST NOT be deleted while another record refers to it,
except through the cascading deletes chapter 3 defines (deleting a project,
team or employee removes their own memberships and links). In particular, an
area of work, activity, project or employee that has time entries cannot be
deleted.
*Verified by:* Not yet verified ([#39](https://github.com/dnk8n/dtrack/issues/39)).

<a id="dom-005"></a>**DOM-005** Changing a record's `id` MUST NOT be possible through the
interface. *(Implementation note: foreign keys cascade on update so that a
data restore stays consistent.)*
*Verified by:* Not yet verified.

<a id="dom-020"></a>**DOM-020** A project's members and leads MUST be disjoint per project, and
an employee appears at most once in each.
*Verified by:* [TC-PROJ-001](../development/test-cases.md#tc-proj-001), [TC-PROJ-101](../development/test-cases.md#tc-proj-101).

<a id="dom-021"></a>**DOM-021** When both are set, a project's `end_date` MUST NOT be before its
`start_date`.
*Verified by:* Not yet verified. *Deviation:* not enforced ([#99](https://github.com/dnk8n/dtrack/issues/99)).

<a id="dom-030"></a>**DOM-030** A team is identified by (area of expertise, lead). Its external
`id` MUST be the area of expertise id and the lead's employee id, each
zero-padded to four digits and concatenated (`00030012` is area 3, lead 12).
*Verified by:* [TC-TEAM-010](../development/test-cases.md#tc-team-010), [TC-API-207](../development/test-cases.md#tc-api-207).

> This encoding limits both ids to 9999. It is part of the interface because
> the UI filters time entries by team id ([UI-005](07-user-interface.md#ui-005)).

<a id="dom-031"></a>**DOM-031** A team MUST always have at least one membership triple, so it
stays visible to its lead: when it has no other members, the triple
(aoe, lead, lead) stands in. The placeholder MUST be removed as soon as the
team has a real member, and MUST NOT count as membership anywhere members are
listed or counted.
*Verified by:* [TC-TEAM-010](../development/test-cases.md#tc-team-010). *Deviation:* saving a team with only its lead
can fail with a duplicate key ([#73](https://github.com/dnk8n/dtrack/issues/73)).

<a id="dom-032"></a>**DOM-032** Within one area of expertise, an employee MUST be a member of at
most one team. They MAY be members of teams in different areas of expertise.
*Verified by:* [TC-TEAM-001](../development/test-cases.md#tc-team-001), [TC-TEAM-002](../development/test-cases.md#tc-team-002).

<a id="dom-033"></a>**DOM-033** An employee's *leads* are the leads of every team they are a
member of. "A leads B" (written *lead-of*) is true exactly when a triple
(any aoe, A, B) exists. It is not transitive: a lead does not automatically
lead their members' members.
*Verified by:* [TC-RLS-004](../development/test-cases.md#tc-rls-004), [TC-RLS-031](../development/test-cases.md#tc-rls-031).

<a id="dom-034"></a>**DOM-034** An employee is a **supervisor** of an area of expertise when they
lead a team in it and are not a member of another lead's team in that same
area. They are a supervisor (without qualification) when that holds for at
least one area.
*Verified by:* [TC-TEAM-010](../development/test-cases.md#tc-team-010), [TC-TEAM-011](../development/test-cases.md#tc-team-011).

<a id="dom-040"></a>**DOM-040** A time entry's references (user, project, activity, area of
work) MUST all exist.
*Verified by:* [TC-TT-101](../development/test-cases.md#tc-tt-101).

<a id="dom-050"></a>**DOM-050** There MUST be at most one favicon.
*Verified by:* [TC-FAV-005](../development/test-cases.md#tc-fav-005).
