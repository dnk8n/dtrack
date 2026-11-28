# Deviations

Where the current implementation does not yet meet the spec. Each row has an
issue; where a test pins today's behaviour as an expected failure, it's
named, so the fix flips it (see the
[testing policy](../development/testing.md#policies)). When a deviation is
fixed, delete its row and its *Deviation* note in the chapter, in the same
pull request.

| Requirement | Spec says | Implementation does | Issue | Pinned by |
| --- | --- | --- | --- | --- |
| [DOM-002](01-domain.md#13-invariants) | Employees are keyed by full sign-in name | `username` (local part) is unique; a second domain's `jane.doe` is merged into the first | #104 | — |
| [DOM-021](01-domain.md#13-invariants) | End date not before start date | Not checked | #99 | — |
| [DOM-031](01-domain.md#13-invariants), [TEAM-002](03-records.md#34-areas-of-expertise-and-teams) | A team with only its lead can be saved | Duplicate key error | #73 | — |
| [IDN-005](02-identity-and-access.md#21-identity) | Audience and issuer checked on every request | Signature only | #8, #37 | — |
| [ONB-004](02-identity-and-access.md#22-onboarding) | No duplicate on first sign-in | A pre-created different-case username is duplicated | #83 | — |
| [PRIV-003](02-identity-and-access.md#24-automatic-privileges) | Only power can change roles | `basic` can run the lead-role sync for anyone | #105 | TC-SEC-001 |
| [ACC-013](02-identity-and-access.md#employees) | Employees may edit their own names and position | Refused (403) | #106 | TC-EMP-106 |
| [ACC-022](02-identity-and-access.md#projects) | Only leads (and power) update a project | Anyone who can see it | #13 | TC-RLS-012, TC-PROJ-105 |
| [ACC-051](02-identity-and-access.md#time-entries) | Time only on projects the user belongs to | Any project | #12 | — |
| [SEC-002](02-identity-and-access.md#26-cross-cutting-security) | Privileged routines can't be steered | Unpinned `search_path`; SQL built from summary parameters | #14, #94 | — |
| [EMP-004](03-records.md#31-employees) | Omitting membership fields leaves memberships alone | Removes them all | #9 | — |
| [EMP-005](03-records.md#31-employees) | `is_power` works on create | Ignored on create | #16 | — |
| [TEAM-001](03-records.md#34-areas-of-expertise-and-teams) | Duplicate AoE name refused | Updates the existing one's description | #103 | — |
| [TEAM-003](03-records.md#34-areas-of-expertise-and-teams) | Changing a team's lead/AoE moves it | Members stay with the old (AoE, lead) | #102 | — |
| [TT-003](04-time-and-reporting.md#41-time-entries) | AoW and activity linked to the project | Not checked by the server | #98 | — |
| [TT-004](04-time-and-reporting.md#41-time-entries), [UI-006](07-user-interface.md#73-time-entry) | Non-negative; one range for UI and server | Server accepts negatives; UI offers 0.25–15 h, and 0 h for activity id 104 only | #96, #97 | — |
| [RPT-003](04-time-and-reporting.md#42-the-summary) | Totals equal the sum of entries | Periods can be counted once per child for leads/power | #72 | — |
| [RPT-006](04-time-and-reporting.md#42-the-summary) | Unknown `date_part` / `filter_by` refused | Interpolated into SQL | #94 | — |
| [RPT-008](04-time-and-reporting.md#42-the-summary) | Fresh data on every call | Declared `IMMUTABLE` | #95 | — |
| [UI-018](07-user-interface.md#77-delivery) | Tight security headers | CSP allows `unsafe-inline` and local dev origins; no HSTS | #19, #57 | — |

## Not deviations, but worth knowing

- **One way to refresh keys.** Servers use `ops rotate-keys`; local `make dev`
  still uses the older `rotate-keys.sh` (#101).
- **Restores and power.** Not restoring `power` is the specified behaviour
  (OPS-043), which resolves the concern in #10/#11/#32 by design.
- **Org-specific defaults.** The server bundle's image owner defaults to the
  upstream repository's owner (#29, #46).
