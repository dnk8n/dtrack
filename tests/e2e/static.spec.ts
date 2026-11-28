import { expect, test } from '@playwright/test';

// The UI's nginx falls back to the app (index.html) only for app routes.
// Paths to files that don't exist, and hidden paths, are real 404s, so
// scanners probing for /.env or /wp-login.php don't get 200s.
test('TC-E2E-050: missing files and hidden paths are 404s, app routes load the app', async ({
  request,
}) => {
  for (const path of ['/', '/employees', '/employees/1/show', '/auth-callback']) {
    const res = await request.get(path);
    expect(res.status(), path).toBe(200);
    expect(await res.text(), path).toContain('<div id="root"');
  }
  for (const path of ['/config.js', '/manifest.json']) {
    expect((await request.get(path)).status(), path).toBe(200);
  }
  for (const path of [
    '/.env',
    '/.git/HEAD',
    '/wp-login.php',
    '/backup.sql',
    '/storage/logs/laravel.log',
    '/.ssh/id_rsa',
  ]) {
    expect((await request.get(path)).status(), path).toBe(404);
  }
});
