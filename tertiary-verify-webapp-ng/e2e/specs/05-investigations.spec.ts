import { test, expect, open, screenshot } from '../fixtures/test';

test('administrator filters all reported institutions and views detail',async({page,signIn},info)=>{
  await signIn();
  await open(page,'pages/all-reported-institutions');
  await expect(page.getByRole('heading',{name:'All Reported Institutions'})).toBeVisible();
  const row=page.locator('p-table tbody tr').filter({hasText:'Reported Test College'});
  await expect(row).toBeVisible();
  await page.getByPlaceholder('Search Keyword').fill('no-match');
  await expect(row).toHaveCount(0);
  await page.getByPlaceholder('Search Keyword').clear();
  await row.locator('button:has(.pi-eye)').click();
  await expect(page.getByRole('dialog')).toBeVisible();
  await expect(page.getByRole('dialog').getByLabel('Province',{exact:true})).toHaveValue('Test Province');
  await screenshot(page,'reported-institution-details',info);
  await page.getByRole('dialog').getByRole('button',{name:'Ok'}).click();
});
test('investigator validates and submits feedback',async({page,signIn,api},info)=>{
  await signIn('INV');
  await open(page,'pages/my-reported-institutions');
  await expect(page.getByRole('heading',{name:'My Reported Institutions'})).toBeVisible();
  await page.locator('p-table tbody tr').filter({hasText:'Reported Test College'}).locator('button:has(.pi-database)').click();
  const dialog=page.getByRole('dialog');
  await dialog.getByRole('button',{name:'Submit'}).click();
  await expect(page.getByText('Please enter feedback details')).toBeVisible();
  await dialog.locator('.p-select').click();
  await page.getByRole('option',{name:'Under Investigation'}).click();
  await dialog.getByPlaceholder('Enter your feedback').fill('Test investigation complete');
  await screenshot(page,'investigation-feedback',info);
  await dialog.getByRole('button',{name:'Submit'}).click();
  await expect(page.getByText(/Investigation feedback submitted successfully/)).toBeVisible();
  expect(api.calls.find(c=>c.endpoint==='save_investigation')?.body).toMatchObject({reportedInstitutionId:200, status:'UnderInvestigation', feedbackDetails:'Test investigation complete'});
});
