import { test, expect, open } from '../fixtures/test';

// Match the Poultry Pal convention: assert the desired behavior; mark only after
// reaching the defect. An unexpected pass signals that the marker can be removed.
test('TV-002: lookup delete presents only one confirmation', async ({ page, signIn }) => {
  await signIn();
  await open(page, 'pages/lookup/titles');
  await page.locator('p-table tbody tr').filter({ hasText: 'Test Title' }).locator('button:has(.pi-trash)').click();
  await expect(page.locator('.p-confirm-popup:visible').first()).toBeVisible();
  test.fail(true, 'Multiple confirmation popups share the same key.');
  await expect(page.locator('.p-confirm-popup:visible')).toHaveCount(1);
});
for (const route of ['events','faculties']) {
  test('TV-003: '+route+' delete must persist',async({page,signIn,api})=>{
    await signIn();
    await open(page,'pages/lookup/'+route);
    const row=page.locator('p-table tbody tr').filter({hasText:route==='events'?'Test Open Day':'Test Faculty'});
    await row.locator('button:has(.pi-trash)').click();
    await page.locator('.p-confirm-popup:visible').last().getByRole('button',{name:'Yes'}).click();
    test.fail(true, 'Existing handlers show Deleted but do not call a delete endpoint.');
    await expect(row).toHaveCount(0);
  });
}

test('TV-004: password overlay does not obstruct sign-in on phones',async({page},info)=>{
  await open(page,'login');
  await page.locator('#input').fill('test');
  await page.locator('input[type=password]').fill('TestPassword123!');
  await expect(page.locator('.p-password-panel')).toBeVisible();
  test.fail(info.project.name==='mobile','The password-strength overlay intercepts the visible Sign In button on narrow screens.');
  await page.getByRole('button',{name:'SIGN IN'}).click({trial:true,timeout:3000});
});
