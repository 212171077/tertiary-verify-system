import { test, expect, open, dropdown, confirm, screenshot } from '../fixtures/test';
import { refreshInstitutionRow, verifyInstitutionRemoved } from '../fixtures/institution-directory';

test('register institution and reload the list with saved data', async ({ page, signIn, api }, info) => {
  await signIn();
  await open(page, 'pages/institution-registration');
  await expect(page.getByText('Test College Alpha', { exact: true })).toBeVisible();
  await page.getByRole('button', { name: 'ADD INSTITUTION' }).click();
  const dialog = page.getByRole('dialog',{name:'Add Institution'});
  await expect(dialog.locator('.p-panel-header')).toHaveCount(0);
  await expect(dialog.getByRole('button', { name: 'Save' })).toBeDisabled();
  await dropdown(page, '#institutionType', 'Test College');
  await dialog.locator('#institutionName').fill('Test New College');
  await dialog.locator('#accreditationNumber').fill('E2E-002');
  await dialog.locator('#contactNumber').fill('0110000000');
  await dialog.locator('#alternativeContactNumber').fill('0710000000');
  await dialog.locator('#email').fill('invalid');
  await expect(dialog.getByRole('button', { name: 'Save' })).toBeDisabled();
  await dialog.locator('#email').fill('new@example.invalid');
  await screenshot(page, 'institution-registration', info);
  await dialog.getByRole('button', { name: 'Save' }).click();
  await expect(page.getByText('Test New College', { exact: true })).toBeVisible();
  expect(api.calls.find(c => c.endpoint === 'register_institution')?.body).toMatchObject({ institutionName: 'Test New College', accreditationNumber: 'E2E-002', email: 'new@example.invalid' });
});
test('institution details, address, courses and confirmation wizard', async ({ page, signIn, api }, info) => {
  await signIn();
  await open(page, 'pages/institution-registration');
  await page.locator('tbody tr').filter({ hasText: 'Test College Alpha' }).locator('button:has(.pi-database)').click();
  await expect(page).toHaveURL(/institution-details/);
  await expect(page.locator('#institutionName')).toHaveValue('Test College Alpha');
  await page.locator('button[label="Next Page"]').click();
  await expect(page).toHaveURL(/address-details/);
  await expect(page.getByText('10 Test Road', { exact: true })).toBeVisible();
  await page.locator('button[label="Next Page"]').click();
  await expect(page).toHaveURL(/courses-details/);
  await expect(page.getByText('Test Computing', { exact: true })).toBeVisible();
  await page.locator('button[label="Next Page"]').click();
  await expect(page).toHaveURL(/confirm-details/);
  await expect(page.getByRole('heading', {name:'Institution Details'})).toBeVisible();
  await expect(page.getByText('10 Test Road', { exact: true }).first()).toBeVisible();
  await screenshot(page, 'institution-confirmation', info);
  await page.getByRole('button', { name: 'SUBMIT INSTITUTION DETAILS' }).click();
  // The approval confirmation is a centered, viewport-sized dialog on every screen.
  await confirm(page);
  await expect.poll(() => api.calls.find(c => c.endpoint === 'confirm_institution_details')?.body.institutionId).toBe(100);
});
test('supervisor approves an institution from pending queue', async ({ page, signIn, api }, info) => {
  api.institutions[0].status = 'PENDING-APPROVAL';
  await signIn('SPVS');
  await open(page, 'pages/pending-institutions');
  await expect(page.getByRole('heading', { name: 'Pending Approval Institutions' })).toBeVisible();
  await page.locator('tbody tr').filter({ hasText: 'Test College Alpha' }).locator('button:has(.pi-database)').click();
  await expect(page).toHaveURL(/pending-approval-view/);
  await expect(page.getByRole('heading', { name: 'Institution Details' })).toBeVisible();
  await screenshot(page, 'pending-approval', info);
  await page.getByRole('button', { name: 'APPROVE', exact: true }).click();
  await confirm(page);
  await expect(page).toHaveURL(/pending-institutions/);
  await expect(page.getByText('Test College Alpha', { exact: true })).toHaveCount(0);
  expect(api.calls.find(c => c.endpoint === 'approve_institution')?.body).toMatchObject({ userId: 1, institutionId: 100 });
});
test('supervisor rejects with a selected reason', async ({ page, signIn, api }) => {
  api.institutions[0].status = 'PENDING-APPROVAL';
  await signIn('SPVS');
  await open(page, 'pages/pending-approval-view?uuid=test-institution');
  await page.getByRole('button', { name: 'REJECT', exact: true }).click();
  const dialog = page.getByRole('dialog');
  await dialog.getByRole('button', { name: 'Submit' }).click();
  await expect(page.getByText('Please select at least one reject reason')).toBeVisible();
  await dialog.getByText('Test missing documents', { exact: true }).click();
  await dialog.getByRole('button', { name: 'Submit' }).click();
  await confirm(page);
  await expect(page).toHaveURL(/pending-institutions/);
  expect(api.calls.find(c => c.endpoint === 'reject_institution')?.body.rejectReasonIdList).toEqual([1]);
});
for (const action of ['prioritise', 'deprioritise']) {
  test('supervisor handles ' + action + ' request', async ({page, signIn, api}) => {
    await signIn('SPVS');
    await open(page, 'pages/institution-prioritisation?uuid=test-institution&task-id=42&action=' + action);
    const title = action === 'prioritise' ? 'Prioritise Institution' : 'De-prioritise Institution';
    await expect(page.getByRole('heading',{name:title})).toBeVisible();
    await expect(page.getByText('Institution Details',{exact:true})).toHaveCount(1);
    const notice=await page.locator('.tv-alert').boundingBox();
    const summary=await page.locator('.tv-priority-card').boundingBox();
    expect(summary!.y-(notice!.y+notice!.height)).toBeGreaterThanOrEqual(14);
    expect(summary!.y-(notice!.y+notice!.height)).toBeLessThanOrEqual(24);
    await screenshot(page,'priority-spacing-'+action,test.info());
    await page.getByRole('button',{name: 'APPROVE', exact:true}).click();
    await confirm(page);
    await expect(page.getByText('REPORTED INSTITUTIONS', { exact: true })).toBeVisible();
    expect(api.calls.find(c => c.endpoint === 'approve_prioritisation')?.body).toMatchObject({taskId:'42', institutionId:100, prioritise:action==='prioritise'});
  });
}

test('edit institution contact and persist the submitted payload',async({page,signIn,api})=>{
  await signIn();
  await open(page,'pages/manage-institution/institution-details?uuid=test-institution');
  await expect(page.locator('#institutionName')).toHaveValue('Test College Alpha');
  await page.locator('#institutionName').fill('Test College Updated');
  await page.getByRole('button',{name:'Save',exact:true}).click();
  await expect.poll(()=>api.calls.find(c=>c.endpoint==='update_institution')?.body.institutionName).toBe('Test College Updated');
});
test('address validation and creation',async({page,signIn,api})=>{
  await signIn();
  await open(page,'pages/manage-institution/institution-details?uuid=test-institution');
  await expect(page.locator('#institutionName')).toHaveValue('Test College Alpha');
  await page.locator('button[label="Next Page"]').click();
  await expect(page.getByText('10 Test Road',{exact:true})).toBeVisible();
  const save=page.getByRole('button',{name:'Save',exact:true});
  await expect(save).toBeDisabled();
  await page.locator('input#addLine1').fill('22 Test Road');
  await page.locator('input#addLine2').fill('Second Campus');
  await dropdown(page,'#province','Test Province');
  await dropdown(page,'#city','Test City');
  await page.locator('input#postalCode').fill('123');
  await expect(save).toBeDisabled();
  await page.locator('input#postalCode').fill('1234');
  await save.click();
  await expect(page.getByText('22 Test Road',{exact:true})).toBeVisible();
  expect(api.calls.find(c=>c.endpoint==='save_institution_address')?.body).toMatchObject({institutionId:100,addressLine1:'22 Test Road',code:'1234'});
});
test('institution removal requires confirmation',async({page,signIn,api})=>{
  await signIn();
  await open(page,'pages/institution-registration');
  const row=page.locator('p-table tbody tr').filter({hasText:'Test College Alpha'});
  await row.locator('button:has(.pi-trash)').click();
  await confirm(page);
  await expect(row).toHaveCount(0);
  expect(api.calls.find(c=>c.endpoint==='delete_institution/100')?.method).toBe('DELETE');
});
test('assign a course to a campus and verify association',async({page,signIn,api})=>{
  api.courses=[];
  await signIn();
  await open(page,'pages/manage-institution/institution-details?uuid=test-institution');
  await expect(page.locator('#institutionName')).toHaveValue('Test College Alpha');
  await page.locator('button[label="Next Page"]').click();
  await expect(page.getByText('10 Test Road',{exact:true})).toBeVisible();
  await page.locator('button[label="Next Page"]').click();
  await expect(page.getByText('Add course details',{exact:true})).toBeVisible();
  await page.locator('#courseList input').fill('Test Computing');
  await page.locator('.p-autocomplete-overlay').getByText('Test Computing',{exact:true}).click();
  await page.locator('p-table tbody tr').filter({hasText:'10 Test Road'}).getByRole('checkbox').check();
  await page.getByRole('button',{name:'Save',exact:true}).click();
  await expect(page.getByText('Course successfully added')).toBeVisible();
  expect(api.calls.find(c=>c.endpoint==='save_institution_course')?.body).toMatchObject({courseId:1,institutionId:100,addressIdList:[10]});
});
test('notification opens assigned verification task',async({page,signIn,api})=>{
  api.tasks=[{description:'Complete test verification',objective:'Review institution',url:'#/pages/manage-institution/institution-details?uuid=test-institution',image:'assets/layout/images/avatar.png'}];
  await signIn();
  await page.locator('.layout-topbar-icon:has(.pi-bell)').click();
  await page.getByText('Complete test verification',{exact:true}).click();
  await expect(page.locator('#institutionName')).toHaveValue('Test College Alpha');
});

// Regression: a cached first directory response does not include the just-created
// institution. The actual Angular table still has to display the subsequent result.
test('directory refresh waits for a newly persisted institution before filtering', async ({page, signIn, api}) => {
  await signIn();
  await open(page, 'pages/institution-registration');
  await expect(page.getByText('Test College Alpha', {exact:true})).toBeVisible();
  const record = {...api.institutions[0], id:101, uuid:'delayed-institution', institutionName:'Delayed College', accreditationNumber:'DELAYED-101'};
  let requests=0;
  await page.route('**/find_all_institution_details', async route => {
    if (route.request().method() !== 'GET') return route.fallback();
    requests++;
    // First GET simulates the stale list; the second exposes the persisted record.
    const records = requests === 1 ? api.institutions : [...api.institutions, record];
    await route.fulfill({status:200, contentType:'application/json', headers:{'access-control-allow-origin':'*','access-control-allow-headers':'authorization,content-type'}, body:JSON.stringify(records)});
  });
  const row = await refreshInstitutionRow(page, record.institutionName, record.accreditationNumber);
  await expect(row.getByText(record.institutionName, {exact:true})).toBeVisible();
  expect(requests).toBeGreaterThanOrEqual(2);
});


// Regression: navigating straight to the directory can leave its first GET
// in flight when a reload starts. Only the newly rendered table is evidence.
test('directory reload ignores a superseded request and waits for deletion rendering', async ({page, signIn, api}) => {
  await signIn();
  const record = {...api.institutions[0], id:102, uuid:'inflight-institution', institutionName:'In-flight College', accreditationNumber:'INFLIGHT-102'};
  let requests=0;
  let visible=true;
  let markFirstRequest!: () => void;
  const firstRequest=new Promise<void>(resolve => { markFirstRequest=resolve; });
  let releaseFirstRequest!: () => void;
  const firstResponse=new Promise<void>(resolve => { releaseFirstRequest=resolve; });
  await page.route('**/find_all_institution_details', async route => {
    if (route.request().method() !== 'GET') return route.fallback();
    const count=++requests;
    if (count===1) {
      markFirstRequest();
      await firstResponse;
    } else {
      // The second request can only arrive after the first page is replaced.
      releaseFirstRequest();
    }
    const records=count===1 || !visible ? api.institutions : [...api.institutions,record];
    try {
      await route.fulfill({status:200, contentType:'application/json', headers:{'access-control-allow-origin':'*','access-control-allow-headers':'authorization,content-type'}, body:JSON.stringify(records)});
    } catch (error) {
      // The initial browser request is deliberately aborted by navigation.
      if (count!==1) throw error;
    }
  });
  await open(page, 'pages/institution-registration');
  await firstRequest;
  const row=await refreshInstitutionRow(page, record.institutionName, record.accreditationNumber);
  await expect(row).toBeVisible();
  expect(requests).toBeGreaterThanOrEqual(2);
  visible=false;
  await verifyInstitutionRemoved(page, record.accreditationNumber);
  await expect(row).toHaveCount(0);
});

test('institution directory displays rounded-square logos and institution placeholders',async({page,signIn,api},info)=>{
  const base=structuredClone(api.institutions[0]);
  const uploaded='data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR4nGPkj2piYGBgYmBgYGBgAAAKuwDvDaX+TAAAAABJRU5ErkJggg==';
  api.institutions[0].image='assets/images/profile.png';
  api.institutions.push({...base,id:101,uuid:'logo-college',institutionName:'Logo college',image:uploaded});
  await signIn();await open(page,'pages/institution-registration');
  const placeholder=page.getByAltText(base.institutionName+' image');
  const actual=page.getByAltText('Logo college image');
  await expect(placeholder).toHaveAttribute('src','assets/images/institution-placeholder.svg');
  await expect(actual).toHaveAttribute('src',uploaded);
  for(const img of [placeholder,actual]){
    await expect(img).toBeVisible();
    const shape=await img.evaluate(el=>{const rect=el.getBoundingClientRect(),css=getComputedStyle(el);return {width:rect.width,height:rect.height,radius:parseFloat(css.borderRadius),fit:css.objectFit};});
    expect(Math.abs(shape.width-shape.height)).toBeLessThanOrEqual(1);
    expect(shape.radius).toBeGreaterThanOrEqual(6);
    expect(shape.radius).toBeLessThan(shape.width/2);
    expect(shape.fit).toBe('contain');
  }
  await screenshot(page,'rounded-institution-directory-images',info);
});
