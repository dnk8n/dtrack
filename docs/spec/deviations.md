# Deviations

Where the current implementation does not yet meet the spec. Each row has an
issue; where a test pins today's behaviour as an expected failure, it's
named, so the fix flips it (see the
[testing policy](../development/testing.md#policies)). When a deviation is
fixed, delete its row and its *Deviation* note in the chapter, in the same
pull request.

| Requirement | Spec says | Implementation does | Issue | Pinned by |
| --- | --- | --- | --- | --- |
| [DOM-002](01-domain.md#dom-002) | Employees are keyed by full sign-in name | `username` (local part) is unique; a second domain's `jane.doe` is merged into the first | [#104](https://github.com/dnk8n/dtrack/issues/104) | — |
| [DOM-021](01-domain.md#dom-021) | End date not before start date | Not checked | [#99](https://github.com/dnk8n/dtrack/issues/99) | — |
| [DOM-031](01-domain.md#dom-031), [TEAM-002](03-records.md#team-002) | A team with only its lead can be saved | Duplicate key error | [#73](https://github.com/dnk8n/dtrack/issues/73) | — |
| [IDN-005](02-identity-and-access.md#idn-005) | Audience and issuer checked on every request | Signature only | [#8](https://github.com/dnk8n/dtrack/issues/8), [#37](https://github.com/dnk8n/dtrack/issues/37) | — |
| [ONB-004](02-identity-and-access.md#onb-004) | No duplicate on first sign-in | A pre-created different-case username is duplicated | [#83](https://github.com/dnk8n/dtrack/issues/83) | — |
| [PRIV-003](02-identity-and-access.md#priv-003) | Only power can change roles | `basic` can run the lead-role sync for anyone | [#105](https://github.com/dnk8n/dtrack/issues/105) | [TC-SEC-001](../development/test-cases.md#tc-sec-001) |
| [ACC-013](02-identity-and-access.md#acc-013) | Employees may edit their own names and position | Refused (403) | [#106](https://github.com/dnk8n/dtrack/issues/106) | [TC-EMP-106](../development/test-cases.md#tc-emp-106) |
| [ACC-022](02-identity-and-access.md#acc-022) | Only leads (and power) update a project | Anyone who can see it | [#13](https://github.com/dnk8n/dtrack/issues/13) | [TC-RLS-012](../development/test-cases.md#tc-rls-012), [TC-PROJ-105](../development/test-cases.md#tc-proj-105) |
| [ACC-051](02-identity-and-access.md#acc-051) | Time only on projects the user belongs to | Any project | [#12](https://github.com/dnk8n/dtrack/issues/12) | — |
| [SEC-002](02-identity-and-access.md#sec-002) | Privileged routines can't be steered | Unpinned `search_path`; SQL built from summary parameters | [#14](https://github.com/dnk8n/dtrack/issues/14), [#94](https://github.com/dnk8n/dtrack/issues/94) | — |
| [EMP-004](03-records.md#emp-004) | Omitting membership fields leaves memberships alone | Removes them all | [#9](https://github.com/dnk8n/dtrack/issues/9) | — |
| [EMP-005](03-records.md#emp-005) | `is_power` works on create | Ignored on create | [#16](https://github.com/dnk8n/dtrack/issues/16) | — |
| [TEAM-001](03-records.md#team-001) | Duplicate AoE name refused | Updates the existing one's description | [#103](https://github.com/dnk8n/dtrack/issues/103) | — |
| [TEAM-003](03-records.md#team-003) | Changing a team's lead/AoE moves it | Members stay with the old (AoE, lead) | [#102](https://github.com/dnk8n/dtrack/issues/102) | — |
| [TT-003](04-time-and-reporting.md#tt-003) | AoW and activity linked to the project | Not checked by the server | [#98](https://github.com/dnk8n/dtrack/issues/98) | — |
| [TT-004](04-time-and-reporting.md#tt-004), [UI-006](07-user-interface.md#ui-006) | Non-negative; one range for UI and server | Server accepts negatives; UI offers 0.25–15 h, and 0 h for activity id 104 only | [#96](https://github.com/dnk8n/dtrack/issues/96), [#97](https://github.com/dnk8n/dtrack/issues/97) | — |
| [RPT-003](04-time-and-reporting.md#rpt-003) | Totals equal the sum of entries | Periods can be counted once per child for leads/power | [#72](https://github.com/dnk8n/dtrack/issues/72) | — |
| [RPT-006](04-time-and-reporting.md#rpt-006) | Unknown `date_part` / `filter_by` refused | Interpolated into SQL | [#94](https://github.com/dnk8n/dtrack/issues/94) | — |
| [RPT-008](04-time-and-reporting.md#rpt-008) | Fresh data on every call | Declared `IMMUTABLE` | [#95](https://github.com/dnk8n/dtrack/issues/95) | — |
| [UI-018](07-user-interface.md#ui-018) | Tight security headers | CSP allows `unsafe-inline` and local dev origins; no HSTS | [#19](https://github.com/dnk8n/dtrack/issues/19), [#57](https://github.com/dnk8n/dtrack/issues/57) | — |

## Not deviations, but worth knowing

- **One way to refresh keys.** Servers use `ops rotate-keys`; local `make dev`
  still uses the older `rotate-keys.sh` ([#101](https://github.com/dnk8n/dtrack/issues/101)).
- **Restores and power.** Not restoring `power` is the specified behaviour
  ([OPS-043](08-operations.md#ops-043)), which resolves the concern in [#10](https://github.com/dnk8n/dtrack/issues/10)/#11/#32 by design.
- **Org-specific defaults.** The server bundle's image owner defaults to the
  upstream repository's owner ([#29](https://github.com/dnk8n/dtrack/issues/29), [#46](https://github.com/dnk8n/dtrack/issues/46)).
