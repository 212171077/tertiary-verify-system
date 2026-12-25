import { test, expect, open, db, sql, screenshot, loginApi, getApi, postApi } from '../fixtures/test';

test('TV-LIVE-001: investigator should be authorised to load assigned reports',async({request})=>{
  const session=await loginApi(request,'investigator');
  expect(session.roles).toContain('ROLE_INV');
  const response=await request.get('/api/tertiary_verify/find_open_reported_institution/'+session.id,{headers:{Authorization:'Bearer '+session.token}});
  // Existing controller allows ADMIN or SPVS, but the investigator menu calls this endpoint.
  // Only record the known 403 as expected; unrelated errors remain unexpected.
  expect([200,403]).toContain(response.status());
  test.fail(true,'TV-LIVE-001: investigator is excluded from the assigned-report endpoint');
  expect(response.status()).toBe(200);
});

test('administrator views report; real investigator feedback persists status and history',async({page,request,signIn},info)=>{
  const name='E2E Report '+info.project.name;
  await signIn('admin');await open(page,'pages/all-reported-institutions');
  await page.getByPlaceholder('Search Keyword').fill(name);
  const row=page.locator('p-table tbody tr').filter({hasText:name});
  await expect(row).toBeVisible();
  await expect(row.locator('button:has(.pi-database)')).toHaveCount(0);
  const id=Number(db('SELECT id FROM reported_institutions WHERE institution_name='+sql(name)));
  const session=await loginApi(request,'investigator');
  const feedback='Synthetic investigation feedback '+info.project.name;
  // The investigator's list API denies its own role (TV-LIVE-001).
  // Exercise the real, permitted write endpoint independently without elevating privileges.
  const res=await postApi(request,'save_investigation',session.token,{reportedInstitutionId:id,status:'UnderInvestigation',feedbackDetails:feedback});
  expect(res.status()).toBe(200);
  expect(db('SELECT status FROM reported_institutions WHERE id='+id)).toBe('1');
  expect(db('SELECT description FROM investigation WHERE reported_institution_id='+id)).toBe(feedback);
  await page.reload();
  await page.getByPlaceholder('Search Keyword').fill(name);
  await expect(row.getByText('Under Investigation',{exact:true})).toBeVisible();
  await row.locator('button:has(.pi-verified)').click();
  await expect(page.getByText(feedback,{exact:true})).toBeVisible();
  await screenshot(page,'live-investigation-history',info);
  const admin=await loginApi(request,'admin');
  const list=await getApi(request,'find_all_reported_institution',admin.token);
  expect(list.find((i:any)=>i.id===id).status).toBe('Under Investigation');
});
