import { test, expect, open, screenshot, db, sql, loginApi, postApi, getApi } from '../fixtures/test';

test('assigned investigator can cancel, validate, add repeated feedback and close a report; administrator can review history and contact details',async({page,request,signIn},info)=>{
  const name='E2E Closure '+info.project.name;
  const recipient='closure-'+info.project.name+'@example.invalid';
  const response=await request.post('/api/tertiary_verify/report_bogus_institution',{data:{
    userName:'Synthetic',userSurname:'Reporter',userEmail:recipient,userCellNumber:'0710000000',
    instName:name,instKnownAs:'Closure Test',instAddressLine1:'42 Test Road',instAddressLine2:'Test Campus',
    instAddressLine3:'',provinceName:'Test Province',instSuburb:'Test Suburb',instPostalCode:'1234',additionalInfo:'Synthetic closure checks'
  }});
  expect(response.status()).toBe(200);
  const {data:ref}=await response.json();
  const id=Number(db('SELECT id FROM reported_institutions WHERE ref_number='+sql(ref)));
  expect(id).toBeGreaterThan(0);
  const investigatorEmail=db('SELECT u.email FROM users u JOIN reported_institutions r ON r.investigator_id=u.id WHERE r.id='+id);
  const investigator=await loginApi(request,investigatorEmail);
  const rows=()=>page.locator('p-table tbody tr').filter({hasText:name});
  const feedbackCount=()=>db('SELECT COUNT(*) FROM investigation WHERE reported_institution_id='+id);
  const status=()=>db('SELECT status FROM reported_institutions WHERE id='+id);

  await signIn(investigatorEmail);await open(page,'pages/my-reported-institutions');
  await page.getByPlaceholder('Search Keyword').fill(name);
  await expect(rows()).toBeVisible();
  await rows().locator('button:has(.pi-database)').click();
  const dialog=page.getByRole('dialog',{name:'Investigator Feedback',exact:true});
  await dialog.getByPlaceholder('Enter your feedback').fill('Discard this unsaved text');
  await dialog.getByRole('button',{name:'Close'}).click();
  await expect(dialog).toBeHidden();
  expect(feedbackCount()).toBe('0');expect(status()).toBe('0');

  await rows().locator('button:has(.pi-database)').click();
  await expect(dialog.getByPlaceholder('Enter your feedback')).toHaveValue('');
  await dialog.getByPlaceholder('Enter your feedback').fill('   ');
  await dialog.getByRole('button',{name:'Submit'}).click();
  await expect(page.getByText('Please enter feedback details')).toBeVisible();
  expect(feedbackCount()).toBe('0');
  // The API also rejects blank and invalid enum values independently of the browser.
  for(const payload of [{status:'UnderInvestigation',feedbackDetails:'   '},{status:'INVALID',feedbackDetails:'Invalid'}]){
    const invalid=await postApi(request,'save_investigation',investigator.token,{reportedInstitutionId:id,...payload});
    expect(invalid.status()).toBe(400);
    expect(feedbackCount()).toBe('0');expect(status()).toBe('0');
  }
  const steps=[['Under Investigation','Initial investigation','1'],['Investigation Pending','Waiting on records','2'],['Closed','Final investigation report','3']];
  for(const [index,[label,text,dbStatus]] of steps.entries()){
    if(index>0) await rows().locator('button:has(.pi-database)').click();
    await expect(dialog).toBeVisible();
    await dialog.locator('.p-select').click();
    if(index>0) await expect(page.getByRole('option',{name:'Submitted',exact:true})).toHaveCount(0);
    await page.getByRole('option',{name:label,exact:true}).click();
    await dialog.getByPlaceholder('Enter your feedback').fill(text);
    const saved=page.waitForResponse(r=>r.url().endsWith('/save_investigation')&&r.request().method()==='POST');
    await dialog.getByRole('button',{name:'Submit'}).click();
    expect((await saved).status()).toBe(200);
    await expect(dialog).toBeHidden();
    expect(status()).toBe(dbStatus);expect(feedbackCount()).toBe(String(index+1));
    if(index<2) {
      await expect(rows().getByText(label,{exact:true})).toBeVisible();
      const backward=await postApi(request,'save_investigation',investigator.token,{reportedInstitutionId:id,status:'Submitted',feedbackDetails:'Backwards'});
      expect(backward.status()).toBe(400);expect(status()).toBe(dbStatus);expect(feedbackCount()).toBe(String(index+1));
    }
  }
  await expect(rows()).toHaveCount(0);
  const own=await getApi(request,'find_open_reported_institution/'+investigator.id,investigator.token);
  expect(own.some((row:any)=>row.id===id)).toBe(false);
  const closed=await postApi(request,'save_investigation',investigator.token,{reportedInstitutionId:id,status:'UnderInvestigation',feedbackDetails:'Attempt to reopen'});
  expect(closed.status()).toBe(409);expect(status()).toBe('3');expect(feedbackCount()).toBe('3');
  const tracked=await request.get('/api/tertiary_verify/find_reported_institution/'+ref);
  const result=await tracked.json();
  expect(result).toMatchObject({success:true,status:'Closed'});
  for(const step of steps)expect(result.investigatorFeedback).toContain(step[1]);

  await page.evaluate(()=>{localStorage.clear();sessionStorage.clear();});
  await signIn('admin');await open(page,'pages/all-reported-institutions');
  await page.getByPlaceholder('Search Keyword').fill(name);
  await expect(rows().getByText('Closed',{exact:true})).toBeVisible();
  await rows().locator('button:has(.pi-user)').click();
  const investigatorDetails=page.getByRole('dialog',{name:'Investigator Details'});
  await expect(investigatorDetails.getByLabel('Email',{exact:true})).toHaveValue(investigatorEmail);
  await screenshot(page,'live-investigator-contact',info);
  await investigatorDetails.getByRole('button',{name:'Ok'}).click();
  await expect(investigatorDetails).toBeHidden();
  await rows().locator('button:has(.pi-id-card)').click();
  const reporterDetails=page.getByRole('dialog',{name:"Reporter's Details"});
  await expect(reporterDetails.getByLabel('Email',{exact:true})).toHaveValue(recipient);
  await expect(reporterDetails.getByLabel('Cell Number',{exact:true})).toHaveValue('0710000000');
  await screenshot(page,'live-reporter-contact',info);
  await reporterDetails.getByRole('button',{name:'Ok'}).click();
  await expect(reporterDetails).toBeHidden();
  await rows().locator('button:has(.pi-verified)').click();
  const history=page.getByRole('dialog',{name:'Investigator Feedback History'});
  for(const step of steps)await expect(history.getByText(step[1],{exact:true})).toBeVisible();
  await screenshot(page,'live-closed-investigation-history',info);
});
