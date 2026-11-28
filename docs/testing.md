# Testing

The current codebase is the MVP and a deliberate stability baseline (git tag
`mvp-baseline`). The test suite's job is to **pin the behavior of that
baseline** so consolidation work (docs, CI, tooling, later upgrades) can
proceed without silent regressions. Tests assert behavior contracts — who can
see and do what, what the API promises the UI — not incidental details, so
there is room to grow without rewriting tests.

## Policies

1. **Additions are cheap, changes are not.** Any *edit or deletion* of an
   existing test must be called out and explained in the PR. A test change is
   only acceptable when it legitimately improves the system, and is normally
   accompanied by new tests for the adapted behavior.
2. **Genuine bugs become expected failures, not fixes.** When a test exposes a
   real defect in the application, the application is *not* changed (yet); the
   test is committed and marked expected-fail with the reason:
   pgTAP `todo()`, vitest `test.fails`. When the defect is later fixed, the
   harness reports the test as "unexpectedly passing", which forces removing
   the marker — the test then guards the fix.
3. **Every automated test cites a `TC-…` id** from
   [test-cases.md](test-cases.md), the natural-language catalog. CI fails if a
   test references an undocumented id ([tests/check-test-case-ids.sh](../tests/check-test-case-ids.sh)).

## The layers

Business logic lives in PostgreSQL, so the "unit" level for most of this
system is the database itself.

| Layer | Tool | Where | What it covers |
| --- | --- | --- | --- |
| Database (unit + RLS) | [pgTAP](https://pgtap.org) via `pg_prove` | [tests/db/](../tests/db/) | Schema/role invariants, constraints and triggers, `auth.*` functions, row-level security per persona (`SET ROLE`, exactly what PostgREST does), automatic pm/lead grant/revoke |
| API (functional) | [Vitest](https://vitest.dev) + [jose](https://github.com/panva/jose) | [tests/api/](../tests/api/) | The PostgREST surface with per-persona HS256 JWTs (demo secret): authentication, CRUD through the `api` views, RLS at HTTP level, error codes, the UI↔API contract (PostgREST query features the react-admin data provider depends on) |
| UI unit | [Vitest](https://vitest.dev) + [Testing Library](https://testing-library.com) in jsdom | `dtrack/ui/src/**/*.test.ts(x)` | Component behaviour (the sunburst chart's zoom), plus checks on the production bundle where the dev server hides a difference. `yarn test` in `dtrack/ui`, or `make test-ui`; no stack needed |
| End-to-end | [Playwright](https://playwright.dev) | [tests/e2e/](../tests/e2e/) | Real browser against the demo-mode UI: login/logout, the core create-AoW→activity→project→log-time journey through the cascading selects, dashboard render, non-standard usernames saving with a warning |

### Running locally

```sh
make env     # once: .env and keys from templates
make test    # all suites in parallel; or test-db / test-api / test-e2e / test-ops
```

Notes:

- **Run the suites with the template's power user.** The test environments
  read `.env`, and the suites expect `POSTGRES_USER_APP_POWER` to be
  `Dummy.User@example.com` (the `.env.tpl` value). If your `.env` holds real
  Azure values for `make dev`, the api and e2e suites fail with
  `role "Dummy.User@example.com" does not exist`; put the template value back
  (or keep a separate copy of `.env`) while testing. Known gap (#71).
- **Each suite runs in its own completely isolated environment** — one
  compose project per suite with its own postgres cluster, PostgREST and UI
  on its own host ports, built from the same compose files as dev/demo plus
  [test.yaml](../config/docker-compose.overrides/test.yaml):

  | suite | project | postgres | API | UI |
  | --- | --- | --- | --- | --- |
  | db | `dtrack-test-db` | 5433 | — | — |
  | api | `dtrack-test-api` | 5434 | 3002 | — |
  | e2e | `dtrack-test-e2e` | 5435 | 3001 | 5175 |
  | ops | `dtrack-test-ops` | 5436 | — | — |

  That's why `make test` ([tests/run-all.sh](../tests/run-all.sh)) can run
  them in parallel, with per-suite output grouped at the end (and captured
  under `tests/logs/`). The dev/demo stack is never touched and doesn't
  need to be running.
- **Every runner recreates its environment from the ground up** — tear down
  the suite's previous environment (containers + volume), bootstrap the
  fresh cluster with the real `initdb.sh` (bootstrap + every migration) and
  `power-user.sh`, start the services that suite
  needs ([tests/lib.sh](../tests/lib.sh)). When the run ends the containers
  are **stopped, not removed**: `make test-inspect-<suite>` brings the
  environment back for post-mortem or debugging — it never reruns tests,
  the run's data is still in its volume — until the suite's next run
  clobbers and replaces it.
- **Ops tests** ([run-ops-tests.sh](../tests/run-ops-tests.sh)) exercise the
  server's operations path through the same `dtrack-ops` commands a server
  runs: backup, a refused restore over existing data, wipe, init, restore
  (same users, roles and audit history), and `rotate-keys` into a keys
  volume (needs outbound HTTPS to Microsoft). The
  [bundle workflow](../.github/workflows/bundle.yml) additionally installs
  the release bundle on the CI runner exactly as a server would and runs
  init, backup and a key rotation with a PostgREST reload against it.
- **DB tests** run pg_prove inside the test cluster. pgTAP and pg_prove come
  from the postgres image's `test` build target, which the dev compose
  override selects; production builds use the `production` target and carry
  no test tooling.
- The test UI is its own image (`react-admin:test`) because the API base URI
  is baked in at Vite build time — hence the e2e suite owning port 3001,
  which the baked URI and the nginx CSP reference. It rebuilds from cache in
  seconds after the first build.
- A full parallel run costs about a minute once images are cached
  (environment recreation ~20–30 s per suite, overlapped).

## CI

[.github/workflows/ci.yml](../.github/workflows/ci.yml) runs on every PR and
push to main:

- **lint** — UI type-check, eslint and prettier in check mode (no fixes),
  pre-commit hooks (whitespace, shellcheck, terraform, actionlint),
  test-case-id check, `tsc --noEmit` on `tests/`.
- **stack-tests** — `tests/run-all.sh`, exactly as locally: all suites
  in parallel, each recreating its isolated environment; the dev stack is
  not started in CI at all. On failure it uploads the per-suite logs, the
  Playwright report/traces, and each test environment's container logs as
  artifacts.

## Known defects pinned by expected-fail tests

These were found while writing the baseline suite. They are real application
issues, deliberately **not fixed yet** (the application is frozen); each has an
expected-fail test that will flip when it is fixed.

| Test case | Defect | Root cause |
| --- | --- | --- |
| TC-RLS-012 / TC-PROJ-105 | Any project member can update the project (name, dates, description) | `select_projects_policy` on `internal.projects` was created without `FOR SELECT`, making it a permissive `FOR ALL` policy whose USING clause also authorizes UPDATE/DELETE ([014.schema.policies.sql](../dtrack/db/migrations/20261127000000_baseline.sql), section `014.schema.policies.sql`) |
| TC-EMP-106 | Employees cannot edit their own profile (403) although `update_users_policy` intends self-updates | `internal.employees_upsert` writes via `INSERT … ON CONFLICT DO UPDATE`, and only `power` has INSERT on `auth.users` ([015.schema.employees.sql](../dtrack/db/migrations/20261127000000_baseline.sql), section `015.schema.employees.sql`) |
| TC-SEC-001 | `basic` can execute `internal.aoe_teams_grant_or_revoke_privs`, a SECURITY DEFINER function that grants/revokes the `lead` role | Explicit `GRANT EXECUTE … TO basic`, flagged `TODO: This is potentially insecure, fix` in [013.project_aoe_functions.sql](../dtrack/db/migrations/20261127000000_baseline.sql), section `013.project_aoe_functions.sql` |

Worth knowing, but pinned as current behavior rather than xfail: `Prefer:
return=representation` returns null generated ids because the INSTEAD OF
triggers return `NEW` as-is (TC-API-205), and demo-mode onboarding is
impossible by design — `api.onboard` validates real Azure tokens in-database
(TC-ONB-101/TC-ONB-001).

## Design decisions & self-review

Decisions made building this, with the trade-offs considered:

1. **pgTAP baked into a `test` image stage** (revised 2026-07-15; originally
   apt-installed into the running container while image changes were out of
   scope). The Dockerfile's final `test` stage layers pgTAP/pg_prove on top
   of `production`; the base compose file pins `target: production` so
   deploys are byte-identical to before, and the dev override selects
   `target: test`. Test runs are now offline-capable and deterministic, and
   the container is fully ephemeral — nothing is installed at runtime.
2. **Markdown catalog over a test-management system.** Kiwi TCMS/TestLink
   style tools add a server, accounts and drift risk for a one-team repo;
   markdown + a CI grep gives ids, review-in-PR and zero infrastructure.
   *Revisit* if non-engineers need to author cases or the catalog outgrows a
   single file.
3. **TypeScript everywhere above SQL.** Vitest for API tests instead of
   pytest/Hurl keeps one language across UI, API tests and E2E, one lockfile,
   one `npm ci` in CI. The `tests/` package is fully separate from
   `dtrack/ui` so the app's frozen `package.json`/`yarn.lock` (which feed the
   production image build) are never touched.
4. **E2E authenticates via demo mode, not MSAL.** The demo login signs the
   same JWT shape PostgREST validates in production; only the signature
   scheme (HS256 shared secret vs Azure JWKS) differs, and that half is
   pinned by TC-AUTH-102/103. Real-MSAL login and onboarding remain a manual
   staging check (TC-ONB-001). Testing MSAL itself would mean automating a
   third-party login page — brittle and out of scope.
5. **UI unit tests live in `dtrack/ui`** (Vitest + Testing Library, jsdom).
   They were deferred while the UI package was frozen; since the dependency
   upgrade they run in the CI lint job with `yarn test`. Almost all logic
   still lives in SQL, so they target the UI's own behaviour, starting with
   the sunburst chart (TC-UI-003/004).
6. **CI boots the real compose stack** rather than service containers or
   mocks: the exact images production runs, bootstrapped by the real
   `initdb.sh`. Slower (image build dominates; ~10 min uncached) but it tests
   reality, including the bootstrap scripts themselves. *Revisit*: add Docker
   layer caching (`docker/build-push-action` with GHA cache) when the cycle
   time starts to hurt.
7. **Assertions are deliberately loose where the contract is fuzzy** — e.g.
   "status ≥ 400" where PostgREST's exact code may change across upgrades,
   exact codes (`42501`, `23514`) where they are the contract. List/count
   assertions filter by run-scoped names so suites tolerate existing data.
8. **Parallel across suites, sequential within a suite.** Each suite owns an
   environment, so `make test` runs the three suites concurrently; *inside*
   a suite, tests still run sequentially (vitest `fileParallelism: false`,
   Playwright `workers: 1`) because they share that suite's database.
   Finer-grained parallelism would need per-worker environments — not worth
   it at this size.
9. **Fully isolated per-suite test environments, recreated per runner
   invocation and stopped afterwards** (Dean's design, 2026-07-16; two
   earlier iterations — prefix-based data cleanup, then template-cloned
   databases inside the shared dev cluster — were superseded). A compose
   project per suite gives each its own cluster, PostgREST and UI on its own
   ports, so the bootstrap runs verbatim (no cluster-wide role collisions,
   no PostgREST rebinding, no grant leakage), suites parallelize trivially,
   and teardown is `docker compose down --volumes`. Ending a run with `stop`
   keeps every run's final state retrievable (`make test-inspect-<suite>`)
   at zero idle cost. Trade-off: ~20–30 s recreate per suite and extra
   images on disk; accepted for the simpler mental model — dev and test
   share nothing, suites share nothing.

Known gaps, on purpose: no load/performance tests, no visual regression, no
mutation testing, no property-based RLS fuzzing (a future TC-SEC series),
UI unit level still thin. The catalog marks these `planned` where concrete.
