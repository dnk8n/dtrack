# Developer guide

How to change DTrack safely. Read this once; keep
[AGENTS.md](../../AGENTS.md) (the same rules, condensed) at hand.

## The loop

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../diagrams/contribution-loop.dark.svg">
  <img alt="The loop: spec, catalog, test, implement, green, PR" src="../diagrams/contribution-loop.svg">
</picture>
</p>

1. **Spec first.** Every behaviour is a requirement in
   [docs/spec/](../spec/README.md). New behaviour gets a new id; changed
   behaviour changes the text. If you find code doing something the spec
   doesn't say, that's an issue, not a licence.
2. **Catalog.** Add or update the test cases in
   [test-cases.md](test-cases.md) and cite them from the requirement.
3. **Test first.** Write the test so it fails for the right reason. A test
   that exposes a bug you aren't fixing in this PR is committed as an
   expected failure ([policy](testing.md#policies)).
4. **Implement** in the right layer (below).
5. **Run** the suites that cover it, then `make test` before you push. CI runs
   everything again.
6. **Open a PR** using the template. Call out any edited or deleted test.

`tests/check-test-case-ids.sh` (in CI) keeps the spec, the catalog and the
tests in step: every test id documented, no duplicates, every catalog id
cited by the spec and vice versa.

## Where things go

| To change… | Edit | Notes |
| --- | --- | --- |
| Schema, rules, permissions, API shape | a **new** migration in `dtrack/db/migrations/` (`make migration NAME=…`) | Never edit a merged migration. [How](local-development.md#database-changes) |
| Something only the superuser can do | `dtrack/db/bootstrap/` **and** a manual step for existing servers | Rare. Say so loudly in the PR and the release notes |
| The web app | `dtrack/ui/src/` | `yarn lint`, `yarn type-check`, `yarn test` |
| Server operations (init, backup, restore, keys) | `dtrack/ops/dtrack-ops` | Covered by `make test-ops` and the bundle workflow |
| What a server installs | `deploy/server/` | `install.sh` places files only; never starts or changes containers |
| Local stacks | `docker-compose.yaml`, `config/docker-compose.overrides/{dev,demo,test}.yaml` | Base + dev for real sign-in, + demo for the demo login, + test for the isolated suites |
| Images | `config/dockerfiles/` | Postgres has `production`, `test` and `ops` targets |
| CI and releases | `.github/workflows/` | `ci.yml` (lint, tests), `images.yml` (GHCR), `bundle.yml` (server bundle) |
| Docs | `docs/` | One place per fact; link, don't copy. Diagrams: edit `docs/diagrams/*.mmd`, then `make diagrams` |

## Rules that keep this repo honest

- **One way to do each thing.** Before adding a second mechanism, replace the
  first. Legacy paths get deleted, not documented as alternatives.
- **The database is the security boundary.** Anything the UI hides must also
  be refused by row-level security or grants, with a test at the database or
  API level.
- **Tests: additions are cheap, changes are not.** See
  [testing.md](testing.md#policies).
- **No organisation-specific values** in code or SQL (hostnames, tenants,
  email domains, magic ids). Configuration goes in `.env`; data goes in the
  database ([#46](https://github.com/dnk8n/dtrack/issues/46), [#97](https://github.com/dnk8n/dtrack/issues/97)).
- **The power user is not a fixture.** Tests and sample data act as ordinary
  users and use `power` only where the spec reserves an action for it
  ([fixtures](../../dtrack/dev/fixtures/simulated/README.md)).
- **Pinned versions.** Upgrades are their own PR with their own test run.

## Everyday commands

```sh
make setup            # first time: .env, database, demo stack
make demo | make dev  # start (demo login | real Entra ID sign-in)
make migration NAME=x # new migration file
make migrate          # apply it locally
make test             # all suites in parallel, each in a fresh isolated stack
make test-db | test-api | test-e2e | test-ops | test-ui
make test-inspect-api # bring a finished suite's stack back to poke at it
make precommit        # whitespace, shellcheck, actionlint
make help             # everything else
```

Details: [local-development.md](local-development.md),
[testing.md](testing.md).

## Commits and pull requests

- Branch from `main`; one concern per PR. Small PRs merge faster.
- Commit messages: imperative subject under ~70 characters ("Refuse negative
  durations"), a body that says *why*, and `Fixes #123` where it applies.
- Fill in the [PR template](../../.github/pull_request_template.md): which
  requirements changed, which test cases prove it, any test edited.
- CI must be green: `lint` (UI types, eslint, prettier, pre-commit,
  traceability, test types), `stack-tests` (all suites), `images` and
  `bundle` (the server path).
- Releases: [releasing.md](releasing.md).

## Reading list

1. [Architecture](architecture.md): schemas, roles, the request lifecycle.
2. [Spec chapter 2](../spec/02-identity-and-access.md): who sees what, the
   rules every change must respect.
3. [Testing](testing.md): layers, isolation, CI.
4. [The baseline migration](../../dtrack/db/migrations/20261127000000_baseline.sql)
   and the migrations after it: the application itself.
