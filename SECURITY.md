# Security policy

## Reporting a vulnerability

Please **do not open a public issue**. Report it privately through
[GitHub's private vulnerability reporting](https://github.com/dnk8n/dtrack/security/advisories/new)
with the steps to reproduce, the impact, and the release or commit you
tested.

You should get a reply within a week. Fixes are released as a new version
and credited in the advisory unless you'd rather stay anonymous.

## Scope

DTrack's security model is in
[spec chapter 2](docs/spec/02-identity-and-access.md): the database decides
who sees and changes what. Anything that lets a user read or change data the
spec doesn't allow them to is in scope. Known, already-public gaps are listed
in [deviations.md](docs/spec/deviations.md).

Out of scope: demo mode (local only, insecure by design), and findings that
need administrator (`power`) access or shell access to the server.

## Supported versions

Pre-1.0: only the latest release gets fixes.
