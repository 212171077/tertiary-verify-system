import { test, expect, open, screenshot } from '../fixtures/test';
import type { Page } from '@playwright/test';

async function fitViewport(page: Page) {
  const geometry = await page.evaluate(() => ({viewport:innerWidth,content:document.documentElement.scrollWidth}));
  expect(geometry.content).toBeLessThanOrEqual(geometry.viewport + 1);
}

test('modern public layout keeps brand navigation and forms inside the viewport', async ({page}, info) => {
  await open(page,'login');
  await expect(page.getByRole('button',{name:'SIGN IN'})).toBeVisible();
  await expect(page.locator('.tv-auth-hero')).toBeVisible();
  await fitViewport(page);
  await expect(page.locator('#input')).toBeVisible();
  expect((await page.locator('#input').boundingBox())!.height).toBeGreaterThanOrEqual(44);
  const icon=await page.locator('link[rel="icon"]').getAttribute('href');
  expect(icon).toContain('tertiary-verify-icon.svg');
  await expect(page.locator('#login-menu a[aria-current="page"]')).toHaveText('LOGIN');
  await page.getByRole('link',{name:'DATA PRIVACY'}).click();
  await expect(page.getByRole('heading',{name:'Data Privacy'})).toBeVisible();
  await fitViewport(page);
  await expect(page.locator('#login-menu a[aria-current="page"]')).toHaveText('DATA PRIVACY');
  await page.evaluate(()=>scrollTo(0,document.body.scrollHeight));
  const header=await page.locator('.tv-public-header').boundingBox();
  expect(header!.y).toBeGreaterThanOrEqual(-1);
  await page.getByRole('link',{name:'SUPPORT',exact:true}).click();
  await expect(page.getByPlaceholder('Full name')).toBeVisible();
  await fitViewport(page);
  await screenshot(page,'modern-support',info);
});

test('workspace cards, task menu and lookup fields use the responsive design', async ({page,signIn},info) => {
  await signIn();
  await expect(page.locator('.tv-metric')).toHaveCount(4);
  await expect(page.locator('.overview-box-value')).toHaveText(['3','2','7','5']);
  await expect(page.locator('.tv-metric img')).toHaveCount(0);
  await fitViewport(page);
  await page.getByRole('link',{name:'Assigned tasks'}).click();
  await expect(page.getByText("You're all caught up.")).toBeVisible();
  await page.getByRole('link',{name:'Assigned tasks'}).click();
  await open(page,'pages/lookup/titles');
  await expect(page.getByRole('heading',{name:'Titles',exact:true})).toBeVisible();
  await fitViewport(page);
  const input=page.locator('#mainForm .field input').first();
  const label=page.locator('#mainForm .field label').first();
  const a=await input.boundingBox(), b=await label.boundingBox();
  expect(a!.height).toBeGreaterThanOrEqual(42);
  expect(a!.y).toBeGreaterThan(b!.y+b!.height-1);
  expect(Math.abs(a!.x-b!.x)).toBeLessThanOrEqual(2);
  await expect(page.locator('p-toast')).toHaveCount(1);
  const rowAction=page.locator('tbody button:has(.pi-database)').first();
  await expect(rowAction).toBeVisible();
  const actionBox=await rowAction.boundingBox();
  expect(Math.abs(actionBox!.width-actionBox!.height)).toBeLessThanOrEqual(2);
  if(info.project.name==='mobile'){
    await expect(page.locator('tbody .tv-cell-label').filter({hasText:'Description'}).first()).toBeVisible();
    await expect(page.locator('tbody .tv-cell-label').filter({hasText:'Actions'}).first()).toBeVisible();
  }
  await screenshot(page,'modern-titles',info);
  await open(page,'pages/all-reported-institutions');
  const actions=page.locator('tbody .tv-cell-actions button').first();
  await expect(actions).toBeVisible();
  const boxes=await page.locator('tbody tr').first().locator('.tv-cell-actions button').evaluateAll(buttons=>buttons.map(button=>button.getBoundingClientRect().top));
  expect(boxes).toHaveLength(4);
  expect(Math.max(...boxes)-Math.min(...boxes)).toBeLessThanOrEqual(2);
  await fitViewport(page);
  await screenshot(page,'modern-report-actions',info);
});
