# Restoring the games database

Backups run daily from `.github/workflows/backup.yml`. Each run downloads a fresh PocketBase backup,
boots it in a throwaway PocketBase to prove it restores, encrypts it with age to Daniel's public key,
and keeps it as a workflow artifact for 35 days. Each artifact has a manifest with the counts before,
after and as restored. The on-box nightly copy (02:00 UTC, last 7) is a convenience only: it lives on
the same server.

## One-off setup (Daniel)

1. `age-keygen -o games-backup-key.txt` on your own machine. Keep this file in your password manager.
   It is the only way to read a backup. Never commit it or paste it into a session.
2. Repository variables: `AGE_RECIPIENT` = the `age1...` public key line; `GAMES_BACKUP_ENABLED` = `true`.
3. Repository secrets: `GAMES_PB_URL` (the games PocketBase URL), `GAMES_PB_BACKUP_EMAIL` and
   `GAMES_PB_BACKUP_PASSWORD` (a superuser kept only for backups; PocketBase has no narrower role).
4. Run the workflow once by hand (Actions, "Games database backup", Run workflow) and check it is green.

## Restore

1. Download the artifact for the chosen day and check `sha256sum` against its manifest.
2. `age -d -i games-backup-key.txt -o restore.zip games_YYYYMMDD_HHMMSS.zip.age`
3. Stop the PocketBase service. Move the old `pb_data` aside (never delete it until the restore is checked).
4. `unzip restore.zip -d pb_data`, then start the service with the repo's image (same PocketBase version).
5. Check `/api/health` and that the collection counts match the manifest's `restored` figures.

The append-only hooks still apply after a restore. Events made between the backup and the failure are lost,
so note the gap in the build log.
