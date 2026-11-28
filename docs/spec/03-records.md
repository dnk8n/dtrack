# 3. Managing records

How records are created, changed and deleted, and what else changes with
them. Who may do each is chapter 2; the HTTP shape is chapter 6.

General rules:

**REC-001** A create MUST return the created record including its assigned
`id` (for a team, the composite id of DOM-030).
*Verified by:* TC-API-205, TC-API-207.

**REC-002** Clients MUST NOT supply `id` when creating a record. An
implementation MAY reject such a request; what it does otherwise is
unspecified.
*Verified by:* Not applicable (client obligation).

**REC-003** Each write of a record with relationships (an employee's
projects, a project's people and catalogue links, a team's members) MUST be
atomic: either every change, including role changes (PRIV-001/002), happens
or none does.
*Verified by:* Not yet verified.

## 3.1 Employees

**EMP-001** Creating an employee MUST create the identity the server
recognises for that sign-in name (IDN-002), grant it `basic`, and store the
profile. If the username already exists, the existing employee's names and
position are updated instead and no second employee is created.
*Verified by:* TC-EMP-001, TC-EMP-002, TC-EMP-101, TC-EMP-102.

**EMP-002** When an employee is created with a username but no email, the
email MUST be `<username>@<domain of the creating user's sign-in name>`. If
the creating user's sign-in name has no domain, the create MUST fail. No
email domain is configured anywhere.
*Verified by:* TC-EMP-006, TC-EMP-007.

**EMP-003** Usernames that don't follow `FirstName.LastName` (shared
mailboxes, service accounts) MUST be accepted everywhere. The UI warns but
never blocks (UI-008).
*Verified by:* TC-EMP-008, TC-EMP-107, TC-E2E-050.

**EMP-004** An employee write MAY carry `member_of_project_ids` and
`lead_of_project_ids`. When it does, the employee's project memberships MUST
become exactly those sets, and `pm` MUST follow (PRIV-001). A write that
omits them MUST leave memberships unchanged.
*Verified by:* Not yet verified (#40). *Deviation:* omitting them, or
re-posting an existing employee, removes every membership (#9).

**EMP-005** Setting an employee's `is_power` from false to true MUST grant
`power`; from true to false MUST revoke it. This applies on create as well
as on update.
*Verified by:* TC-EMP-107, TC-E2E-050. *Deviation:* ignored on create
(#16).

**EMP-006** Deleting an employee MUST remove their team memberships (as lead
and as member), their project memberships and their identity, and MUST be
refused for anything that isn't an employee (for example a system role). An
employee with time entries can't be deleted (DOM-004).
*Verified by:* TC-EMP-004, TC-EMP-005.

## 3.2 Projects

**PRJ-001** A project write MAY carry `lead_ids`, `member_ids`, `aow_ids`
and `activity_ids`. The project's leads, members, areas of work and
activities MUST become exactly the given sets. Leads gained or lost update
`pm` (PRIV-001).
*Verified by:* TC-PROJ-001, TC-PROJ-002, TC-PROJ-101.

**PRJ-002** Deleting a project MUST remove its memberships and catalogue
links and revoke `pm` from leads who lead no other project. A project with
time entries can't be deleted (DOM-004).
*Verified by:* Not yet verified (#39).

**PRJ-003** A project read MUST include its leads and members as
`{id, name}` pairs (name = username) and id arrays, and its areas of work and
activities likewise (chapter 6).
*Verified by:* TC-PROJ-101.

## 3.3 Areas of work and activities

**REF-001** Areas of work and activities are flat, organisation-wide
catalogues (ACC-030). Renaming one renames it everywhere, including in past
time entries, which refer to it by id.
*Verified by:* TC-AOW-101, TC-ACT-101.

**REF-002** Each read MUST include the projects (visible to the reader) that
link it, as `{id, name}` pairs and an id array.
*Verified by:* TC-API-202.

## 3.4 Areas of expertise and teams

**TEAM-001** Creating an area of expertise whose name already exists MUST
fail like any other unique-name violation.
*Verified by:* Not yet verified. *Deviation:* it silently updates the
existing area's description (#103).

**TEAM-002** A team write carries `aoe`, `lead` and `member_ids`. The lead is
required. The team's members MUST become exactly `member_ids`; an empty list
leaves the placeholder (DOM-031). The lead's `lead` role follows (PRIV-002).
*Verified by:* TC-TEAM-010. *Deviation:* an empty member list can fail with
a duplicate key (#73).

**TEAM-003** Changing a team's area of expertise or lead (power only,
ACC-042) MUST move the team: afterwards the members belong to the new
(area, lead) and no longer to the old one, and both leads' `lead` roles are
recomputed.
*Verified by:* Not yet verified. *Deviation:* members stay with the old
(area, lead) and only the new lead's role is recomputed (#102).

**TEAM-004** Deleting a team MUST remove its memberships; by a power user it
removes the team entirely, by its lead it leaves the placeholder (ACC-042).
Either way the lead's `lead` role is recomputed.
*Verified by:* TC-TEAM-011.

**TEAM-005** A team's display name MUST be the area of expertise's name. For
power users, who see every team, it MUST also name the lead:
`<area> (<lead username>)`. An employee's `member_of_teams` always uses the
second form.
*Verified by:* Not yet verified.

**TEAM-006** A read of an area of expertise MUST include its supervisors
(DOM-034) as `{id, name}` pairs and an id array.
*Verified by:* Not yet verified.
