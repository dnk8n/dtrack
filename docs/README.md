# DTrack documentation

One place for each thing. If two pages seem to say different things, the
[specification](spec/README.md) is right and the other page is a bug.

```mermaid
flowchart TB
    spec[["📐 Specification<br/>what DTrack must do"]]
    tests["✅ Test case catalog<br/>how each promise is checked"]
    code["⚙️ Implementation<br/>this repository"]
    spec -->|every requirement cites| tests
    tests -->|executed against| code
    code -.->|gaps tracked in| dev["Deviations + issues"]
    dev -.-> spec
```

## By audience

### 🧭 Evaluating DTrack
- [Overview](overview/README.md): the problem, the product, who sees what,
  the architecture in one picture, what it takes to adopt.

### 🛠️ Operations
- [Operations guide](operations/README.md): the one-page reference.
- [Server install](operations/server-install.md): bare server to backed-up
  installation, every stage checked; upgrades; day-to-day; troubleshooting.
- [Entra ID sign-in](operations/entra-id.md): tenant, app registration,
  users, switching tenants.
- [First run](operations/first-run.md): bringing a new installation into use.
- [Backup and restore](operations/backup-restore.md).

### 💻 Development
- [Developer guide](development/README.md): how to contribute, the rules,
  the workflow. AI agents: [AGENTS.md](../AGENTS.md).
- [Architecture](development/architecture.md): how this implementation is
  built.
- [Local development](development/local-development.md): running and
  changing it on your machine, database migrations.
- [Testing](development/testing.md) and the
  [test case catalog](development/test-cases.md).
- [Releasing](development/releasing.md).

### 📊 Data
- [Data guide](data/README.md): the data model, the audit log, queries to
  start from. *Work in progress: more dashboards to come.*

### 📐 Specification
- [Specification](spec/README.md): eight chapters, from the domain to
  operations, and the [deviations](spec/deviations.md) still open.

## Conventions

- **Issues and PRs are referenced as `#123`** and link to
  [github.com/dnk8n/dtrack](https://github.com/dnk8n/dtrack/issues).
- **Spec requirements are `ABC-123`**, test cases `TC-ABC-123`.
- Commands are shown for Ubuntu and a root shell on servers, and for
  macOS/Linux with Docker locally.
- Placeholders look like `<HOST>` or `HOST`: replace them with your value.
