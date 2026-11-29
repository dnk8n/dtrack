## What and why

<!-- One or two sentences. Link the issue: Fixes #123 -->

## Spec

<!-- Requirement ids added or changed (e.g. ACC-022), or "no behaviour change". -->

- [ ] `docs/spec/` describes the behaviour after this PR
- [ ] Deviations table updated if a known gap was opened or closed

## Tests

<!-- Test case ids added (TC-...). -->

- [ ] New/changed behaviour has test cases in `docs/development/test-cases.md`, cited by the spec
- [ ] **Edited or deleted tests are listed here with the reason** (or: none)
- [ ] `make test` passes locally (or say which suites you ran)

## Database (delete if not touched)

- [ ] A new migration; no merged migration edited
- [ ] Runs as `admin`; any superuser step is in `dtrack/db/bootstrap/` and called out for release notes
- [ ] Access rules enforced in the database, with a pgTAP or API test

## Operations (delete if not touched)

- [ ] New `.env` settings are in `deploy/server/env.tpl`, `.env.tpl` and spec [OPS-010](../docs/spec/08-operations.md#ops-010)
- [ ] Operator docs (`docs/operations/`) updated
