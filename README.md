<div align="center">

# DTrack

**Time tracking for teams, where the database *is* the application.**

[![CI](https://github.com/dnk8n/dtrack/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/dnk8n/dtrack/actions/workflows/ci.yml?query=branch%3Amain)
[![Images](https://github.com/dnk8n/dtrack/actions/workflows/images.yml/badge.svg?branch=main)](https://github.com/dnk8n/dtrack/actions/workflows/images.yml?query=branch%3Amain)
[![Release](https://img.shields.io/github/v/release/dnk8n/dtrack?include_prereleases&sort=semver)](https://github.com/dnk8n/dtrack/releases/latest)
[![License](https://img.shields.io/github/license/dnk8n/dtrack)](LICENSE)

</div>

People log the time they spend on projects. Project leads staff their
projects; line managers see and correct their team's hours; everyone gets a
dashboard of where their time went. Who may see what is decided by the
relationships in the data, and enforced by PostgreSQL itself on every
request, so no client, script or future feature can step around it.

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/diagrams/architecture.dark.svg">
  <img alt="DTrack architecture: browser, Entra ID, REST API, PostgreSQL" src="docs/diagrams/architecture.svg">
</picture>
</p>

- **SQL-first.** Business rules, validation and authorization live in the
  database. The REST API is generated from it ([PostgREST](https://postgrest.org));
  the UI is a thin [react-admin](https://marmelab.com/react-admin/) app.
  There is no application server to secure or scale.
- **Every user is a database role.** Row-level security decides, per row,
  what each person sees: their own time, their team's, their projects'.
- **Every change is audited**, column by column: who, when, old and new value.
- **Self-hosted on one server.** One compose file, one `.env`, a cron file.
  Backups and signing-key rotation run themselves.

## Find your way in

| You are… | Start here |
| --- | --- |
| 🧭 **Evaluating DTrack** for your organisation | [**Overview**](docs/overview/README.md): what it does, who sees what, why it's built this way, what adopting it takes |
| 🛠️ **Running it** in production | [**Operations guide**](docs/operations/README.md): install, upgrade, back up, restore, troubleshoot |
| 💻 **Contributing code**, or an **AI agent** integrating with it | [**Developer guide**](docs/development/README.md) and [**AGENTS.md**](AGENTS.md) |
| 📊 **Exploring the data** with SQL | [**Data guide**](docs/data/README.md): the model, the audit log, ready-made queries |
| 📐 **Building against it**, or settling what's correct | [**Specification**](docs/spec/README.md): the source of truth every other page and the code follow |

## Try it in two minutes

You need Docker with the compose plugin.

```sh
git clone https://github.com/dnk8n/dtrack.git && cd dtrack
make setup      # .env from the template, create the database, start in demo mode
```

Open <http://localhost:5174> and sign in as `Dummy.User@example.com`. Demo
mode signs you in without a password or Microsoft account, as any existing
user, so it's for your machine only. The API is at <http://localhost:3000>
and its browser at <http://localhost:8080>.

## How it fits together

| Piece | What it is | Where |
| --- | --- | --- |
| Database | PostgreSQL 15: schema, rules, row-level security, [Cyan Audit](config/dockerfiles/postgres/vendor/README.md) | [`dtrack/db/`](dtrack/db/) |
| API | PostgREST over the `api` schema | configured in [`deploy/server/compose.yaml`](deploy/server/compose.yaml) |
| Web app | react-admin + Vite + TypeScript, served by nginx | [`dtrack/ui/`](dtrack/ui/) |
| Operations | `dtrack-ops`: init, migrate, backup, restore, keys, power user | [`dtrack/ops/`](dtrack/ops/) |
| Server bundle | compose file, `.env` template, cron, installer | [`deploy/server/`](deploy/server/) |
| Tests | pgTAP, API (Vitest), E2E (Playwright), UI unit, ops | [`tests/`](tests/), [`dtrack/ui/src`](dtrack/ui/src/) |
| Docs | this README's links, plus the spec | [`docs/`](docs/README.md) |

## Status

Pre-1.0 (`0.y.z`): the first production installation is being prepared.
The work right now is making every behaviour specified, tested and safe to
change; known gaps are tracked as issues and listed in the spec's
[deviations](docs/spec/deviations.md). Releases:
[GitHub Releases](https://github.com/dnk8n/dtrack/releases/latest).

## License

[MIT](LICENSE).
