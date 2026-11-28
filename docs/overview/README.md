# DTrack at a glance

> **In one sentence:** DTrack lets an organisation see where its people's
> time goes, by project, place, kind of work and team, while guaranteeing
> that each person sees only what their role entitles them to.

## The problem it solves

Organisations that run projects with mixed teams (field staff, specialists,
managers) need to answer simple questions reliably:

- *How much effort did project X actually take this quarter, and on what?*
- *What is my team working on, and is anyone overloaded?*
- *Can a funder or auditor trust these numbers, and see who changed what?*

Spreadsheets break on the second person; generic SaaS trackers put the
organisation's data and its access rules in someone else's hands. DTrack is
small, self-hosted, and makes the access rules part of the data itself.

## What people do with it

```mermaid
flowchart LR
    subgraph Everyone
      L[Log time<br/>15-minute steps] --> D[Own dashboard<br/>and calendar]
    end
    subgraph "Project leads"
      P[Staff projects<br/>pick places & activities]
    end
    subgraph "Line managers"
      T[See and correct<br/>their team's time]
    end
    subgraph Administrators
      A[Set up catalogues,<br/>projects, teams]
    end
    A --> P --> L
    A --> T
```

| Who | Sees | Can change |
| --- | --- | --- |
| **Everyone** | Their own time; the projects and teams they're in; published FAQs | Their own time entries |
| **Project lead** | Plus the people on their projects | Their projects' members, places and activities; their projects' details |
| **Line manager** (team lead) | Plus their team members' time | Their team's membership; their members' time entries |
| **Administrator** ("power user") | Everything | Everything: catalogues, projects, teams, users, site favicon |

Each time entry answers *who, when, how long, which project, where (area of
work), what kind of work (activity)*. The dashboard turns those into an
interactive sunburst you can slice by person, project, place and activity,
for any year, month, week or day, and export to CSV.

## Why it is built this way

```mermaid
flowchart LR
    B[Browser] -->|"ID token from<br/>Microsoft Entra ID"| R[REST API<br/>generated, no code]
    R -->|"runs as that person"| PG[(PostgreSQL)]
    PG --- RLS[Row-level security:<br/>per-row visibility]
    PG --- AUD[Audit log:<br/>every column change]
    PG --- LOGIC[Rules & triggers:<br/>roles follow the data]
```

| Design choice | What it buys you |
| --- | --- |
| **The database enforces access**, row by row, for every request | No back door: a new report, script or integration can't see more than the person running it. Security reviews look at one place. |
| **No application server** (the API is generated from the schema) | Less code to maintain, patch and attack. Business rules can't drift between layers. |
| **Roles follow relationships** | Make someone a project lead and they get lead rights; take it away and the rights go. No manual permission admin. |
| **Column-level audit log** | Who changed what, when, and from which value: answers for auditors and a safety net for mistakes. |
| **Your identity provider** (Microsoft Entra ID) | Staff sign in with their work account; joiners and leavers are handled where they already are. |
| **One server, self-hosted** | Your data stays yours. Runs on a 2 vCPU / 4 GB VM; nightly backups and key rotation are built in. |
| **A written specification** | What DTrack promises is written down and tested. You can audit it, extend it, or even re-implement it. |

## What adopting it takes

1. **Try it locally** in two minutes (see the [README](../../README.md#try-it-in-two-minutes)).
2. **A Microsoft Entra ID tenant** with an app registration (free tier works;
   15 minutes with [the guide](../operations/entra-id.md)).
3. **One Linux server** with a public hostname and ports 80/443, and an hour
   with the [install guide](../operations/server-install.md).
4. **An administrator** sets up areas of work, activities, teams and projects
   ([first run](../operations/first-run.md)); everyone else just signs in.
5. **Optional:** restore data from an earlier installation.

## Honest limits, today

- Pre-1.0. The first production installation is being prepared; known gaps
  are public in the [spec's deviations](../spec/deviations.md).
- Microsoft Entra ID is the only identity provider wired in. The design isn't
  tied to it (the [spec](../spec/02-identity-and-access.md) describes any
  OpenID Connect provider), but another one needs work.
- One organisation per installation. No billing, invoicing or approvals
  workflow: it records and reports time.
- Reporting beyond the built-in dashboard is SQL for now (the
  [data guide](../data/README.md)); more dashboards are planned.

## Learn more

- [Specification](../spec/README.md): exactly what DTrack does.
- [Architecture](../development/architecture.md): how it does it.
- [Issues](https://github.com/dnk8n/dtrack/issues): what's next.
