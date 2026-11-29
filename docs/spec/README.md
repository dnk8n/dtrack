# DTrack specification

This specification is the **source of truth** for what DTrack is and does.
The code in this repository is one implementation of it. Someone with only
this directory should be able to build a compatible DTrack in any stack
(another database, an application server, a different UI framework) and
pass the same test catalog. We don't plan to support other implementations;
that is the bar the spec is written to.

When the code and the spec disagree, one of them is wrong, and which one is
always written down: either the spec changes in the same pull request as the
code, or the difference is listed in [deviations.md](deviations.md) with the
GitHub issue that tracks it.

## Chapters

| # | Chapter | Covers |
| --- | --- | --- |
| 1 | [Domain](01-domain.md) | Concepts, records and the invariants every record obeys |
| 2 | [Identity and access](02-identity-and-access.md) | Sign-in, onboarding, roles, who may see and change what |
| 3 | [Managing records](03-records.md) | Employees, projects, teams, areas of work, activities: create, update, delete and their side effects |
| 4 | [Time and reporting](04-time-and-reporting.md) | Time entries, the summary, the calendar and exports |
| 5 | [Audit, settings and FAQs](05-audit-settings-faqs.md) | Change history, the custom favicon, FAQs |
| 6 | [HTTP interface](06-http-interface.md) | The reference binding of all of the above to HTTP, which the UI depends on |
| 7 | [User interface](07-user-interface.md) | What the web app must offer each role |
| 8 | [Operations](08-operations.md) | Configuration, lifecycle commands, backups, key rotation, releases |
| — | [Deviations](deviations.md) | Where the current implementation does not yet meet the spec |

## How to read a requirement

Each requirement has a stable id, a statement, and its evidence:

> **TT-002** A time entry's duration MUST be a whole multiple of 15 minutes.
> *Verified by:* [TC-TT-001](../development/test-cases.md#tc-tt-001), [TC-TT-002](../development/test-cases.md#tc-tt-002), [TC-TT-105](../development/test-cases.md#tc-tt-105).

- **Ids** are `<AREA>-<NNN>` and never reused. A withdrawn requirement keeps
  its id with the text *Withdrawn* and the reason.
- **Keywords.** MUST, MUST NOT, SHOULD, SHOULD NOT and MAY are used as in
  [RFC 2119](https://www.rfc-editor.org/rfc/rfc2119). Anything else is
  explanation, not a requirement.
- **Verified by** lists the test cases in
  [the test case catalog](../development/test-cases.md) that check the
  requirement. A requirement with no test case says *Not yet verified* and,
  where known, the issue that will add one.
- **Deviation** marks a requirement the current implementation breaks, with
  the issue. The failing behaviour is pinned by an expected-fail test where
  one exists, so fixing the bug flips the test (see the
  [testing policy](../development/testing.md#policies)).

Area codes: `DOM` domain, `IDN` identity, `ONB` onboarding, `ROLE` roles,
`ACC` access, `PRIV` automatic privileges, `EMP` employees, `PRJ` projects,
`TEAM` teams, `REF` reference data, `TT` time entries, `RPT` reporting,
`AUD` audit, `FAV` favicon, `FAQ` FAQs, `API` HTTP interface, `UI` user
interface, `OPS` operations, `SEC` cross-cutting security.

## What is deliberately not specified

- **Technology.** PostgreSQL, PostgREST, react-admin, Docker and Microsoft
  Entra ID are how this implementation meets the spec. The spec names them
  only where they are part of an external contract: the identity provider's
  token format (chapter 2), and the HTTP query syntax the reference UI uses
  (chapter 6).
- **Layout and styling** of the UI beyond what each role must be able to do.
- **Performance targets.** None are set yet (see [#48](https://github.com/dnk8n/dtrack/issues/48)–[#50](https://github.com/dnk8n/dtrack/issues/50)).

## Changing the spec

1. Change the requirement text here first, in the same pull request as the
   code and tests. Behaviour that isn't in the spec isn't a feature: either
   specify it or remove it.
2. New behaviour gets a new id; never renumber.
3. Every test case in the catalog is cited by at least one requirement, and
   every test case a requirement cites exists. CI checks both
   ([tests/check-test-case-ids.sh](../../tests/check-test-case-ids.sh)).
4. When you find the code doing something the spec doesn't say, or saying
   something the code doesn't do, open an issue and add a row to
   [deviations.md](deviations.md). Don't silently pick one.
