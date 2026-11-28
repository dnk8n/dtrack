# AGENTS.md

Context for AI coding agents (and humans in a hurry). The full version is
[docs/development/README.md](docs/development/README.md).

## What this is

DTrack: time tracking with per-row access control. PostgreSQL 15 holds the
data **and** the rules (row-level security, triggers, grants); PostgREST
serves the `api` schema as REST; a react-admin SPA is the UI; Microsoft
Entra ID signs people in and the token's `preferred_username` becomes the
Postgres role. No application server.

## Source of truth

1. **[docs/spec/](docs/spec/README.md)** says what the system must do
   (requirement ids like `ACC-022`). If code and spec disagree, the spec wins
   unless [deviations.md](docs/spec/deviations.md) lists the gap with an
   issue.
2. **[docs/development/test-cases.md](docs/development/test-cases.md)** says
   how each requirement is checked (`TC-…` ids, cited by the spec).
3. Code implements both.

Change behaviour in that order: spec → catalog → failing test → code.
`tests/check-test-case-ids.sh` fails CI if they drift.

## Repo map

| Path | What |
| --- | --- |
| `dtrack/db/migrations/` | dbmate migrations (the application). Forward-only |
| `dtrack/db/bootstrap/` | Superuser-only setup (roles, extensions, Cyan Audit) |
| `dtrack/ui/` | React-admin app (Vite, TypeScript, Vitest) |
| `dtrack/ops/dtrack-ops` | The ops CLI: init, migrate, status, power-user, rotate-keys, backup, restore, psql |
| `deploy/server/` | Server release bundle: compose, env template, cron, `install.sh` |
| `config/dockerfiles/` | Images: postgres (`production`/`test`/`ops`), react-admin |
| `config/docker-compose.overrides/` | `dev`, `demo`, `test` overlays for the base `docker-compose.yaml` |
| `tests/` | `db/` pgTAP, `api/` Vitest over HTTP, `e2e/` Playwright, `run-ops-tests.sh` |
| `docs/` | spec, overview, operations, development, data |

## Commands

```sh
make setup                 # first run: .env, db, demo stack (http://localhost:5174)
make migration NAME=x      # new migration; then make migrate
make test                  # every suite, isolated stacks, in parallel
make test-db | test-api | test-e2e | test-ops | test-ui
cd dtrack/ui && yarn lint && yarn type-check && yarn test
./tests/check-test-case-ids.sh
make precommit
```

Docker is required for everything except the UI unit tests.

## Invariants: never break these

- **Never edit a merged migration.** Add a new one. Migrations run as
  `admin`, not superuser; superuser-only work goes in `bootstrap/` plus a
  documented manual step.
- **Security lives in the database.** A UI check is never enough; add the
  RLS/grant and a pgTAP or API test.
- **Tests:** adding is free; editing or deleting one must be called out in the
  PR with the reason. A real bug you aren't fixing becomes an expected-fail
  test (`todo` in pgTAP, `test.fails` in Vitest) plus an issue.
- **TC ids are never reused.** New test, new id, catalog row, spec citation.
- **The `power` role is "God mode".** Fixtures and tests act as ordinary
  users (`basic`, leads); use power only for actions the spec reserves for
  it.
- **No organisation-specific values** (domains, tenant ids, hostnames, magic
  row ids) in code or SQL.
- **Demo mode is local only.** Its signing secret is public by design.
- **One way to do each thing.** Replace, don't add an alternative. No
  Terraform, no Ansible, no GitHub Actions touching servers.
- **Pinned versions** for images and tools; upgrades are their own PR.

## Pull requests

Use [the template](.github/pull_request_template.md). Reference issues as
`#123` and requirements by id. Keep one concern per PR; CI (`lint`,
`stack-tests`, `images`, `bundle`) must be green.
