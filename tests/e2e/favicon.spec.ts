import { readFileSync } from 'node:fs';

import { expect, Page, test } from '@playwright/test';

import { login, POWER_EMAIL, postgresLogSince } from './helpers';

const builtIn = readFileSync(
  new URL('../../dtrack/ui/public/favicon.png', import.meta.url),
);
// A 1×1 PNG.
const custom = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC',
  'base64',
);

async function upload(page: Page): Promise<void> {
  await page.locator('input[type="file"]').setInputFiles({
    name: 'custom.png',
    mimeType: 'image/png',
    buffer: custom,
  });
  await page.getByRole('button', { name: 'Upload' }).click();
  await expect(page.getByText('Favicon updated')).toBeVisible({ timeout: 10_000 });
}

async function restoreDefault(page: Page): Promise<void> {
  await page.getByRole('button', { name: 'Restore default' }).click();
  await expect(page.getByText('Favicon restored to the default')).toBeVisible({
    timeout: 10_000,
  });
}

test('TC-E2E-060: a power user replaces the favicon and restores the default', async ({
  page,
}) => {
  const served = async () =>
    Buffer.from(await (await page.request.get('/favicon.png')).body());

  await login(page, POWER_EMAIL);
  expect((await served()).equals(builtIn)).toBe(true);

  await page.getByRole('menuitem', { name: 'Settings' }).click();
  await upload(page);
  // nginx now serves the uploaded image at the usual URL.
  expect((await served()).equals(custom)).toBe(true);

  await restoreDefault(page);
  expect((await served()).equals(builtIn)).toBe(true);
});

// Browsers fetch /favicon.png without credentials, so every page load (and
// the Settings page's preview) is an anonymous API request, which runs
// pre.request() as anon. That used to log "permission denied for schema
// auth", or "for function get_current_user_id" on a connection that had
// already served a signed-in user.
test('TC-E2E-061: fetching and uploading the favicon logs no database permission errors', async ({
  page,
  playwright,
}) => {
  // Docker log timestamps have second resolution; don't miss the first one.
  const since = new Date(Date.now() - 1_000);

  const anonymous = await playwright.request.newContext({
    baseURL: test.info().project.use.baseURL,
  });
  expect((await anonymous.get('/favicon.png')).ok()).toBe(true);

  await login(page, POWER_EMAIL);
  await page.getByRole('menuitem', { name: 'Settings' }).click();
  await expect(page.getByAltText('Current favicon')).toBeVisible();
  await upload(page);
  // Anonymous fetches again, now on connections that served the power user.
  for (let i = 0; i < 5; i++) {
    expect((await anonymous.get('/favicon.png')).ok()).toBe(true);
  }
  await restoreDefault(page);
  await anonymous.dispose();

  const problems = postgresLogSince(since)
    .split('\n')
    .filter((line) => /WARNING|permission denied/.test(line));
  expect(problems).toEqual([]);
});
