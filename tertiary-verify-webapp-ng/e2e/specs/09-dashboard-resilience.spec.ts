import { test, expect, open, screenshot } from '../fixtures/test';

test('dashboard reports transport errors and recovers on the next poll', async ({page,signIn,api},info) => {
  await page.clock.install();
  api.errors.set('dashboard_cards_report',{status:503,body:{message:'Synthetic temporary failure'}});
  const year=new Date().getFullYear();
  api.errors.set('get_chart_stats_data_for_year/'+year,{status:503,body:{message:'Synthetic temporary failure'}});
  await signIn();
  await expect(page.getByText('Dashboard totals unavailable. Retrying automatically.')).toBeVisible();
  await expect(page.getByText('Yearly statistics unavailable. Retrying automatically.')).toBeVisible();
  await expect(page.locator('.overview-box-value').first()).toHaveText('—');
  await screenshot(page,'dashboard-retry',info);
  api.errors.delete('dashboard_cards_report');
  api.errors.delete('get_chart_stats_data_for_year/'+year);
  await page.clock.fastForward(31_000);
  await expect(page.locator('.overview-box-value').first()).toHaveText('3');
  await expect(page.getByText('Dashboard totals unavailable. Retrying automatically.')).toHaveCount(0);
  await expect(page.getByText(/No mobile app usage statistics available for the year/)).toBeVisible();
  await screenshot(page,'dashboard-recovered',info);
  // Navigating away must stop dashboard polling.
  await open(page,'pages/profile');
  await expect(page.getByRole('heading',{name:'My Profile'})).toBeVisible();
  const calls=api.calls.filter(c=>c.endpoint==='dashboard_cards_report').length;
  await page.clock.fastForward(31_000);
  expect(api.calls.filter(c=>c.endpoint==='dashboard_cards_report')).toHaveLength(calls);
});

test('ordinary users never load private mail logs',async({page,signIn,api})=>{
  await signIn('USER');
  await expect(page.locator('.overview-box-value').first()).toHaveText('3');
  await expect(page.getByRole('heading',{name:'All Mail Logs'})).toHaveCount(0);
  await expect(page.getByRole('heading',{name:'Pending Emails'})).toHaveCount(0);
  expect(api.calls.filter(c=>['find_pending_email','find_all_mailLogs'].includes(c.endpoint))).toHaveLength(0);
});

test('admin mail log table sorts and paginates populated records',async({page,signIn,api},info)=>{
  api.dashboardMailLogs=Array.from({length:12},(_,i)=>({id:i+1,subject:'Synthetic subject '+String(12-i).padStart(2,'0'),toEmail:'fixture@example.invalid',fromEmail:'fixture@example.invalid',status:'SENT',createDate:'2026-01-15T10:00:00'}));
  await signIn();
  const table=page.locator('.card').filter({has:page.getByRole('heading',{name:'All Mail Logs'})}).locator('p-table');
  await expect(table.locator('tbody tr')).toHaveCount(5);
  // On mobile the horizontal table can clip the header centre beside the column filter.
  // Click the actual sort icon (not the filter) at its visible pointer target.
  const sort = table.locator('th[pSortableColumn="subject"] p-sorticon');
  await sort.scrollIntoViewIfNeeded();
  await sort.click();
  await expect(table.locator('tbody tr').first()).toContainText('Synthetic subject 01');
  await table.getByRole('button',{name:/Next Page/i}).click();
  await expect(table.locator('tbody tr').first()).toContainText('Synthetic subject 06');
  await screenshot(page,'mail-logs-page-two',info);
});

test('restricted lookup management routes deny navigation without requesting private configuration',async({page,signIn,api})=>{
  await signIn('SPVS');
  await open(page,'pages/lookup/app-config');
  await expect(page.getByRole('heading',{name:'Access Denied'})).toBeVisible();
  expect(api.calls.filter(c=>c.endpoint==='lookups/find_all_app_configs')).toHaveLength(0);
});
