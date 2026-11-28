# 7. User interface

The web app is a single-page application over the HTTP interface. It adds no
rules of its own: everything it hides is also refused by the server
(SEC-001). This chapter fixes what each user must be able to do, not how it
looks.

## 7.1 Signing in

**UI-001** In production the app MUST sign users in through the identity
provider (authorization code flow with PKCE, public client, scope
`User.Read`), with redirect URI `<app base URI>/auth-callback`, and send the
**ID token** to the API. Tokens are renewed silently while the session lasts.
*Verified by:* TC-ONB-001 (manual).

**UI-002** When the API answers "unknown user" (IDN-004), the app MUST call
onboarding once with the ID token and retry loading the user's profile (at
most three times). After a failed onboarding it MUST NOT try again for an
hour.
*Verified by:* TC-ONB-001 (manual).

**UI-003** In demo mode (IDN-007) the app MUST show a sign-in form that takes
a sign-in name, warns that it's demo-only, and signs a token with the demo
secret in the browser. An unknown sign-in name MUST NOT reach the workspace.
*Verified by:* TC-E2E-001, TC-E2E-002.

## 7.2 Navigation

**UI-004** The menu MUST offer the dashboard, Time trackings, AoWs,
Projects, Activities, AoEs, Teams, Employees and FAQs to every user, and
Settings to power users only. Create buttons for every record type except time
entries MUST be shown only to power users.
*Verified by:* TC-E2E-001; role-specific menus are planned (TC-E2E-030).

## 7.3 Time entry

**UI-005** The time entry list MUST default to the user's own entries,
newest first, and offer filters: employee, team (for `lead` and `power`
holders: the teams they lead, or all for power), area of work, project,
activity, description text, and date range. It MUST show the Employee column
only to `lead` and `power` holders, allow cloning an entry and deleting
several at once, and export the filtered list as CSV with the columns
Employee, AoW, Project, Activity, Task, Date, Duration (hrs).
*Verified by:* TC-E2E-010; filters and export not yet verified (TC-UI-001
planned).

**UI-006** The create and edit forms MUST offer, in order: employee (the
user by default; `lead` and `power` holders may pick others), area of work,
project (only those linked to the chosen area of work, disabled until one is
chosen), activity (only those linked to the chosen project, disabled until
one is chosen), description, date (today by default) and duration. The
duration choices MUST be exactly the valid durations (TT-002, TT-004) in
quarter-hour steps.
*Verified by:* TC-E2E-010. *Deviation:* the form offers 0.25–15.00 h, and
0 h only for the activity with id 104 (#96, #97).

## 7.4 Dashboard and charts

**UI-007** The dashboard MUST show the user's visible time (RPT-007) for one
period as a zoomable sunburst. The user chooses the axes (any of User,
Activity, Project, AoW; default Activity, Project, AoW, User), the
granularity (Year, Month, Week, Day; default Month) and the period (from the
periods that have data, RPT-012; default the current one), and can download
the same view as CSV (RPT-011). With no data it MUST say so.
*Verified by:* TC-E2E-020, TC-E2E-021, TC-UI-003, TC-UI-004.

**UI-008** The sunburst MUST draw one ring per axis with the total in the
centre, zoom into an arc with children on click and back out on a centre
click, ignore clicks on leaves, show a tooltip on hover, and shorten labels
that don't fit.
*Verified by:* TC-UI-003, TC-UI-004, TC-E2E-021.

**UI-009** The detail page of an employee, project, area of work, activity
and team MUST show the same kind of summary restricted to that record, and
an employee's page MUST also show a calendar of hours per day (RPT-010).
*Verified by:* Not yet verified.

**UI-010** CSV exports of the summary MUST have the columns Employee, AoW,
Project, Activity, Daterange - Start, Daterange - End, Total Duration (hrs),
leaving out axes that weren't chosen.
*Verified by:* TC-UI-001 (planned).

**UI-011** Period choices MUST be computed correctly for every granularity:
calendar years and months, ISO weeks (Monday to Sunday, labelled with the
week number and dates), and days.
*Verified by:* TC-UI-002 (planned).

## 7.5 Records

**UI-012** The employee form MUST warn, without blocking the save, when a
username isn't `FirstName.LastName` (letters of any script and case,
apostrophes and hyphens allowed in each part).
*Verified by:* TC-E2E-050.

**UI-013** Non-power users MUST see only themselves in the employee list.
Power users see everyone, with filters, and can set `is_power`.
*Verified by:* TC-E2E-050; non-power view planned (TC-E2E-030).

**UI-014** FAQs MUST be listed by priority; the published flag is shown only
to power users, who create drafts and publish them.
*Verified by:* TC-E2E-040 (planned).

## 7.6 Settings

**UI-015** Power users MUST be able to upload a favicon (PNG or ICO, up to
64 KiB, refused in the browser before upload if larger), see the current one,
and restore the default. Others who open Settings see that only power users
can change site settings.
*Verified by:* TC-E2E-060, TC-E2E-062.

## 7.7 Delivery

**UI-016** One build of the production app MUST serve any organisation: the
client id, authority, app and API base URIs and the two theme colours come
from the deployment's configuration when the app starts, not from the build.
A production app MUST refuse to start without the four connection settings.
*Verified by:* Not yet verified automatically; stage 9 of the
[server install](../operations/server-install.md) checks `/config.js`.

**UI-017** The app's web server MUST answer app routes (paths without a file
extension) with the app, and MUST answer requests for files that don't exist
and for hidden paths (starting with `.`) with 404, not the app.
*Verified by:* TC-E2E-070.

**UI-018** The app MUST send security headers that forbid framing by other
origins, MIME sniffing, and loading scripts or connecting to origins other
than its own, the identity provider and its API.
*Verified by:* Not yet verified (#57). Hardening tracked in #19.

**UI-019** Theme colours default to `#330808` (primary) and `#A32122`
(secondary).
*Verified by:* Not yet verified.
