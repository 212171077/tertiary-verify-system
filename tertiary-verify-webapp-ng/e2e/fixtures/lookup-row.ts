import type { Page } from '@playwright/test';

/** Match the actual cell value, not concatenated row text or responsive labels. */
export function lookupRow(page: Page, column: string, value: string) {
  const cell = page.getByRole('cell', { name: value, exact: true })
    .and(page.locator(`td[data-tv-label="${column}"]`));
  return page.locator('p-table tbody tr').filter({ has: cell });
}
