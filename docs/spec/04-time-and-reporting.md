# 4. Time and reporting

## 4.1 Time entries

<a id="tt-001"></a>**TT-001** A time entry records one employee's work on one date: the
project, area of work and activity it was for, how long it took, and an
optional description. All fields except the description are required.
*Verified by:* [TC-TT-101](../development/test-cases.md#tc-tt-101), [TC-E2E-010](../development/test-cases.md#tc-e2e-010).

<a id="tt-002"></a>**TT-002** A time entry's duration MUST be a whole multiple of 15 minutes.
Any other value MUST be refused (over HTTP: 400 with the check-violation
code `23514`).
*Verified by:* [TC-TT-001](../development/test-cases.md#tc-tt-001), [TC-TT-002](../development/test-cases.md#tc-tt-002), [TC-TT-105](../development/test-cases.md#tc-tt-105).

<a id="tt-003"></a>**TT-003** A new or changed entry's area of work and activity MUST both be
linked to its project at the moment it is written. Removing a link from a
project later MUST NOT change or delete existing entries.
*Verified by:* [TC-E2E-010](../development/test-cases.md#tc-e2e-010) (the UI's cascading choices). *Deviation:* the
server doesn't check the links ([#98](https://github.com/dnk8n/dtrack/issues/98)).

<a id="tt-004"></a>**TT-004** A duration MUST NOT be negative. A zero duration is valid (it
records a day taken off in lieu of overtime). Whether there is an upper
bound per entry is open.
*Verified by:* [TC-TT-001](../development/test-cases.md#tc-tt-001) (zero). *Deviation:* negative durations are
accepted; the range and the zero-hour rule are being decided ([#96](https://github.com/dnk8n/dtrack/issues/96), [#97](https://github.com/dnk8n/dtrack/issues/97)).

<a id="tt-005"></a>**TT-005** Durations MUST be exchanged as text `"<hours> hrs"`, with hours to
exactly two decimals (`"0.25 hrs"`, `"7.50 hrs"`). A write in that format
MUST store the intended interval (`"0.25 hrs"` is 15 minutes).
*Verified by:* [TC-TT-003](../development/test-cases.md#tc-tt-003), [TC-RLS-003](../development/test-cases.md#tc-rls-003), [TC-TT-101](../development/test-cases.md#tc-tt-101).

<a id="tt-006"></a>**TT-006** A time entry read MUST include its `user`, `project`, `activity`
and `aow` as `{id, name}` pairs (name = username for the user), and
`aoe_team_ids`: the ids ([DOM-030](01-domain.md#dom-030)) of the teams the entry's user is a member
of; for a power-user reader, also the teams the entry's user leads.
*Verified by:* [TC-API-204](../development/test-cases.md#tc-api-204), [TC-API-206](../development/test-cases.md#tc-api-206).

> The reader-dependent part of `aoe_team_ids` exists so that a power user's
> "filter by team" includes the lead's own entries. It is specified as
> implemented; a simpler rule would be welcome when the UI is next changed.

## 4.2 The summary

The summary turns visible time entries into totals grouped along chosen
dimensions, as a tree the UI draws as a sunburst.

<a id="rpt-001"></a>**RPT-001** The summary MUST accept:

| Parameter | Values | Default |
| --- | --- | --- |
| `axes` | ordered list drawn from `user`, `aow`, `project`, `activity`, `daterange`, each at most once | none |
| `date_part` | `year`, `month`, `week`, `day` | `month` |
| `zoom_level` | integer from 0 to the number of axes | 0 |
| `filter_by` | one of the non-date axes, or none | none |
| `filter_ids` | integer ids of `filter_by` | empty |

and MUST return rows, each with `id` (row number), the ids of the axes it is
grouped by (`user_id`, `aow_id`, `project_id`, `activity_id`, `daterange`;
null when not grouped by that axis), `total_duration` and `data`.
*Verified by:* [TC-PLOT-102](../development/test-cases.md#tc-plot-102).

<a id="rpt-002"></a>**RPT-002** The axes define a tree, outermost first. With `zoom_level` = *z*:

- for *z* below the number of axes, there is one row per distinct
  combination of the first *z* axes, and `data` is the tree of the remaining
  axes: inner nodes `{"name": …, "children": […]}`, leaves
  `{"name": …, "value": <hours>}`; `total_duration` is null;
- for *z* equal to the number of axes, there is one flat row per distinct
  combination of all axes, with its `total_duration` and null `data`.

Node names are the username (user), the record's name (project, area of
work, activity) or the period's range text (daterange).
*Verified by:* [TC-PLOT-102](../development/test-cases.md#tc-plot-102), [TC-UI-003](../development/test-cases.md#tc-ui-003).

<a id="rpt-003"></a>**RPT-003** Hours MUST be the sum of the grouped entries' durations, in
hours, truncated (not rounded) to two decimals. Every total MUST equal the
sum of the entries it covers, at every level of the tree and at every zoom
level.
*Verified by:* [TC-PLOT-001](../development/test-cases.md#tc-plot-001) (planned). *Deviation:* when a lead or power user
groups by period and another axis, each period can be counted once per child
([#72](https://github.com/dnk8n/dtrack/issues/72)).

<a id="rpt-004"></a>**RPT-004** A `daterange` is the half-open period `[start, end)` that
contains the entry's date, at the granularity of `date_part`. Weeks start on
Monday.
*Verified by:* [TC-PLOT-101](../development/test-cases.md#tc-plot-101).

<a id="rpt-005"></a>**RPT-005** When `filter_by` is given, only entries whose `filter_by` id is in
`filter_ids` count.
*Verified by:* Not yet verified.

<a id="rpt-006"></a>**RPT-006** Any other value for `axes`, `date_part` or `filter_by` MUST be
refused with an error, before any data is read.
*Verified by:* Not yet verified. *Deviation:* only `axes` is checked ([#94](https://github.com/dnk8n/dtrack/issues/94)).

<a id="rpt-007"></a>**RPT-007** The summary, calendar, export and available periods MUST cover
exactly the time entries the caller may see ([ACC-050](02-identity-and-access.md#acc-050)), and nothing else.
*Verified by:* [TC-PLOT-101](../development/test-cases.md#tc-plot-101), [TC-PLOT-102](../development/test-cases.md#tc-plot-102). The summary is not yet verified
for a lead ([#72](https://github.com/dnk8n/dtrack/issues/72)).

<a id="rpt-008"></a>**RPT-008** The summary MUST read current data on every call; results MUST
NOT be cached across calls or users.
*Verified by:* Not yet verified. *Deviation:* declared as an immutable
function ([#95](https://github.com/dnk8n/dtrack/issues/95)).

## 4.3 Calendar, export and available periods

<a id="rpt-010"></a>**RPT-010 Calendar.** The server MUST offer, per user and day, the total
hours that day: `user_id`, `daterange` (the day), `day` (`YYYY-MM-DD`) and
`duration` (hours, as [RPT-003](#rpt-003)), ordered by day.
*Verified by:* [TC-PLOT-101](../development/test-cases.md#tc-plot-101).

<a id="rpt-011"></a>**RPT-011 Export.** The server MUST offer the summary as flat rows for
download: `id`, `user`, `aow`, `project`, `activity` (each `{id, name}`, or
null when not grouped by it), `daterange` and `total_duration`, accepting
`axes` and `date_part` as [RPT-001](#rpt-001) with axis names `user`, `aow`, `project`,
`activity`, `daterange`.
*Verified by:* Not yet verified.

<a id="rpt-012"></a>**RPT-012 Available periods.** The server MUST list the periods that contain
at least one visible time entry, per granularity (`years`, `months`,
`weeks`, `days`, newest first), optionally grouped by a list of dimension
columns (`user_id`, `aow_id`, `project_id`, `activity_id`), so the UI offers
only periods with data.
*Verified by:* Not yet verified.
