# 8. Operations

What an installation is made of, how it is configured, and the lifecycle
commands an operator relies on. The step-by-step procedures are in the
[operations guide](../operations/README.md); this chapter is what those
procedures may rely on.

## 8.1 Shape of an installation

<a id="ops-001"></a>**OPS-001** An installation MUST be one organisation on one server under one
public hostname `HOST`, serving the web app at `https://HOST/`, the API at
`https://HOST/api` and an interactive API browser at `https://HOST/swagger`.
*Verified by:* [TC-OPS-007](../development/test-cases.md#tc-ops-007); stage 9 of the server install.

<a id="ops-002"></a>**OPS-002** Only the TLS-terminating entry point MAY accept connections from
outside the server, on ports 80 and 443. Port 80 MUST only redirect to HTTPS
and answer certificate challenges. The database and API MUST NOT be
reachable from outside.
*Verified by:* stage 9 of the server install (manual).

<a id="ops-003"></a>**OPS-003** The certificate for `HOST` MUST be obtained and renewed
automatically (ACME HTTP-01), with no DNS provider credentials and no
wildcard.
*Verified by:* stage 9 of the server install (manual).

<a id="ops-004"></a>**OPS-004** The database server MUST be able to reach the identity provider
over HTTPS (onboarding validates tokens from there, [ONB-001](02-identity-and-access.md#onb-001)), and SHOULD NOT
be able to reach the organisation's internal networks.
*Verified by:* stage 6 of the server install (manual).

<a id="ops-005"></a>**OPS-005** Every service MUST restart by itself after a crash or reboot, and
MUST cap its own logs (10 MB × 5 files per container in the reference
deployment).
*Verified by:* stage 12 of the server install (manual).

## 8.2 Configuration

<a id="ops-010"></a>**OPS-010** All of an installation's settings MUST live in one file
(`.env`, mode 600) next to the stack definition:

| Setting | Meaning | Required |
| --- | --- | --- |
| `HOST` | Public hostname | yes |
| `ACME_EMAIL` | Certificate account contact | yes |
| `AZURE_TENANT_ID` | Identity provider tenant, a GUID (never a domain name) | yes |
| `AZURE_CLIENT_ID` | Application (client) id | yes |
| `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB` | Database superuser and maintenance database | yes |
| `POSTGRES_PASSWORD_APP` | Password of the API's login role | yes |
| `POSTGRES_PASSWORD_APP_ADMIN` | Password of the schema owner, which runs migrations | yes |
| `BACKUP_DIR`, `BACKUP_GID`, `RETAIN_DAYS` | Where backups go, which group may read them, days kept (default 7) | `BACKUP_DIR` |
| `PGRST_DB_ANON_ROLE`, `PGRST_JWT_ROLE_CLAIM_KEY` | Fixed: `anon`, `$.preferred_username` | yes |
| `PALETTE_PRIMARY`, `PALETTE_SECONDARY` | UI theme colours ([UI-019](07-user-interface.md#ui-019)) | no |

*Verified by:* [TC-OPS-007](../development/test-cases.md#tc-ops-007), [TC-OPS-009](../development/test-cases.md#tc-ops-009).

<a id="ops-011"></a>**OPS-011** The installation MUST refuse to start, or to install, when a
required setting is empty or missing, when `HOST` is still the template's
example, or when `AZURE_TENANT_ID` isn't a GUID.
*Verified by:* [TC-OPS-009](../development/test-cases.md#tc-ops-009).

<a id="ops-012"></a>**OPS-012** Release artefacts MUST contain no secrets and no per-installation
settings. Switching the identity provider tenant MUST need only new settings
and a key refresh ([OPS-031](#ops-031)), never a rebuild.
*Verified by:* [TC-OPS-007](../development/test-cases.md#tc-ops-007) (installs public images with the example tenant).

## 8.3 Database lifecycle

<a id="ops-020"></a>**OPS-020 `init`.** One idempotent command MUST bring the database up to
date, safe to run at any time: on an empty server it creates everything
(database, roles, audit log); on every run it sets the two application
passwords from the settings and applies pending migrations; if the signing
keys are missing it fetches them. It MUST NOT create any employee.
*Verified by:* [TC-OPS-004](../development/test-cases.md#tc-ops-004), [TC-OPS-010](../development/test-cases.md#tc-ops-010).

<a id="ops-021"></a>**OPS-021 Migrations.** Schema changes MUST be applied as an ordered list of
migrations, each atomic (a failed one changes nothing), recorded in the
database so each runs once. Migrations are forward-only: an applied
migration is never edited. `migrate` applies pending ones and `status` lists
each with whether it is applied.
*Verified by:* [TC-OPS-010](../development/test-cases.md#tc-ops-010); every test suite builds its database by running
every migration.

<a id="ops-022"></a>**OPS-022 `power-user <sign-in name>`.** MUST create the employee if needed
and grant `power`. Idempotent. It is the only operator path to `power`
([ROLE-003](02-identity-and-access.md#role-003)).
*Verified by:* [TC-OPS-005](../development/test-cases.md#tc-ops-005), [TC-OPS-010](../development/test-cases.md#tc-ops-010).

<a id="ops-023"></a>**OPS-023** An operator MUST be able to open an SQL session on the
application database as the schema owner (`ops psql`).
*Verified by:* Not yet verified. A read-only role for analysts is [#100](https://github.com/dnk8n/dtrack/issues/100).

## 8.4 Signing keys

<a id="ops-030"></a>**OPS-030 `rotate-keys`.** MUST download the tenant's published signing keys,
refuse a response that isn't a key set with at least one key (keeping the
current keys), write them only when they changed (ignoring order), make them
readable by the API only, and make the running API use them without a
restart.
*Verified by:* [TC-OPS-006](../development/test-cases.md#tc-ops-006), [TC-OPS-011](../development/test-cases.md#tc-ops-011).

<a id="ops-031"></a>**OPS-031** Key refresh MUST run on a schedule at least every 6 hours.
*Verified by:* [TC-OPS-008](../development/test-cases.md#tc-ops-008) (the installed schedule).

## 8.5 Backup and restore

<a id="ops-040"></a>**OPS-040 `backup`.** MUST write one file `dtrack-<UTC timestamp>.tar` into
the backup directory, holding the application data (without schema, audit
log or migration history) and the audit log, readable by its owner and the
backup group only (mode 640). The file MUST appear only once complete.
*Verified by:* [TC-OPS-002](../development/test-cases.md#tc-ops-002), [TC-OPS-010](../development/test-cases.md#tc-ops-010).

<a id="ops-041"></a>**OPS-041** After a successful backup, and only then, backups older than
`RETAIN_DAYS` days MUST be deleted. The reference schedule is nightly.
*Verified by:* [TC-OPS-008](../development/test-cases.md#tc-ops-008) (the installed schedule). Pruning is not yet
verified.

<a id="ops-042"></a>**OPS-042 `restore <file>`.** MUST load a backup (the file, or a directory
holding the same two parts) into a database that `init` has just created and
that has no employees, and MUST refuse otherwise. It loads the data, then
the audit log (refusing if any part of the audit history would be skipped),
moves the transaction counter past the restored history ([AUD-005](05-audit-settings-faqs.md#aud-005)), and
recreates every employee's identity with `basic`, `pm` and `lead` as the
data implies.
*Verified by:* [TC-OPS-003](../development/test-cases.md#tc-ops-003), [TC-OPS-004](../development/test-cases.md#tc-ops-004), [TC-OPS-001](../development/test-cases.md#tc-ops-001) (manual).

<a id="ops-043"></a>**OPS-043** `power` is not part of a backup. After a restore it MUST be
granted again with `power-user` ([OPS-022](#ops-022)).
*Verified by:* [TC-OPS-005](../development/test-cases.md#tc-ops-005). See also [#10](https://github.com/dnk8n/dtrack/issues/10) and [#32](https://github.com/dnk8n/dtrack/issues/32).

<a id="ops-044"></a>**OPS-044** A backup MUST restore into the release it was taken from, and
into later releases whose migrations don't change the shape of existing
tables.
*Verified by:* [TC-OPS-004](../development/test-cases.md#tc-ops-004) (same release).

## 8.6 Releases and installation

<a id="ops-050"></a>**OPS-050** Releases MUST be versioned `vMAJOR.MINOR.PATCH` (0.y.z until the
first stable production release). Each release publishes the database,
operations and web app images tagged `X.Y.Z`, `X.Y` and `sha-<7>`, and a
server bundle (`dtrack-server-X.Y.Z.tar.gz` with a `.sha256`) whose stack
definition pins those images.
*Verified by:* the images and bundle workflows (CI).

<a id="ops-051"></a>**OPS-051** Installing or upgrading from a bundle MUST only place files: it
never starts, stops or changes containers or data. It MUST create `.env`
(with generated database passwords) only when absent, never overwrite an
existing one, append settings that are new in the release with their
defaults and list them, keep the previous stack definition, and replace the
schedule file.
*Verified by:* [TC-OPS-007](../development/test-cases.md#tc-ops-007), [TC-OPS-008](../development/test-cases.md#tc-ops-008).

<a id="ops-052"></a>**OPS-052** An upgrade is: take a backup, run `init` (which applies the new
release's migrations while the old API keeps serving), then restart onto the
new images. If a migration fails, nothing changed and the previous stack
definition can be started again.
*Verified by:* Procedure (manual).

## 8.7 Local environments

<a id="ops-060"></a>**OPS-060** A developer MUST be able to run the whole system locally with one
command from a fresh clone (`make setup`), in demo mode, using the same
database lifecycle commands as servers ([OPS-020](#ops-020)).
*Verified by:* CI (`make env` then `tests/run-all.sh`).

<a id="ops-061"></a>**OPS-061** Each automated test suite MUST run in its own isolated, freshly
created environment, so suites can run in parallel and never touch the
developer's data.
*Verified by:* CI (`tests/run-all.sh`).
