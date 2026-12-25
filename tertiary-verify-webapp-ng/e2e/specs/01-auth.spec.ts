import { test, expect, open, screenshot } from '../fixtures/test';

test('valid login, dashboard numbers and logout', async ({ page, signIn }, info) => {
  await signIn();
  await expect(page.locator('.overview-box-value')).toHaveText(['3', '2', '7', '5']);
  await expect(page.getByText('Test tasks')).toBeVisible();
  await screenshot(page, 'dashboard', info);
  await page.locator('.logout-btn').click();
  await expect(page.getByRole('button', { name: 'SIGN IN' })).toBeVisible();
  expect(await page.evaluate(() => sessionStorage.getItem('loginObject'))).toBeNull();
});
test('invalid login does not authenticate', async ({ page, api }) => {
  await open(page, 'login');
  await page.locator('#input').fill('test');
  await page.locator('input[type=password]').fill('incorrect');
  await page.locator('input[type=password]').press('Tab');
  await page.getByRole('button', { name: 'SIGN IN' }).click();
  await expect(page.getByText(/Invalid login details/)).toBeVisible();
  expect(api.calls.filter(c => c.endpoint === 'auth/login')).toHaveLength(1);
  expect(await page.evaluate(() => sessionStorage.getItem('loginObject'))).toBeNull();
});
test('forgot password submits matching details', async ({ page, api }) => {
  await open(page, 'login?dispaly-form=forgot-password');
  await page.locator('#email').fill('tester1@example.invalid');
  await page.locator('input[type=number]').fill('9001010000000');
  await page.locator('input[type=number]').press('Tab');
  await page.getByRole('button', { name: 'SUBMIT' }).click();
  await expect.poll(() => api.calls.find(c => c.endpoint === 'auth/forgot_password')?.body.email).toBe('tester1@example.invalid');
  test.fail(true, 'TV-001: reset success message is rendered only in login branch');
  await expect(page.getByText(/password has been successfully reset/)).toBeVisible();
});
test('first login requires password change', async ({ page, api }) => {
  api.changePassword = true;
  await open(page, 'login');
  await page.locator('#input').fill('test');
  await page.locator('input[type=password]').fill('TestPassword123!');
  await page.locator('input[type=password]').press('Tab');
  await page.getByRole('button', { name: 'SIGN IN' }).click();
  await expect(page.locator('input[type=password]')).toHaveCount(2);
  await page.locator('input[type=password]').nth(0).fill('NewPassword123!');
  await page.locator('input[type=password]').nth(1).fill('NewPassword123!');
  await page.locator('input[type=password]').nth(1).press('Tab');
  await page.getByRole('button', {name: 'SUBMIT'}).click();
  await expect(page.getByText('REPORTED INSTITUTIONS', { exact: true })).toBeVisible();
  expect(api.calls.find(c => c.endpoint === 'user/change_password')?.body.newPassword).toBe('NewPassword123!');
});
test('support contact validation and submission', async ({ page, api }) => {
  await open(page, 'login?dispaly-form=support');
  const button = page.locator('button').filter({ hasText: /send|submit/i });
  await expect(button).toBeDisabled();
  await page.getByPlaceholder('Full name').fill('Test Person');
  await page.getByPlaceholder('Email', { exact: true }).fill('test@example.invalid');
  await page.getByPlaceholder('Phone number').fill('0710000000');
  await page.getByPlaceholder('Enter your message').fill('Test support request');
  await button.click();
  await expect(page.getByText(/Message send successfully/)).toBeVisible();
  expect(api.calls.find(c => c.endpoint === 'contact_us')?.body.message).toBe('Test support request');
});
test('privacy and unknown URL', async ({ page }) => {
  await open(page, 'login?dispaly-form=data-privacy');
  await expect(page.getByText(/privacy/i).first()).toBeVisible();
  await open(page, 'unrecognised-route');
  await expect(page).toHaveURL(/notfound/);
});
