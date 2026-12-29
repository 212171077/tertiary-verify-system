import { test, expect, open, select, confirm, db, sql, mailCount, screenshot, loginApi, getApi, postApi } from '../fixtures/test';
import {Page, TestInfo} from '@playwright/test';
import {refreshInstitutionRow} from '../../e2e/fixtures/institution-directory';

async function completeWizard(page:Page,name:string,accreditation:string,info:TestInfo) {
  await open(page,'pages/institution-registration');
  await page.getByRole('button',{name:'ADD INSTITUTION'}).click();
  const dialog=page.getByRole('dialog');
  await expect(dialog.getByRole('button',{name:'Save'})).toBeDisabled();
  await select(page,'#institutionType','Test College');
  await dialog.locator('#institutionName').fill(name);
  await dialog.locator('#accreditationNumber').fill(accreditation);
  await dialog.locator('#contactNumber').fill('0110000000');
  await dialog.locator('#alternativeContactNumber').fill('0710000000');
  await dialog.locator('#email').fill(accreditation.toLowerCase()+'@example.invalid');
  const registration=page.waitForResponse(r=>r.url().endsWith('/register_institution') && r.request().method()==='POST');
  await dialog.getByRole('button',{name:'Save'}).click();
  expect((await registration).status()).toBe(200);
  await expect(dialog).toBeHidden();
  // Registration is asynchronous. Wait for both persistence and task creation
  // before fetching the directory so the cache eviction can complete.
  await expect.poll(()=>db('SELECT COUNT(*) FROM institution WHERE accreditation_number='+sql(accreditation)),{timeout:30_000}).toBe('1');
  const instId=Number(db('SELECT id FROM institution WHERE accreditation_number='+sql(accreditation)));
  expect(instId).toBeGreaterThan(0);
  await expect.poll(()=>db('SELECT COUNT(*) FROM task WHERE class_id='+instId+' AND completed=0'),{timeout:30_000}).toBe('1');
  const row=await refreshInstitutionRow(page,instId,name);
  await row.locator('button:has(.pi-database)').click();
  await expect(page.locator('#institutionName')).toHaveValue(name);
  await page.getByRole('button',{name:'Next Page'}).click();

  const save=page.getByRole('button',{name:'Save',exact:true});
  await expect(save).toBeDisabled();
  await page.locator('input#addLine1').fill('22 Test Road');
  await page.locator('input#addLine2').fill('Main Campus');
  await select(page,'#province','Test Province');await select(page,'#city','Test City');
  await page.locator('input#postalCode').fill('123');await expect(save).toBeDisabled();
  await page.locator('input#postalCode').fill('1234');
  await save.click();
  await expect(page.getByText('22 Test Road',{exact:true})).toBeVisible();
  expect(db('SELECT COUNT(*) FROM address WHERE institution_id='+Number(instId))).toBe('1');
  await page.getByRole('button',{name:'Next Page'}).click();
  await page.locator('#courseList input').fill('Test Computing');
  await page.locator('.p-autocomplete-panel').getByText('Test Computing',{exact:true}).click();
  await page.locator('p-table tbody tr').filter({hasText:'22 Test Road'}).locator('.p-checkbox-box').click();
  await page.getByRole('button',{name:'Save',exact:true}).click();
  await expect(page.getByText('Course successfully added')).toBeVisible();
  expect(db('SELECT COUNT(*) FROM institution_course WHERE institution_id='+Number(instId))).toBe('1');
  expect(db('SELECT COUNT(*) FROM inst_course_address a JOIN institution_course c ON a.institution_course_id=c.id WHERE c.institution_id='+Number(instId))).toBe('1');
  await page.getByRole('button',{name:'Next Page'}).click();
  await expect(page.getByRole('heading',{name:'Institution Details'})).toBeVisible();
  await expect(page.getByText('Test Computing',{exact:true}).first()).toBeVisible();
  await screenshot(page,'live-confirm-institution',info);
  await page.getByRole('button',{name:'SUBMIT INSTITUTION DETAILS'}).click();
  await confirm(page,info.project.name==='mobile');
  await expect.poll(()=>db('SELECT status FROM institution WHERE id='+Number(instId))).toBe('2'); // ApprovalStatusEnum.PendingApproval
  await expect.poll(()=>db('SELECT COUNT(*) FROM task WHERE class_id='+Number(instId)+' AND completed=1')).toBe('1');
  await expect.poll(()=>mailCount('supervisor@example.invalid','Institution Registration',name),{timeout:30_000}).toBeGreaterThan(0);
  return Number(instId);
}
for(const decision of ['approve','reject']){
  test('register, complete verification and '+decision+' with real database and mail',async({page,request,signIn},info)=>{
    test.setTimeout(180_000 + (process.env.E2E_HEADLESS==='1'?0:80_000));
    const name='E2E '+info.project.name+' '+decision+' College';
    const accreditation='E2E-'+info.project.name+'-'+decision;
    await signIn('admin');
    const id=await completeWizard(page,name,accreditation,info);
    await signIn('supervisor');
    await open(page,'pages/pending-institutions');
    const row=page.locator('tbody tr').filter({hasText:name});
    await expect(row).toBeVisible();
    await row.locator('button:has(.pi-database)').click();
    await expect(page.getByRole('heading',{name:'Institution Details'})).toBeVisible();
    if(decision==='approve'){
      await page.getByRole('button',{name:'APPROVE',exact:true}).click();
      await confirm(page,info.project.name==='mobile');
    } else {
      await page.getByRole('button',{name:'REJECT',exact:true}).click();
      const dialog=page.getByRole('dialog');
      await dialog.getByRole('button',{name:'Submit'}).click();
      await expect(page.getByText('Please select at least one reject reason')).toBeVisible();
      await dialog.getByText('Test missing documents',{exact:true}).click();
      await dialog.getByRole('button',{name:'Submit'}).click();
      await confirm(page,info.project.name==='mobile');
      await expect.poll(()=>db('SELECT COUNT(*) FROM institution_reject_reason WHERE institution_id='+id)).toBe('1');
    }
    await expect(page).toHaveURL(/pending-institutions/);
    await expect(row).toHaveCount(0);
    await expect.poll(()=>db('SELECT status FROM institution WHERE id='+id)).toBe(decision==='approve'?'0':'1');
    const session=await loginApi(request,'admin');
    const details=await getApi(request,'find_all_institution_details',session.token);
    expect(details.find((i:any)=>i.id===id).status).toBe(decision==='approve'?'APPROVED':'REJECTED');
    await expect.poll(()=>mailCount('admin@example.invalid',decision==='approve'?'Institution Approved':'Institution Rejected',name),{timeout:30_000}).toBeGreaterThan(0);
  });
}
test('incomplete institution cannot be submitted; protected API removal persists',async({page,signIn,request},info)=>{
  const session=await loginApi(request,'admin');
  const name='E2E incomplete '+info.project.name;
  const accreditation='E2E-INCOMP-'+info.project.name;
  const response=await postApi(request,'register_institution',session.token,{creatorUserID:session.id,institutionName:name,contactNumber:'0110000000',alternativeContactNumber:'0710000000',email:'incomplete@example.invalid',institutionType:'Test College',accreditationNumber:accreditation});
  expect(response.status()).toBe(200);
  await expect.poll(()=>db('SELECT COUNT(*) FROM institution WHERE accreditation_number='+sql(accreditation))).toBe('1');
  const id=Number(db('SELECT id FROM institution WHERE accreditation_number='+sql(accreditation)));
  const invalid=await postApi(request,'confirm_institution_details',session.token,{userId:session.id,institutionId:id});
  expect(invalid.status()).toBe(400);
  expect(db('SELECT status FROM institution WHERE id='+id)).toBe('7');
  await signIn('admin');await open(page,'pages/institution-registration');
  const row=await refreshInstitutionRow(page,id,name);
  // Verify the actual protected endpoint and the resulting UI after refresh.
  // The existing duplicate PrimeNG confirmation popup defect can swallow pointer actions.
  const deletion=await request.delete('/api/tertiary_verify/delete_institution/'+id,{headers:{Authorization:'Bearer '+session.token}});
  expect(deletion.status()).toBe(200);
  expect(db('SELECT deleted FROM institution WHERE id='+id)).toBe('1');
  await page.reload();
  await page.getByPlaceholder('Search Keyword').fill(name);
  await expect(row).toHaveCount(0);
});
for(const action of ['prioritise','deprioritise']){
  test('supervisor handles '+action+' task via real notifications',async({page,signIn,request},info)=>{
    const uuid='e2e-'+info.project.name+'-'+action;
    const name='E2E Priority '+info.project.name+' '+action;
    const id=Number(db('SELECT id FROM institution WHERE uuid='+sql(uuid)));
    const admin=await loginApi(request,'admin');
    const response=await postApi(request,action==='prioritise'?'prioritise_institution':'deprioritise_institution',admin.token,{uuid,userId:admin.id});
    expect(response.status()).toBe(200);
    await expect.poll(()=>db('SELECT COUNT(*) FROM task WHERE class_id='+id+' AND completed=0')).toBe('1');
    const task=Number(db('SELECT id FROM task WHERE class_id='+id+' AND completed=0'));
    await signIn('supervisor');
    await page.locator('.layout-topbar-icon:has(.pi-bell)').click();
    const link=page.locator('a[href*="'+uuid+'"][href*="task-id='+task+'"]');
    await expect(link).toBeVisible();await link.click();
    await expect(page.getByText(name,{exact:true})).toBeVisible();
    // Approval of prioritisation or refusal of de-prioritisation both have distinct effects.
    const decision=action==='prioritise'?'APPROVE':'REJECT';
    await page.getByRole('button',{name:decision,exact:true}).click();
    await confirm(page,info.project.name==='mobile');
    await expect.poll(()=>db('SELECT completed FROM task WHERE id='+task)).toBe('1');
    expect(db('SELECT prioritize FROM institution WHERE id='+id)).toBe('1');
  });
}
