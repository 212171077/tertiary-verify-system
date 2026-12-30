import { test, expect, open, screenshot } from '../fixtures/test';
import type { Locator } from '@playwright/test';

async function fieldSpacing(form: Locator) {
  // Dialog entry transitions temporarily scale controls; measure only the settled layout.
  const first = form.locator('.field input:not([type=hidden]),.field p-select').first();
  await expect(first).toBeVisible();
  await expect.poll(async()=> (await first.boundingBox())?.height ?? 0).toBeGreaterThanOrEqual(43);
  const fields=await form.locator('.field:visible:has(input:not([type=hidden]),p-select,textarea)').evaluateAll(nodes=>nodes.map(n=> {
    const field=n.getBoundingClientRect(), label=n.querySelector('label')?.getBoundingClientRect(),
      input=n.querySelector('input:not([type=hidden]),p-select,textarea')?.getBoundingClientRect();
    return {field:{x:field.x,y:field.y,w:field.width,h:field.height},label:label?{x:label.x,y:label.y,h:label.height}:null,input:input?{x:input.x,y:input.y,h:input.height}:null};
  }));
  expect(fields.length).toBeGreaterThanOrEqual(2);
  for(const f of fields) if(f.label && f.input) {
    expect(f.input.y-f.label.y-f.label.h).toBeLessThanOrEqual(12);
    expect(f.input.y-f.label.y-f.label.h).toBeGreaterThanOrEqual(-1);
    expect(f.input.h).toBeGreaterThanOrEqual(40);
  }
  for(let i=1;i<fields.length;i++){
    const a=fields[i-1],b=fields[i];
    if(a.input && b.label && Math.abs(a.field.x-b.field.x)<3 && b.field.y>a.field.y)
      expect(b.label.y-a.input.y-a.input.h).toBeLessThanOrEqual(24);
  }
}

test('public feedback and support display accessible messages and consistent controls',async({page,api},info)=>{
  await open(page,'login?dispaly-form=forgot-password');
  await page.getByRole('button',{name:'SUBMIT'}).click();
  await expect(page.getByRole('alert').filter({hasText:'Unable to reset password'})).toBeVisible();
  await screenshot(page,'recovery-validation-feedback',info);
  await open(page,'login?dispaly-form=support');
  for(const label of ['Full name','Email address','Phone number','Message']) await expect(page.getByLabel(label,{exact:true})).toBeVisible();
  await expect(page.locator('.tv-contact-list a')).toHaveCount(2);
  await expect(page.locator('.tv-contact-list a').first()).toHaveCSS('color','rgb(255, 255, 255)');
  const iconLayout=await page.locator('.tv-support-info').evaluate(el=>{
    const card=el.getBoundingClientRect(), icon=el.querySelector('.tv-support-message-icon')!.getBoundingClientRect(), glyph=el.querySelector('.tv-support-message-icon svg')!.getBoundingClientRect();
    return {centerDifference:Math.abs((card.left+card.right-icon.left-icon.right)/2),iconWidth:icon.width,glyphWidth:glyph.width,viewport:innerWidth,scrollWidth:document.documentElement.scrollWidth};
  });
  expect(iconLayout.centerDifference).toBeLessThanOrEqual(1);
  expect(iconLayout.iconWidth).toBeGreaterThanOrEqual(iconLayout.viewport<=640?84:112);
  expect(iconLayout.glyphWidth).toBeGreaterThanOrEqual(52);
  expect(iconLayout.scrollWidth).toBeLessThanOrEqual(iconLayout.viewport+1);
  await screenshot(page,'support-contact-layout',info);
  await open(page,'login?dispaly-form=data-privacy');
  await expect(page.locator('.tv-privacy-section')).toHaveCount(5);
  await screenshot(page,'privacy-sections',info);
});

test('profile, user management and lookup forms share field spacing and read-only data layout',async({page,signIn},info)=>{
  await signIn();await open(page,'pages/profile');
  await expect(page.locator('.tv-detail-item dt').filter({hasText:'Email'})).toBeVisible();
  await expect(page.locator('.tv-detail-grid input')).toHaveCount(0);
  await screenshot(page,'profile-readonly-details',info);
  await page.locator('button[ptooltip="Edit profile details"]').click();
  const dialog=page.getByRole('dialog');
  await fieldSpacing(dialog);await screenshot(page,'compact-profile-editor',info);
  await dialog.getByRole('button',{name:'Cancel'}).click();
  await open(page,'pages/users');await fieldSpacing(page.locator('#mainForm'));
  await screenshot(page,'compact-user-management',info);
  await open(page,'pages/lookup/titles');await fieldSpacing(page.locator('#mainForm'));
});

test('report details show labelled text rather than disabled inputs',async({page,signIn},info)=>{
  await signIn();await open(page,'pages/all-reported-institutions');
  const row=page.locator('p-table tbody tr').filter({hasText:'Reported Test College'});
  await expect(row.locator('.inst-status-badge')).toHaveText('Submitted');
  await row.locator('button:has(.pi-eye)').click();
  const dialog=page.getByRole('dialog',{name:'Reported Institution Details'});
  await expect(dialog.locator('dl')).toHaveCount(2);
  await expect(dialog.locator('dd#reportedProvince')).toHaveText('Test Province');
  await expect(dialog.locator('input')).toHaveCount(0);
  await expect(dialog.locator('dd').filter({hasText:'Not provided'}).first()).toBeVisible();
  await screenshot(page,'report-readonly-details',info);
});
