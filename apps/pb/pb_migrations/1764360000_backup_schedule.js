/// <reference path="../pb_data/types.d.ts" />
// On-box rotation: PocketBase's own nightly backup at 02:00 UTC, keeping 7. This copy sits on the same
// server, so it is NOT the off-box backup: scripts/backup/backup.sh (daily, encrypted, restore-proven) is.
migrate((app) => {
  const settings = app.settings();
  settings.backups.cron = "0 2 * * *";
  settings.backups.cronMaxKeep = 7;
  app.save(settings);
}, (app) => {
  const settings = app.settings();
  settings.backups.cron = "";
  app.save(settings);
});
