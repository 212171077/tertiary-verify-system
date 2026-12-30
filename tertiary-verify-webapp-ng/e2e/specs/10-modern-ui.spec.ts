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
  const originalLogo=page.locator('.tv-public-brand .tv-original-logo');
  await expect(originalLogo).toHaveAttribute('src','assets/layout/images/pages/logo.png');
  await expect(originalLogo).toBeVisible();
  const photo=page.locator('.tv-auth-photo');
  await expect(photo).toBeVisible();
  await expect(photo).toHaveAttribute('src','assets/layout/images/pages/tertiary-bg-new.jpg');
  await expect.poll(()=>photo.evaluate((img:HTMLImageElement)=>img.complete && img.naturalWidth > 0)).toBe(true);
  const photoBounds=await photo.evaluate((img:HTMLImageElement)=>({width:img.clientWidth,height:img.clientHeight,sourceWidth:img.naturalWidth,sourceHeight:img.naturalHeight,fit:getComputedStyle(img).objectFit}));
  expect(photoBounds.fit).toBe('contain');
  expect(Math.abs(photoBounds.height-photoBounds.width*photoBounds.sourceHeight/photoBounds.sourceWidth)).toBeLessThanOrEqual(1);
  await screenshot(page,'restored-original-logo-login',info);
  await fitViewport(page);
  await expect(page.locator('#input')).toBeVisible();
  expect((await page.locator('#input').boundingBox())!.height).toBeGreaterThanOrEqual(44);
  const icon=await page.locator('link[rel="icon"][type="image/svg+xml"]').getAttribute('href');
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
  await expect(page.locator('#topbar-logo')).toHaveAttribute('src','assets/layout/images/logo-white.png');
  await expect(page.locator('#topbar-logo')).toBeVisible();
  await screenshot(page,'restored-original-logo-dashboard',info);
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

test('original-logo favicon is served as SVG and multi-size ICO fallback', async ({page}) => {
  await open(page,'login');
  await expect(page.getByRole('button',{name:'SIGN IN'})).toBeVisible();
  const svg = page.locator('link[rel="icon"][type="image/svg+xml"]');
  const ico = page.locator('link[rel="icon"][type="image/x-icon"]');
  await expect(svg).toHaveAttribute('href','assets/layout/images/tertiary-verify-icon.svg?v=4');
  await expect(ico).toHaveAttribute('href','favicon.ico?v=4');
  const result = await page.evaluate(async()=>{
    const urls = Array.from(document.querySelectorAll<HTMLLinkElement>('link[rel="icon"]')).map(link=>link.href);
    return Promise.all(urls.map(async url=>{
      const res=await fetch(url);
      const img=new Image();
      img.src=url;
      await img.decode();
      return {ok:res.ok, type:res.headers.get('content-type'),width:img.naturalWidth,height:img.naturalHeight};
    }));
  });
  expect(result).toHaveLength(2);
  for (const icon of result) {
    expect(icon.ok).toBe(true);
    expect(icon.type).toMatch(/^image\//);
    expect(icon.width).toBeGreaterThanOrEqual(16);
    expect(icon.width).toBe(icon.height);
  }
  const fallback = await page.request.get('/favicon.ico');
  const advertised = await page.request.get('/favicon.ico?v=4');
  expect(fallback.ok()).toBe(true);
  const bytes=await fallback.body();
  expect(bytes.equals(await advertised.body())).toBe(true);
  expect(bytes.readUInt16LE(0)).toBe(0);
  expect(bytes.readUInt16LE(2)).toBe(1);
  const count=bytes.readUInt16LE(4);
  expect(count).toBe(5);
  const sizes=Array.from({length:count},(_,i)=>[bytes[6+i*16],bytes[7+i*16]]);
  expect(sizes.sort((a,b)=>a[0]-b[0])).toEqual([[16,16],[24,24],[32,32],[48,48],[64,64]]);
});
