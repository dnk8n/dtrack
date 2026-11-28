import { readFileSync } from 'node:fs';

import { expect, test } from '@playwright/test';

import { login, POWER_EMAIL } from './helpers';

const builtIn = readFileSync(
  new URL('../../dtrack/ui/public/favicon.png', import.meta.url),
);
// A 1×1 PNG.
const custom = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC',
  'base64',
);

test('TC-E2E-050: a power user replaces the favicon and restores the default', async ({
  page,
}) => {
  const served = async () =>
    Buffer.from(await (await page.request.get('/favicon.png')).body());

  await login(page, POWER_EMAIL);
  expect((await served()).equals(builtIn)).toBe(true);

  await page.getByRole('menuitem', { name: 'Settings' }).click();
  await page.locator('input[type="file"]').setInputFiles({
    name: 'custom.png',
    mimeType: 'image/png',
    buffer: custom,
  });
  await page.getByRole('button', { name: 'Upload' }).click();
  await expect(page.getByText('Favicon updated')).toBeVisible({ timeout: 10_000 });
  // nginx now serves the uploaded image at the usual URL.
  expect((await served()).equals(custom)).toBe(true);

  await page.getByRole('button', { name: 'Restore default' }).click();
  await expect(page.getByText('Favicon restored to the default')).toBeVisible({
    timeout: 10_000,
  });
  expect((await served()).equals(builtIn)).toBe(true);
});
