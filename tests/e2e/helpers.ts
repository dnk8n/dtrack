import { execFileSync, spawnSync } from 'node:child_process';

import { expect, Page } from '@playwright/test';

/** The power user the test runners create with power-user.sh ($POSTGRES_USER_APP_POWER). */
export const POWER_EMAIL =
  process.env.DTRACK_TEST_POWER_EMAIL ?? 'Dummy.User@example.com';

/** Unique per test run so created entities never collide with residue. */
export const runId = Date.now().toString(36);

/** Log in through the demo login page (VITE_ENVIRONMENT=DEMO builds). */
export async function login(page: Page, email: string): Promise<void> {
  await page.goto('/');
  await page.getByLabel('Enter any username for DEMO login').fill(email);
  await page.getByRole('button', { name: 'Login as this User' }).click();
  await expect(page.getByRole('menuitem', { name: 'Time Trackings' })).toBeVisible({
    timeout: 15_000,
  });
}

/** Fill a react-admin (MUI) autocomplete input and pick the matching option. */
export async function pickOption(
  page: Page,
  label: string | RegExp,
  optionText: string,
): Promise<void> {
  const input = page.getByRole('combobox', { name: label });
  await input.click();
  await input.fill(optionText);
  await page.getByRole('option', { name: optionText, exact: true }).click();
}

/** Wait for react-admin's "Element created" snackbar. */
export async function expectCreated(page: Page): Promise<void> {
  await expect(page.getByText('Element created')).toBeVisible({ timeout: 10_000 });
}

/**
 * The e2e stack's postgres log since `since`. The runner (run-e2e-tests.sh)
 * exports COMPOSE_PROJECT_NAME, so the container is found by its compose
 * labels without needing the compose files.
 */
export function postgresLogSince(since: Date): string {
  const project = process.env.COMPOSE_PROJECT_NAME ?? 'dtrack-test-e2e';
  const id = execFileSync('docker', [
    'ps',
    '-q',
    '--filter',
    `label=com.docker.compose.project=${project}`,
    '--filter',
    'label=com.docker.compose.service=postgres',
  ])
    .toString()
    .trim();
  if (!id) throw new Error(`No running postgres container in compose project ${project}`);
  // postgres logs to stderr, which docker logs replays on its own stderr.
  const logs = spawnSync('docker', ['logs', '--since', since.toISOString(), id], {
    encoding: 'utf8',
  });
  if (logs.status !== 0) throw new Error(`docker logs failed: ${logs.stderr}`);
  return logs.stdout + logs.stderr;
}
