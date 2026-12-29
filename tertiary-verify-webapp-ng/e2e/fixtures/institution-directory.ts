import { expect, Locator, Page } from '@playwright/test';

/** Refetch the real directory until it exposes the persisted record, then filter
 * only after PrimeNG has received its data. Never repeat the registration write. */
export async function refreshInstitutionRow(page: Page, id: number, name: string): Promise<Locator> {
  await expect.poll(async () => {
    const list = page.waitForResponse(response =>
      response.request().method() === 'GET' &&
      new URL(response.url()).pathname.endsWith('/find_all_institution_details'));
    await page.reload({ waitUntil: 'domcontentloaded' });
    const response = await list;
    expect(response.status(), 'Institution directory HTTP response').toBe(200);
    const records = await response.json();
    return Array.isArray(records) && records.some(record => record.id === id && record.institutionName === name);
  }, { timeout: 30_000, intervals: [250, 500, 1000, 2000], message: 'Directory returns the persisted institution after registration' }).toBe(true);
  await expect(page.locator('p-table .p-datatable-loading-overlay')).toHaveCount(0);
  await page.getByPlaceholder('Search Keyword').fill(name);
  const row = page.locator('tbody tr').filter({ hasText: name });
  await expect(row).toBeVisible();
  return row;
}
