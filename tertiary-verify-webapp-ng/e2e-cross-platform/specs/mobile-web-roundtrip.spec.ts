import { mkdir } from 'node:fs/promises';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import type { Page, TestInfo } from '@playwright/test';
import { test, expect, open, db, sql, mailCount } from '../../e2e-live/fixtures/test';
import { environment } from '../../e2e-live/fixtures/guard';

interface ReportCase {
  key: string; reporter: string; institution: string; reportType: string;
  additionalInfo: string; course: string | null; status: string; databaseStatus: number;
  feedback: string; screenshot: string;
}
interface ContactCase { mobileReporter: string; mobileMessage: string; webReporter: string; webMessage: string }
const manifestPath = resolve(__dirname, '../../../e2e-mobile/cross-platform-cases.json');
const manifest = JSON.parse(readFileSync(manifestPath, 'utf8')) as {
  reports: ReportCase[]; contact: ContactCase;
};
const output = resolve(process.env.TV_MOBILE_REPORT_DIR!, 'web', 'screenshots');
const subject = 'Reference Number for Reported Institution';
const contactSubject = 'Tertiary Verify Contact us';
const contactAck = 'Thank you for Contacting us';
const support = 'support@example.invalid';

async function capture(page: Page, name: string, info: TestInfo) {
  await mkdir(output, { recursive: true });
  const path = resolve(output, name + '.png');
  await page.screenshot({ path, animations: 'disabled', scale: 'css' });
  await info.attach(name, { path, contentType: 'image/png' });
}

async function message(recipient: string, messageSubject: string, contains?: string) {
  const { mail } = environment();
  const response = await fetch(mail + '/api/v1/messages?limit=1000', {
    redirect: 'error', signal: AbortSignal.timeout(5000),
  });
  expect(response.ok).toBe(true);
  const messages = (await response.json()).messages || [];
  for (const row of messages) {
    if (row.Subject !== messageSubject ||
        !(row.To || []).some((to: any) => to.Address === recipient)) continue;
    const item = await fetch(mail + '/api/v1/message/' + encodeURIComponent(row.ID), {
      redirect: 'error', signal: AbortSignal.timeout(5000),
    });
    expect(item.ok).toBe(true);
    const data = await item.json();
    const body = (data.Text || '') + ' ' + (data.HTML || '');
    if (!contains || body.includes(contains)) return { id: String(row.ID), body };
  }
  return null;
}

async function referenceFor(reporter: string): Promise<string> {
  let reference: string | undefined;
  await expect.poll(async () => {
    const mail = await message(reporter, subject);
    const refs = new Set(mail?.body.match(/\b[A-F0-9]{32}\b/g) || []);
    reference = refs.size === 1 ? [...refs][0] : undefined;
    return Boolean(reference);
  }, { timeout: 45_000 }).toBe(true);
  return reference!;
}

/** The visible table does not expose refs as columns. Identify the correct row
 * by opening the real Details dialog and matching the precise reference, not
 * by assuming an order for two reports about the same institution. */
async function findReport(page: Page, entry: ReportCase, ref: string) {
  await page.getByPlaceholder('Search Keyword').fill(entry.institution);
  const rows = page.locator('p-table tbody tr').filter({
    has: page.locator('td[data-tv-label="Institution Name"] .tv-cell-value')
      .filter({ hasText: entry.institution }),
  });
  await expect(rows.first()).toBeVisible();
  const details = page.getByRole('dialog', { name: 'Reported Institution Details', exact: true });
  for (let i = 0; i < await rows.count(); i++) {
    const row = rows.nth(i);
    await row.locator('button:has(.pi-eye)').click();
    await expect(details).toBeVisible();
    if (await details.getByText(ref, { exact: true }).isVisible()) {
      await expect(details.locator('.tv-detail-item').filter({
        has: page.getByText('Report Type', { exact: true }),
      }).locator('dd')).toHaveText(entry.reportType);
      await expect(details.getByText(entry.additionalInfo, { exact: true })).toBeVisible();
      if (entry.course) await expect(details.getByText(entry.course, { exact: true })).toBeVisible();
      return { row, details };
    }
    await details.getByRole('button', { name: 'Ok' }).click();
    await expect(details).toBeHidden();
  }
  throw Error('Mobile-created reference not visible in the assigned report table: ' + entry.key);
}

for (const entry of manifest.reports) {
  test('mobile ' + entry.key + ' report: investigator updates exact reference and admin sees history', async ({ page, signIn }, info) => {
    // This reference originates from the real mobile submission's acknowledgement.
    const ref = await referenceFor(entry.reporter);
    expect(ref).toMatch(/^[A-F0-9]{32}$/);
    const filter = 'r.ref_number=' + sql(ref) + ' AND r.reporter_email=' + sql(entry.reporter);
    const id = Number(db('SELECT r.id FROM reported_institutions r WHERE ' + filter));
    expect(id).toBeGreaterThan(0);
    expect(db('SELECT COUNT(*) FROM reported_institutions r WHERE ' + filter)).toBe('1');
    expect(db('SELECT r.status FROM reported_institutions r WHERE ' + filter)).toBe('0');
    expect(db('SELECT r.additional_info FROM reported_institutions r WHERE ' + filter)).toBe(entry.additionalInfo);
    const investigator = db('SELECT u.email FROM users u JOIN reported_institutions r ON r.investigator_id=u.id WHERE ' + filter);
    expect(investigator).toMatch(/^(investigator|other-investigator)@example\.invalid$/);
    const feedbackCount = () => db('SELECT COUNT(*) FROM investigation WHERE reported_institution_id=' + id + ' AND deleted=0');
    expect(feedbackCount()).toBe('0');

    await signIn(investigator);
    await open(page, 'pages/my-reported-institutions');
    await expect(page.getByRole('heading', { name: 'My Reported Institutions' })).toBeVisible();
    const { row, details } = await findReport(page, entry, ref);
    await expect(details.getByText('Submitted', { exact: true })).toBeVisible();
    await capture(page, entry.key + '-submitted-details', info);
    await details.getByRole('button', { name: 'Ok' }).click();
    await expect(details).toBeHidden();

    await row.locator('button:has(.pi-database)').click();
    const dialog = page.getByRole('dialog', { name: 'Investigator Feedback', exact: true });
    await expect(dialog).toBeVisible();
    await dialog.locator('.p-select').click();
    await page.getByRole('option', { name: entry.status, exact: true }).click();
    await dialog.getByPlaceholder('Enter your feedback').fill(entry.feedback);
    await capture(page, entry.key + '-investigator-feedback', info);
    const saved = page.waitForResponse(r => r.url().endsWith('/save_investigation') &&
        r.request().method() === 'POST');
    await dialog.getByRole('button', { name: 'Submit' }).click();
    const response = await saved;
    expect(response.status()).toBe(200);
    expect(response.request().postDataJSON()).toMatchObject({
      reportedInstitutionId: id, status: entry.status.replaceAll(' ', ''), feedbackDetails: entry.feedback,
    });
    expect((await response.json()).success).toBe(true);
    await expect(dialog).toBeHidden();
    await expect.poll(() => db('SELECT r.status FROM reported_institutions r WHERE ' + filter)).toBe(String(entry.databaseStatus));
    expect(feedbackCount()).toBe('1');
    expect(db('SELECT description FROM investigation WHERE reported_institution_id=' + id + ' AND deleted=0')).toBe(entry.feedback);
    await page.context().clearCookies();
    await page.evaluate(() => { localStorage.clear(); sessionStorage.clear(); });
    await signIn('admin');
    await open(page, 'pages/all-reported-institutions');
    await expect(page.getByRole('heading', { name: 'All Reported Institutions' })).toBeVisible();
    const admin = await findReport(page, entry, ref);
    await expect(admin.details.getByText(entry.status, { exact: true })).toBeVisible();
    await admin.details.getByRole('button', { name: 'Ok' }).click();
    await expect(admin.details).toBeHidden();
    await expect(admin.row.locator('button:has(.pi-database)')).toHaveCount(0);
    await admin.row.locator('button:has(.pi-verified)').click();
    const history = page.getByRole('dialog', { name: 'Investigator Feedback History' });
    await expect(history.getByText(entry.feedback, { exact: true })).toBeVisible();
    await capture(page, entry.key + '-admin-history', info);
    // The next Flutter phase retrieves this exact acknowledgement reference
    // and verifies the new status in the mobile UI and feedback email.
  });
}

test('mobile and web Contact us submissions persist and reach the support mailbox', async ({ page, browser }, info) => {
  const contact = manifest.contact;
  const checkContact = (reporter: string, text: string) => {
    const filter = 'email=' + sql(reporter);
    expect(db('SELECT COUNT(*) FROM contact_us WHERE ' + filter)).toBe('1');
    expect(db('SELECT message FROM contact_us WHERE ' + filter)).toBe(text);
    expect(db('SELECT phone_number FROM contact_us WHERE ' + filter)).toBe('0710000000');
  };
  checkContact(contact.mobileReporter, contact.mobileMessage);
  await expect.poll(() => mailCount(contact.mobileReporter, contactAck), { timeout: 45_000 }).toBe(1);
  await expect.poll(() => mailCount(support, contactSubject, contact.mobileMessage), { timeout: 45_000 }).toBe(1);

  await open(page, 'login?dispaly-form=support');
  await expect(page.getByRole('heading', { name: 'CONTACT US' })).toBeVisible();
  await page.locator('#supportName').fill('Synthetic Web Contact');
  await page.locator('#supportEmail').fill(contact.webReporter);
  await page.locator('#supportPhone').fill('0710000000');
  await page.locator('#supportMessage').fill(contact.webMessage);
  const response = page.waitForResponse(r => r.url().endsWith('/contact_us') && r.request().method() === 'POST');
  await page.getByRole('button', { name: 'SUBMIT' }).click();
  expect((await response).status()).toBe(200);
  await expect(page.getByText('Message sent', { exact: true })).toBeVisible();
  await capture(page, 'web-contact-submitted', info);
  checkContact(contact.webReporter, contact.webMessage);
  await expect.poll(() => mailCount(contact.webReporter, contactAck), { timeout: 45_000 }).toBe(1);
  await expect.poll(() => mailCount(support, contactSubject, contact.webMessage), { timeout: 45_000 }).toBe(1);

  // Contact Us is handled by support email: there is no authenticated Contact
  // Us inbox/reply/status screen. Review both real support emails in Mailpit's
  // browser UI, never in a real mailbox and never send an external response.
  const { mail } = environment();
  const mailbox = await browser.newContext({ viewport: { width: 1440, height: 1000 }, serviceWorkers: 'block' });
  await mailbox.route('**/*', route => {
    const url = new URL(route.request().url());
    return url.origin === mail || ['data:', 'blob:', 'about:'].includes(url.protocol)
      ? route.continue() : route.abort('blockedbyclient');
  });
  try {
    const inbox = await mailbox.newPage();
    for (const [key, reporter, text] of [
      ['mobile', contact.mobileReporter, contact.mobileMessage],
      ['web', contact.webReporter, contact.webMessage],
    ]) {
      const supportMail = await message(support, contactSubject, text);
      expect(supportMail).not.toBeNull();
      expect(supportMail!.body).toContain(reporter);
      expect(supportMail!.id).toMatch(/^[a-zA-Z0-9_-]+$/);
      await inbox.goto(mail + '/view/' + encodeURIComponent(supportMail!.id));
      await expect(inbox.getByText(contactSubject, { exact: true }).first()).toBeVisible();
      await expect(inbox.frameLocator('iframe').locator('body')).toContainText(text);
      await expect(inbox.frameLocator('iframe').locator('body')).toContainText(reporter);
      await capture(inbox, key + '-contact-support-mail', info);
    }
  } finally {
    await mailbox.close();
  }
});
