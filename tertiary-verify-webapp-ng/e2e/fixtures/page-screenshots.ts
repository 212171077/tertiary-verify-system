import { test, expect, type Page, type Locator, type TestInfo } from '@playwright/test';

/** Call only after asserting that the intended screen/state has rendered. */
export async function capturePage(page: Page, name: string, info: TestInfo = test.info()) {
  const modal = await page.locator('[role="dialog"]:visible, [role="alertdialog"]:visible').count() > 0;
  const height = await page.evaluate(() => document.scrollingElement?.scrollHeight ?? innerHeight);
  // Large legacy demo tables and open dialogs are captured at viewport size to avoid enormous images.
  const drawerOpen = await page.locator('.layout-wrapper.layout-mobile-active').count() > 0;
  const fullPage = !modal && !drawerOpen && !name.startsWith('template-') && height <= 6000;
  // Full-page screenshots must show sticky navigation at the top rather than
  // halfway down the captured document when a preceding test scrolled.
  const scroll = fullPage ? await page.evaluate(() => ({x:scrollX,y:scrollY})) : null;
  if (scroll) await page.evaluate(() => scrollTo({top:0,left:0,behavior:'instant'}));
  const passwordFields = page.locator('input[type="password"], input[autocomplete="current-password"], input[autocomplete="new-password"], input#password, input#confirmPassword');
  const passwordMasks: Locator[] = [];
  for (let i = 0; i < await passwordFields.count(); i++) {
    const field = passwordFields.nth(i);
    // Empty fields show the real input design; mask only entered secrets.
    if ((await field.inputValue()).length) passwordMasks.push(field);
  }
  const image = await page.screenshot({
    fullPage, animations: 'disabled', scale: 'css', timeout: 30000,
    // Also mask the login field if its password visibility toggle is active.
    maskColor: '#dce6df',
    mask: passwordMasks,
  });
  if (scroll) await page.evaluate(({x,y}) => scrollTo({top:y,left:x,behavior:'instant'}), scroll);
  await info.attach(name, { body: image, contentType: 'image/png' });
  // Review captures are evidence, not only snapshots. Production pages must fit the
  // viewport horizontally; intentional scrolling stays inside the table or modal.
  if (info.title.includes('gallery:') && !name.startsWith('template-') && name !== 'final-page') {
    const bounds = await page.evaluate(() => ({width: innerWidth, content: document.documentElement.scrollWidth,
      dialogs: Array.from(document.querySelectorAll('[role="dialog"], [role="alertdialog"]')).flatMap(el => {
        const r = el.getBoundingClientRect();
        return r.width && r.height && getComputedStyle(el).visibility !== 'hidden' ? [{left:r.left,right:r.right}] : [];
      })}));
    expect(bounds.content, name + ' must not overflow the viewport').toBeLessThanOrEqual(bounds.width + 1);
    for (const dialog of bounds.dialogs) {
      expect(dialog.left, name + ' dialog left edge').toBeGreaterThanOrEqual(-1);
      expect(dialog.right, name + ' dialog right edge').toBeLessThanOrEqual(bounds.width + 1);
    }
  }
}

/** Public landing-page sections can be taller than a phone viewport. */
export async function captureSection(section: Locator, name: string, info: TestInfo = test.info()) {
  await info.attach(name, {
    body: await section.screenshot({ animations: 'disabled', scale: 'css', timeout: 10000 }),
    contentType: 'image/png',
  });
}
