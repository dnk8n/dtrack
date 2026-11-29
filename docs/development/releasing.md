# Releasing

Releases are semantic versions on `main`: `vMAJOR.MINOR.PATCH`, `0.y.z` until
the first stable production release
([spec OPS-050](../spec/08-operations.md#ops-050)).

## What CI publishes

| Trigger | Workflow | Result |
| --- | --- | --- |
| Every PR | `images.yml`, `bundle.yml` | Images built (not pushed); the bundle installed and smoke-tested as a server would ([TC-OPS-007](test-cases.md#tc-ops-007)…011) |
| Push to `main` | `images.yml` | `ghcr.io/<owner>/dtrack-{postgres,ui,ops}` tagged `main`, `latest`, `sha-<7>` |
| Tag `vX.Y.Z` | `images.yml` | The same images tagged `X.Y.Z`, `X.Y`, `sha-<7>` |
| GitHub release published | `bundle.yml` | `dtrack-server-X.Y.Z.tar.gz` and `.sha256` attached to the release, images pinned to `X.Y.Z` |

The images carry no secrets or settings: the UI reads its tenant, client and
host at container start.

## Cutting a release

1. Make sure `main` is green and the changes since the last release are
   merged.
2. Decide the version: a migration or a new `.env` setting is at least a
   minor bump; anything needing a manual superuser step is called out in the
   notes.
3. In GitHub: **Releases → Draft a new release → Choose a tag →** type
   `vX.Y.Z` **→ Create new tag on publish**, target `main`.
4. Write the notes: what changed for users, for operators (new settings,
   manual steps, migrations that rewrite large tables), and the issues
   closed. *Generate release notes* is a good start.
5. **Publish.** The tag triggers `images.yml`; publishing triggers
   `bundle.yml`. Wait for both, then check the release lists the bundle and
   its checksum.
6. First release of a new package only: make each GHCR package public
   (`https://github.com/users/<owner>/packages/container/<package>/settings`
   → *Change visibility*), so servers pull without logging in.

Nothing in the repository needs editing for a release. The README badges
are live: *Release* asks shields.io for the newest release (cached for a few
minutes, so allow up to ~10 minutes after publishing), and *CI* / *Images*
show the latest run of that workflow on `main`. The image build for the tag
itself is in the Actions tab under *Images* (filter by the tag),
not on the badge. Docs never name a current version; they say `vX.Y.Z` and
link to `releases/latest`.

Servers upgrade when their operator decides:
[server-install.md → Updating](../operations/server-install.md#updating-to-a-new-release).
