# Backup and restore

Backups are automatic once a server is installed. This page is for the three
times you touch them by hand: taking one now, proving one restores, and
restoring onto a live server. Schema changes never need a restore: `ops init`
applies migrations in place.

## What a backup is

- One file, `dtrack-<UTC time>.tar`, in `BACKUP_DIR` (mode 640, group
  `BACKUP_GROUP`), holding `dtrack.dump` (the data) and `cyanaudit/` (the
  audit log).
- **Data only.** The schema comes from the release: `ops init` creates it and
  `ops restore` loads the data into it, restores the audit log and recreates
  every user's role
  ([restore-fixups.sql](../../dtrack/db/restore-fixups.sql)).
- **No `power`.** Grant it again with `ops power-user` after a restore, never
  before: `ops restore` refuses a database that already has users.
- **No migration history.** The target has its own.
- Restores into the same release, or a later one whose migrations don't change
  the shape of existing tables.

Older hand-made backups are a directory with the same two entries. Pack one
with `tar -C <dir> -cf dtrack-legacy.tar dtrack.dump cyanaudit`.

The contract behind all of this is [spec section 8.5](../spec/08-operations.md#85-backup-and-restore).

## 1. Take a backup now

Cron takes one every night at 01:15 and keeps `RETAIN_DAYS` (7) days. For one
now, in `APP_DIR` as root:

```sh
docker compose run --rm ops backup
```

Copy backups off the server regularly (the backup pull account's job). A
backup that only exists on the server it protects doesn't survive losing it.

## 2. Prove a backup restores (on your own machine)

Do this now and then, and always before restoring onto a live server. You need
a checkout of the repository at the release the backup should go onto.

```sh
mkdir -p backup
scp <server>:/var/backups/dtrack/dtrack-<stamp>.tar backup/
./initdb.sh --force                                     # deletes the local database, then creates and migrates it
docker compose run --rm --build ops restore dtrack-<stamp>.tar
./power-user.sh <your UPN>                              # if you want to sign in as an administrator
make demo                                               # or make dev with the backup's tenant
```

Then check <http://localhost:5174>: the users are there, and a few people's
time entries match the old system.

## 3. Restore onto a live server

Follow [server-install.md stage 14](server-install.md#stage-14-restore-a-backup):
back up what's there, replace the database volume, `ops init`,
`ops restore`, `ops power-user`, start.

## Troubleshooting

| Symptom | Cause and fix |
| --- | --- |
| `the database already has N users` | Restore needs a freshly initialised database. Remove the volume and `ops init` first (stage 14). |
| `audit log partitions were skipped` | A partition in the backup has the same name as one the fresh database created in the same minute. Start again from an empty volume and run `ops init` in a different minute. |
| `must contain dtrack.dump and cyanaudit/` | Not a DTrack backup, or a directory packed with extra nesting. Pack it with the `tar -C` command above. |
| Users restored but nobody has power | Expected: `ops power-user <UPN>`. |
| A user can sign in but sees nothing | They signed in with a different-case UPN than the backup's ([#83](https://github.com/dnk8n/dtrack/issues/83)), or from another tenant. Compare `SELECT email FROM auth.users`. |
