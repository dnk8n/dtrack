# Testing

The tests are the executable half of the [specification](../spec/README.md):
every requirement cites the test cases that check it, and every test case in
the [catalog](test-cases.md) is cited by a requirement. Tests assert
behaviour contracts (who can see and do what, what the API promises the UI),
not incidental details, so the implementation can be refactored freely
underneath them.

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
   [test-cases.md](test-cases.md), the natural-language catalog, and every
   catalog id is cited by a spec requirement. CI fails on an undocumented id,
   a duplicate id, or a catalog id the spec doesn't cite (or the reverse)
   ([tests/check-test-case-ids.sh](../../tests/check-test-case-ids.sh)).

## The layers

Business logic lives in PostgreSQL, so the "unit" level for most of this
system is the database itself.

| Layer | Tool | Where | What it covers |
| --- | --- | --- | --- |
| Database (unit + RLS) | [pgTAP](https://pgtap.org) via `pg_prove` | [tests/db/](../../tests/db/) | Schema/role invariants, constraints and triggers, `auth.*` functions, row-level security per persona (`SET ROLE`, exactly what PostgREST does), automatic pm/lead grant/revoke |
| API (functional) | [Vitest](https://vitest.dev) + [jose](https://github.com/panva/jose) | [tests/api/](../../tests/api/) | The PostgREST surface with per-persona HS256 JWTs (demo secret): authentication, CRUD through the `api` views, RLS at HTTP level, error codes, the UI↔API contract (PostgREST query features the react-admin data provider depends on) |
| UI unit | [Vitest](https://vitest.dev) + [Testing Library](https://testing-library.com) in jsdom | `dtrack/ui/src/**/*.test.ts(x)` | Component behaviour (the sunburst chart's zoom), plus checks on the production bundle where the dev server hides a difference. `yarn test` in `dtrack/ui`, or `make test-ui`; no stack needed |
| End-to-end | [Playwright](https://playwright.dev) | [tests/e2e/](../../tests/e2e/) | Real browser against the demo-mode UI: login/logout, the core create-AoW→activity→project→log-time journey through the cascading selects, dashboard render, non-standard usernames saving with a warning |
| Operations | Bash + the real `dtrack-ops` commands; the bundle workflow | [tests/run-ops-tests.sh](../../tests/run-ops-tests.sh), [bundle.yml](../../.github/workflows/bundle.yml) | Backup, refused restore over data, wipe + init + restore with the same users, roles and audit history, power after restore, key rotation ([TC-OPS-002](test-cases.md#tc-ops-002)…006); installing the release bundle as a server would, upgrades, refusing a broken `.env`, init/backup/rotation on the installed stack ([TC-OPS-007](test-cases.md#tc-ops-007)…011) |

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
  (or keep a separate copy of `.env`) while testing. Known gap ([#71](https://github.com/dnk8n/dtrack/issues/71)).
- **Each suite runs in its own completely isolated environment** — one
  compose project per suite with its own postgres cluster, PostgREST and UI
  on its own host ports, built from the same compose files as dev/demo plus
  [test.yaml](../../config/docker-compose.overrides/test.yaml):

  | suite | project | postgres | API | UI |
  | --- | --- | --- | --- | --- |
  | db | `dtrack-test-db` | 5433 | — | — |
  | api | `dtrack-test-api` | 5434 | 3002 | — |
  | e2e | `dtrack-test-e2e` | 5435 | 3001 | 5175 |
  | ops | `dtrack-test-ops` | 5436 | — | — |

  That's why `make test` ([tests/run-all.sh](../../tests/run-all.sh)) can run
  them in parallel, with per-suite output grouped at the end (and captured
  under `tests/logs/`). The dev/demo stack is never touched and doesn't
  need to be running.
- **Every runner recreates its environment from the ground up** — tear down
  the suite's previous environment (containers + volume), bootstrap the
  fresh cluster with the real `initdb.sh` (bootstrap + every migration) and
  `power-user.sh`, start the services that suite
  needs ([tests/lib.sh](../../tests/lib.sh)). When the run ends the containers
  are **stopped, not removed**: `make test-inspect-<suite>` brings the
  environment back for post-mortem or debugging — it never reruns tests,
  the run's data is still in its volume — until the suite's next run
  clobbers and replaces it.
- **Ops tests** ([run-ops-tests.sh](../../tests/run-ops-tests.sh)) exercise the
  server's operations path through the same `dtrack-ops` commands a server
  runs: backup, a refused restore over existing data, wipe, init, restore
  (same users, roles and audit history), and `rotate-keys` into a keys
  volume (needs outbound HTTPS to Microsoft). The
  [bundle workflow](../../.github/workflows/bundle.yml) additionally installs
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

[.github/workflows/ci.yml](../../.github/workflows/ci.yml) runs on every PR and
push to main:

- **lint** — UI type-check, eslint and prettier in check mode (no fixes),
  pre-commit hooks (whitespace, shellcheck, actionlint),
  test-case-id check, `tsc --noEmit` on `tests/`.
- **stack-tests** — `tests/run-all.sh`, exactly as locally: all suites
  in parallel, each recreating its isolated environment; the dev stack is
  not started in CI at all. On failure it uploads the per-suite logs, the
  Playwright report/traces, and each test environment's container logs as
  artifacts.

## Known defects pinned by expected-fail tests

Real defects found by tests are committed as expected failures and listed,
with their issues, in [the spec's deviations](../spec/deviations.md). Today
those are [TC-RLS-012](test-cases.md#tc-rls-012) / [TC-PROJ-105](test-cases.md#tc-proj-105) ([#13](https://github.com/dnk8n/dtrack/issues/13)), [TC-EMP-106](test-cases.md#tc-emp-106) ([#106](https://github.com/dnk8n/dtrack/issues/106)) and [TC-SEC-001](test-cases.md#tc-sec-001)
([#105](https://github.com/dnk8n/dtrack/issues/105)). Making one pass means the bug is fixed: remove the marker, delete the
deviation row, and the test guards the fix from then on.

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
   pinned by [TC-AUTH-102](test-cases.md#tc-auth-102)/103. Real-MSAL login and onboarding remain a manual
   staging check ([TC-ONB-001](test-cases.md#tc-onb-001)). Testing MSAL itself would mean automating a
   third-party login page — brittle and out of scope.
5. **UI unit tests live in `dtrack/ui`** (Vitest + Testing Library, jsdom).
   They were deferred while the UI package was frozen; since the dependency
   upgrade they run in the CI lint job with `yarn test`. Almost all logic
   still lives in SQL, so they target the UI's own behaviour, starting with
   the sunburst chart ([TC-UI-003](test-cases.md#tc-ui-003)/004).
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
