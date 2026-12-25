import { lookupSpec } from '../fixtures/data';
import { test, expect, open, confirm, screenshot } from '../fixtures/test';

for (const spec of lookupSpec) {
  test(spec.heading + ' list and filter', async ({ page, signIn }) => {
    await signIn();
    await open(page, 'pages/lookup/' + spec.route);
    await expect(page.getByRole('heading', { name: spec.heading, exact: true })).toBeVisible();
    const row = page.locator('p-table tbody tr').filter({ hasText: Object.values(spec.fields)[0] });
    await expect(row).toBeVisible();
    const search = page.getByPlaceholder('Search Keyword');
    await search.fill('no-match-test');
    await expect(row).toHaveCount(0);
    await search.clear();
    await expect(row).toBeVisible();
  });
  if ('save' in spec) test(spec.heading + ' create, edit and delete with confirmation', async ({ page, signIn, api }, info) => {
    await signIn();
    await open(page, 'pages/lookup/' + spec.route);
    const form = page.locator('#mainForm');
    const submit = form.getByRole('button', { name: 'Submit' });
    await expect(submit).toBeDisabled();
    const fields = form.locator('input[pinputtext]');
    const values = Object.entries(spec.fields).map(([k, v]) => k === 'code' ? 'E2E' : v + ' Added');
    for (let i = 0; i < values.length; i++) await fields.nth(i).fill(values[i]);
    if ('dropdowns' in spec) {
      for (let i = 0; i < spec.dropdowns.length; i++) {
        await form.locator('p-dropdown .p-dropdown').nth(i).click();
        await page.getByRole('option', { name: spec.dropdowns[i], exact: true }).click();
      }
    }
    await submit.click();
    const rows = page.locator('p-table tbody tr');
    let row = rows.filter({ hasText: values[0] });
    await expect(row).toBeVisible();
    expect(api.calls.some(c => c.endpoint === 'lookups/save_' + spec.save && c.method === 'POST')).toBe(true);
    await row.locator('button:has(.pi-database)').click();
    const updated = values[0] + ' Edit';
    await fields.first().fill(updated);
    await submit.click();
    if (spec.route === 'titles') await screenshot(page, 'lookup-title', info);
    row = rows.filter({ hasText: updated });
    await expect(row).toBeVisible();
    await row.locator('button:has(.pi-trash)').click();
    await page.locator('.p-confirm-popup:visible').last().getByRole('button', { name: 'No' }).click();
    await expect(row).toBeVisible();
    await expect(page.locator('.p-confirm-popup:visible')).toHaveCount(0);
    // Reload after cancel to avoid the known duplicate-popup defect (TV-002).
    await page.reload();
    await expect(row).toBeVisible();
    await row.locator('button:has(.pi-trash)').click();
    await confirm(page);
    await expect(row).toHaveCount(0);
    expect(api.calls.filter(c => c.endpoint.startsWith('lookups/delete_' + spec.del + '/'))).toHaveLength(1);
  });
}
test('news route renders existing placeholder', async ({ page, signIn }) => {
  await signIn();
  await open(page, 'pages/lookup/news');
  await expect(page.getByText('news works!')).toBeVisible();
});
