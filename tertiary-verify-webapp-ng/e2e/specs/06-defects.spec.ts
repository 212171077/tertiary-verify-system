import { test, expect, open } from '../fixtures/test';

// Match the Poultry Pal convention: assert the desired behavior; mark only after
// reaching the defect. An unexpected pass signals that the marker can be removed.
test('TV-002: lookup delete presents only one confirmation', async ({ page, signIn }) => {
  await signIn();
  await open(page, 'pages/lookup/titles');
  await page.locator('p-table tbody tr').filter({ hasText: 'Test Title' }).locator('button:has(.pi-trash)').click();
  await expect(page.locator('.p-confirmpopup:visible').first()).toBeVisible();
  await expect(page.locator('.p-confirmpopup:visible')).toHaveCount(1);
});
for (const route of ['events','faculties']) {
  test('TV-003: '+route+' delete must persist',async({page,signIn,api})=>{
    await signIn();
    await open(page,'pages/lookup/'+route);
    const row=page.locator('p-table tbody tr').filter({hasText:route==='events'?'Test Open Day':'Test Faculty'});
    await row.locator('button:has(.pi-trash)').click();
    await page.locator('.p-confirmpopup:visible').last().getByRole('button',{name:'Yes'}).click();
    expect(api.calls.filter(c=>c.method==='DELETE' && c.endpoint==='lookups/delete_'+(route==='events'?'event':'faculty')+'/1')).toHaveLength(1);
    await expect(row).toHaveCount(0);
  });
}

test('TV-004: password overlay does not obstruct sign-in on phones',async({page},info)=>{
  await open(page,'login');
  await page.locator('#input').fill('test');
  await page.locator('input[type=password]').fill('TestPassword123!');
  await expect(page.locator('.p-password-overlay')).toBeVisible();
  await page.getByRole('button',{name:'SIGN IN'}).click({trial:true,timeout:3000});
});
