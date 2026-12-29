import { errors, expect, Locator, Page } from '@playwright/test';

/** Wait for the actual table to finish loading. Do not capture HTTP response
 * bodies around a navigation: an older request can resolve just as reload
 * invalidates its DevTools resource ID. */
async function reloadInstitutionDirectory(page: Page, accreditation: string): Promise<void> {
  await page.reload({ waitUntil: 'domcontentloaded' });
  const table = page.locator('p-table');
  const search = page.getByPlaceholder('Search Keyword');
  await expect(search).toBeVisible();
  await expect(table.locator('.p-datatable-mask')).toHaveCount(0);
  await expect(table.getByText('Loading data. Please wait.', { exact: true })).toHaveCount(0);
  // The seeded directory is never empty before filtering. This also ensures a
  // failed/unfinished fetch cannot masquerade as a successful deletion.
  await expect(table.locator('tbody button:has(.pi-database)').first()).toBeVisible();
  await search.fill(accreditation);
}

/** Poll read-only reloads until the persisted record is rendered. Exact name
 * and accreditation cells distinguish the fixture from any similarly named row. */
export async function refreshInstitutionRow(page: Page, name: string, accreditation: string): Promise<Locator> {
  const row = page.locator('p-table tbody tr')
    .filter({ has: page.getByRole('cell', { name, exact: true }) })
    .filter({ has: page.getByRole('cell', { name: accreditation, exact: true }) });
  await expect.poll(async () => {
    await reloadInstitutionDirectory(page, accreditation);
    try {
      // PrimeNG debounces global filtering. Wait for the row to appear rather
      // than testing a snapshot immediately after typing in the filter.
      await row.waitFor({ state: 'visible', timeout: 1500 });
      return true;
    } catch (error) {
      if (error instanceof errors.TimeoutError) return false;
      throw error;
    }
  }, { timeout: 30_000, intervals: [250, 500, 1000, 2000], message: 'Directory renders the persisted institution after registration' }).toBe(true);
  return row;
}

/** Verify a previously visible, now-deleted record is absent from a loaded,
 * filtered directory instead of momentarily absent during page navigation. */
export async function verifyInstitutionRemoved(page: Page, accreditation: string): Promise<void> {
  const empty = page.locator('p-table tbody').getByText('No data found.', { exact: true });
  await expect.poll(async () => {
    await reloadInstitutionDirectory(page, accreditation);
    try {
      await empty.waitFor({ state: 'visible', timeout: 1500 });
      return true;
    } catch (error) {
      if (error instanceof errors.TimeoutError) return false;
      throw error;
    }
  }, { timeout: 30_000, intervals: [250, 500, 1000, 2000], message: 'Directory no longer renders the deleted institution' }).toBe(true);
}
