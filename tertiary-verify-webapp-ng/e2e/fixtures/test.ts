import { capturePage } from './page-screenshots';
import { test as base, expect, Page } from '@playwright/test';
import { MockApi } from './mock-api';
import { person, Role } from './data';

export const test = base.extend<{ api: MockApi; signIn: (role?: Role) => Promise<void> }>({
  api: async ({ context, baseURL }, use, info) => {
    const api = new MockApi();
    await api.install(context, new URL(baseURL!).origin);
    await use(api);
    await info.attach('API calls', { body: JSON.stringify(api.calls.map(({ method, endpoint }) => ({method, endpoint})), null, 2), contentType: 'application/json' });
    expect(api.unexpected, 'All API calls must be implemented locally').toEqual([]);
  },
  signIn: async ({ page, api }, use) => {
    await use(async (role = 'ADMIN') => {
      api.role = role;
      api.user = person(role);
      await page.goto('/#/login');
      await page.locator('#input').fill('test');
      await page.locator('input[type=password]').fill('TestPassword123!');
      await page.locator('input[type=password]').press('Tab'); // dismiss PrimeNG password-strength overlay
      await page.getByRole('button', { name: 'SIGN IN' }).click();
      await expect(page.getByText('REPORTED INSTITUTIONS', { exact: true })).toBeVisible();
    });
  },
  page: async ({ page, api }, use, info) => {
    const crashes: string[] = [];
    page.on('pageerror', error => crashes.push(error.message));
    // Angular's ErrorHandler reports runtime errors to console instead of always throwing pageerror.
    page.on('console', message => {
      if (message.type() === 'error' && /\bNG\d{4,5}\b/.test(message.text())) crashes.push(message.text());
    });
    await use(page);
    // Keep a final review screenshot even for tests that do not explicitly attach one.
    // Explicit gallery tests assert all individual screens; teardown capture must not mask genuine failures.
    if (!page.isClosed()) {
      try { await capturePage(page, 'final-page', info); }
      catch (error) { await info.attach('final screenshot unavailable', { body: String(error), contentType: 'text/plain' }); }
    }
    if (info.status !== 'passed') await info.attach('page errors', { body: JSON.stringify(crashes), contentType: 'application/json' });
    expect(crashes, 'Uncaught browser errors').toEqual([]);
  },
});
export { expect };
export async function open(page: Page, route: string) { await page.goto('/#/' + route.replace(/^\//, '')); }
export async function screenshot(page: Page, name: string, info: import('@playwright/test').TestInfo) {
  // Attach named review evidence to HTML report; failed tests also get automatic traces/screenshots.
  await capturePage(page,name,info);
}
export async function dropdown(page: Page, root: string, text: string) {
  await page.locator(root).getByRole('combobox').click();
  await page.getByRole('option', { name: text, exact: true }).click();
}
export async function confirm(page: Page) { await page.locator('.p-confirmpopup:visible, .p-confirmdialog:visible').last().getByRole('button', { name: 'Yes' }).click(); }
