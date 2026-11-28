import { expect, Page, test } from '@playwright/test';

import { expectCreated, login, POWER_EMAIL, runId } from './helpers';

/**
 * TC-E2E-050: special accounts whose username is not FirstName.LastName
 * (shared mailboxes, service/admin accounts) can be created and edited. The
 * form shows a non-blocking warning about the format; it used to be a
 * validation error that blocked every save, e.g. promoting such an account
 * to power.
 */
const username = `svcdesk-${runId}`;
const FORMAT_WARNING = /does not follow the usual "FirstName\.LastName" format/;

test.describe.configure({ mode: 'serial' });

/** Our account's row in the list (first_name also defaults to the username). */
const accountRow = (page: Page) => page.getByRole('row').filter({ hasText: username });

/** Open the employee list filtered to just our account (no pagination guesswork). */
async function openFilteredList(page: Page): Promise<void> {
  const filter = encodeURIComponent(JSON.stringify({ username }));
  await page.goto(`/employees?filter=${filter}`);
  await expect(accountRow(page)).toBeVisible({ timeout: 15_000 });
}

test('TC-E2E-050a: create an account with a non-standard username', async ({ page }) => {
  await login(page, POWER_EMAIL);
  await page.getByRole('menuitem', { name: 'Employees' }).click();
  await page.getByRole('link', { name: 'Create' }).click();

  const input = page.getByLabel('Username');
  await input.fill('Jane.Doe');
  await expect(page.getByText(FORMAT_WARNING)).toBeHidden();
  await input.fill(username);
  await expect(page.getByText(FORMAT_WARNING)).toBeVisible();

  await page.getByRole('button', { name: 'Save' }).click();
  await expectCreated(page);
});

test('TC-E2E-050b: promote that account to power despite the warning', async ({
  page,
}) => {
  await login(page, POWER_EMAIL);
  await openFilteredList(page);
  await accountRow(page).locator('td.column-username').click();
  await page.getByRole('link', { name: 'Edit' }).click();

  await expect(page.getByText(FORMAT_WARNING)).toBeVisible({ timeout: 15_000 });
  await page.getByLabel('Is Power User?').check();
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(page.getByText('Element updated')).toBeVisible({ timeout: 10_000 });
  // Edits are undoable: the request goes out once the notification closes.
  await expect(page.getByText('Element updated')).toBeHidden({ timeout: 15_000 });

  // Reload so the roles come from the server, not react-admin's cache.
  await openFilteredList(page);
  await page.reload();
  await expect(accountRow(page).getByText('power', { exact: true })).toBeVisible({
    timeout: 15_000,
  });
});
