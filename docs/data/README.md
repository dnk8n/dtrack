# Data guide

> [!NOTE]
> **Work in progress.** The built-in dashboard covers hours by person,
> project, area of work and activity. More dashboards are planned; until then
> this page is the way in for anyone who speaks SQL. Suggestions and queries
> worth sharing are welcome as [issues](https://github.com/dnk8n/dtrack/issues).

Everything DTrack knows is in one PostgreSQL database, `dtrack`. The meaning
of every record is defined in [spec chapter 1](../spec/01-domain.md); this
page shows where it lives and how to ask it questions.

## The model

```mermaid
erDiagram
    users ||--o{ time_trackings : logs
    projects ||--o{ time_trackings : "charged to"
    activities ||--o{ time_trackings : "kind of work"
    areas_of_work ||--o{ time_trackings : "where"
    users ||--o{ user_project_roles : "member of"
    projects ||--o{ user_project_roles : staffed
    projects ||--o{ project_activities : offers
    activities ||--o{ project_activities : ""
    projects ||--o{ project_areas_of_work : "works in"
    areas_of_work ||--o{ project_areas_of_work : ""
    areas_of_expertise ||--o{ aoe_hierarchies : groups
    users ||--o{ aoe_hierarchies : "leads / is member"

    users { serial user_id PK; text username UK; text email UK; text first_name; text last_name; text position }
    time_trackings { serial task_id PK; date date; interval duration; int user_id FK; int project_id FK; int activity_id FK; int aow_id FK; text description }
    projects { serial project_id PK; text name UK; date start_date; date end_date; text description }
    user_project_roles { int user_id PK; int project_id PK; bool is_lead }
    aoe_hierarchies { int aoe_id PK; int lead_id PK; int member_id PK }
```

| Table | One row is | Notes |
| --- | --- | --- |
| `auth.users` | an employee | `username` is the Entra ID sign-in name and the Postgres role name (spec IDN-003) |
| `internal.time_trackings` | a time entry | `duration` is an `interval`, a multiple of 15 minutes (DOM-020). No time of day, no time zone: `date` is the calendar day the person worked |
| `internal.projects` | a project | `start_date`/`end_date` optional (#99) |
| `internal.user_project_roles` | a person on a project | `is_lead` makes them a project lead (ACC-020) |
| `internal.project_activities`, `internal.project_areas_of_work` | what a project offers | Entries are not yet forced to match (#98) |
| `internal.activities`, `internal.areas_of_work` | catalogue entries | Shared by all projects |
| `internal.areas_of_expertise` | a discipline that teams belong to | |
| `internal.aoe_hierarchies` | lead → member, within an area of expertise | A person is in at most one team per area of expertise (TEAM-004) |
| `internal.faqs` | an FAQ | Only `is_published` rows are visible to non-power users |
| `internal.favicon` | the site favicon (one row at most) | |
| `cyanaudit.*` | the audit log | Every column change, with who and when (AUD-001) |

The `api` schema holds the views and functions the web app uses
(`api.time_trackings`, `api.employees`, `api.projects`, `api.aoe_teams`,
`api.timetracking_summary`, …). Querying through `api` as an ordinary user
gives exactly what that user may see; querying `internal` as the schema
owner gives everything.

## Connecting

| Where | How | Sees |
| --- | --- | --- |
| Server | `docker compose run --rm ops psql` in `APP_DIR` | Everything (schema owner `admin`) |
| Local dev/demo stack | `psql postgres://postgres:dummy@localhost:5432/dtrack` (values from `.env`) | Everything (superuser) |
| As a particular user (local) | after connecting: `SET ROLE "lena.lead@example.com";` | What that user sees, row-level security applied |

There is no read-only reporting login yet; that is
[#100](https://github.com/dnk8n/dtrack/issues/100). Until then treat a server
SQL session like root: `BEGIN; … ROLLBACK;` while exploring, and never write
to `internal.*` by hand on a live installation.

> [!WARNING]
> Row-level security does not apply to `admin` or the superuser. Queries on
> `internal.*` from those sessions return every person's data: share results
> with the same care as the database itself.

## Starter queries

Hours per project per month:

```sql
SELECT p.name AS project,
       date_trunc('month', t.date)::date AS month,
       round(extract(epoch FROM sum(t.duration)) / 3600, 2) AS hours
FROM internal.time_trackings t
JOIN internal.projects p USING (project_id)
GROUP BY 1, 2
ORDER BY 2, 1;
```

Hours per person in a date range, with the share of each activity:

```sql
SELECT u.first_name || ' ' || u.last_name AS person,
       a.name AS activity,
       round(extract(epoch FROM sum(t.duration)) / 3600, 2) AS hours,
       round(100 * sum(t.duration) / sum(sum(t.duration)) OVER (PARTITION BY u.user_id), 1) AS pct
FROM internal.time_trackings t
JOIN auth.users u USING (user_id)
JOIN internal.activities a USING (activity_id)
WHERE t.date >= '2026-01-01' AND t.date < '2026-04-01'
GROUP BY u.user_id, person, activity
ORDER BY person, hours DESC;
```

Where each project's effort went (area of work × activity):

```sql
SELECT p.name AS project, w.name AS area_of_work, a.name AS activity,
       round(extract(epoch FROM sum(t.duration)) / 3600, 2) AS hours
FROM internal.time_trackings t
JOIN internal.projects p USING (project_id)
JOIN internal.areas_of_work w USING (aow_id)
JOIN internal.activities a USING (activity_id)
GROUP BY ROLLUP (p.name, w.name, a.name)
ORDER BY 1, 2, 3;
```

Team totals per week (a lead's team within an area of expertise):

```sql
SELECT e.name AS area_of_expertise,
       l.username AS lead,
       date_trunc('week', t.date)::date AS week,
       round(extract(epoch FROM sum(t.duration)) / 3600, 2) AS hours
FROM internal.aoe_hierarchies h
JOIN internal.areas_of_expertise e USING (aoe_id)
JOIN auth.users l ON l.user_id = h.lead_id
JOIN internal.time_trackings t ON t.user_id = h.member_id
GROUP BY 1, 2, 3
ORDER BY 3, 1, 2;
```

People who logged nothing last week:

```sql
SELECT u.username
FROM auth.users u
WHERE NOT EXISTS (
  SELECT 1 FROM internal.time_trackings t
  WHERE t.user_id = u.user_id
    AND t.date >= date_trunc('week', current_date) - interval '7 days'
    AND t.date <  date_trunc('week', current_date)
)
ORDER BY 1;
```

### The dashboard's own function

`api.timetracking_summary` is what the sunburst calls. It groups by any of
`user`, `aow`, `project`, `activity`, `daterange`, buckets dates by
`date_part` (`year`, `month`, `week`, `day`) and reports hours
(`total_duration`, two decimals). It runs as the caller, so it respects
row-level security:

```sql
SELECT daterange, project_id, total_duration
FROM api.timetracking_summary(ARRAY['project', 'daterange'], date_part := 'month');
```

`api.timetracking_summary_export` is the flat version behind the CSV
download. Known issues: [#94](https://github.com/dnk8n/dtrack/issues/94)
(validate `filter_by`/`date_part`), [#95](https://github.com/dnk8n/dtrack/issues/95)
(wrongly declared `IMMUTABLE`).

## The audit log

Every insert, update and delete on the application tables is recorded per
column by [Cyan Audit](https://bitbucket.org/neadwerx/cyanaudit) (spec
AUD-001…006). The `admin` schema wraps the common questions:

```sql
SET TIMEZONE = 'Africa/Johannesburg';            -- show times in your zone

SELECT * FROM admin.latest_transactions() LIMIT 10;
SELECT * FROM admin.slowest_transactions() LIMIT 10;
SELECT * FROM admin.transaction_details(admin.latest_transaction_id());

-- Every change to one time entry, oldest first
SELECT recorded, user_email, column_name, old_value, new_value, op
FROM cyanaudit.vw_audit_log
WHERE table_name = 'time_trackings' AND pk_vals = ARRAY['42']
ORDER BY recorded;
```

More in [`dtrack/dev/queries/useful.sql`](../../dtrack/dev/queries/useful.sql),
including `cyanaudit.fn_undo_transaction` (use with care, on a backup first).

## Caveats

- **Hours, not money.** There are no rates or costs in the data.
- **Dates are calendar days.** Audit timestamps are `timestamp` in UTC; set
  `TIMEZONE` before reading them.
- **People are rows, not accounts.** Someone who never signed in can still
  have an employee row (created by an administrator); someone removed from
  Entra ID keeps their history.
- **Catalogue names change.** Join on ids, label with names, and expect a
  renamed activity to relabel its whole history.
