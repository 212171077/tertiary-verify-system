import { largeUploadPng } from '../fixtures/large-upload';
import { test, expect, open, dropdown, confirm, screenshot } from '../fixtures/test';
import { address } from '../fixtures/data';

test.setTimeout(90_000);
const instRoute = 'pages/manage-institution';
const row = (page:any, name:string) => page.locator('p-table tbody tr').filter({hasText:name});
const confirmation = (page:any) => page.locator('.p-confirmdialog:visible').last();
async function chooseOption(page:any, label:string) {
  await page.getByRole('button',{name:'Options',exact:true}).click();
  await page.getByRole('menuitem', {name:label,exact:true}).click();
}
test('campus editing discard preserves original; edit and unassigned deletion persist', async({page,signIn,api})=>{
  api.courses=[];
  await signIn(); await open(page,instRoute+'/address-details?uuid=test-institution');
  const original=row(page,'10 Test Road');
  await original.getByRole('button',{name:'Edit address'}).click();
  await expect(page.locator('input#addLine1')).toHaveValue('10 Test Road');
  await expect(page.locator('input#postalCode')).toHaveValue('1234');
  await expect(page.locator('#city .p-select-label')).toHaveText('Test City');
  await page.locator('input#addLine1').fill('Discarded Campus');
  await page.getByRole('button',{name:'Discard'}).click();
  await confirmation(page).getByRole('button',{name:'No'}).click();
  await expect(page.locator('input#addLine1')).toHaveValue('Discarded Campus');
  await page.getByRole('button',{name:'Discard'}).click();
  await confirm(page);
  await expect(original).toBeVisible();
  expect(api.calls.filter(c=>c.endpoint==='save_institution_address')).toHaveLength(0);
  await original.getByRole('button',{name:'Edit address'}).click();
  await page.locator('input#addLine1').fill('10 Edited Campus');
  await page.locator('input#postalCode').fill('bad');
  await expect(page.getByRole('button',{name:'Save',exact:true})).toBeDisabled();
  await page.locator('input#postalCode').fill('4321');
  await page.getByRole('button',{name:'Save',exact:true}).click();
  await expect(row(page,'10 Edited Campus')).toBeVisible();
  expect(api.calls.find(c=>c.endpoint==='save_institution_address')?.body).toMatchObject({id:10,institutionId:100,addressLine1:'10 Edited Campus',code:'4321',city:'Test City',province:'Test Province'});
  await page.reload();
  const updated=row(page,'10 Edited Campus');
  await expect(updated).toHaveCount(1);
  await updated.getByRole('button',{name:'Delete address'}).click();
  await confirmation(page).getByRole('button',{name:'No'}).click();
  await expect(updated).toBeVisible();
  await updated.getByRole('button',{name:'Delete address'}).click();
  await confirm(page);
  await expect(updated).toHaveCount(0);
  expect(api.calls.filter(c=>c.endpoint==='delete_address/10')).toHaveLength(1);
});

test('multi-campus assignment prevents campus deletion until course removed',async({page,signIn,api},info)=>{
  api.courses=[];
  api.institutions[0].addressList.push({...structuredClone(address),id:11,addressLine1:'22 Second Campus'});
  await signIn(); await open(page,instRoute+'/courses-details?uuid=test-institution');
  await page.locator('#courseList input').fill('Test Computing');
  await page.locator('.p-autocomplete-overlay').getByText('Test Computing',{exact:true}).click();
  await row(page,'10 Test Road').getByRole('checkbox').check();
  await row(page,'22 Second Campus').getByRole('checkbox').check();
  await page.getByRole('button',{name:'Save',exact:true}).click();
  await expect(page.getByText('Course successfully added')).toBeVisible();
  expect(api.calls.find(c=>c.endpoint==='save_institution_course')?.body).toMatchObject({institutionId:100,courseId:1,addressIdList:[10,11]});
  const course=row(page,'Test Computing');
  await course.locator('button:has(.pi-map-marker)').click();
  await expect(page.locator('.p-popover:visible').getByText('22 Second Campus',{exact:true})).toBeVisible();
  await screenshot(page,'multiple-campuses',info);
  await page.keyboard.press('Escape');
  await open(page,instRoute+'/address-details?uuid=test-institution');
  await row(page,'22 Second Campus').getByRole('button',{name:'Delete address'}).click();
  await confirm(page);
  await expect(page.getByText('Address is in use and cannot be deleted.')).toBeVisible();
  await expect(row(page,'22 Second Campus')).toBeVisible();
  await open(page,instRoute+'/courses-details?uuid=test-institution');
  await course.getByRole('button',{name:'Delete institution course'}).click();
  await confirmation(page).getByRole('button',{name:'No'}).click();
  await expect(course).toBeVisible();
  await course.getByRole('button',{name:'Delete institution course'}).click();
  await confirm(page);
  await expect(course).toHaveCount(0);
  await open(page,instRoute+'/address-details?uuid=test-institution');
  await row(page,'22 Second Campus').getByRole('button',{name:'Delete address'}).click();
  await confirm(page);
  await expect(row(page,'22 Second Campus')).toHaveCount(0);
  await expect(row(page,'10 Test Road')).toBeVisible();
});

test('institution options: view rejection history, cancel and request prioritisation or deprioritisation, expiry and accreditation date',async({page,signIn,api})=>{
  await signIn(); await open(page,instRoute+'/institution-details?uuid=test-institution');
  await expect(page.locator('#institutionName')).toHaveValue('Test College Alpha');
  await chooseOption(page,'Reject Reasons');
  await expect(page.getByText('Test rejection reason')).toBeVisible();
  await page.getByRole('dialog',{name:'Reject Reasons'}).getByRole('button',{name:'Ok'}).click();
  for(const label of ['Prioritise','Deprioritise','Change to expired']){
    const endpoint=label==='Prioritise'?'prioritise_institution':label==='Deprioritise'?'deprioritise_institution':'update_institution_status';
    await chooseOption(page,label);
    await confirmation(page).getByRole('button',{name:'No'}).click();
    expect(api.calls.filter(c=>c.endpoint===endpoint)).toHaveLength(0);
    await chooseOption(page,label); await confirm(page);
    await expect.poll(()=>api.calls.filter(c=>c.endpoint===endpoint).length).toBe(1);
  }
  await chooseOption(page,'Update Start Date'); await confirm(page);
  const dateDialog=page.getByRole('dialog',{name:'Update Accreditation Start Date'});
  await expect(dateDialog).toBeVisible();
  await dateDialog.getByRole('button',{name:'Close'}).click();
  expect(api.calls.filter(c=>c.endpoint==='update_accreditation_start_date')).toHaveLength(0);
  await chooseOption(page,'Update Start Date'); await confirm(page);
  await expect(dateDialog.getByRole('grid')).toBeVisible();
  const day=dateDialog.getByRole('gridcell',{name:'2',exact:true}).locator('span[data-date]');
  await day.click();
  await expect(day).toHaveClass(/p-datepicker-day-selected/);
  await dateDialog.getByRole('button',{name:'Submit'}).click();
  await expect.poll(()=>api.calls.filter(c=>c.endpoint==='update_accreditation_start_date').length).toBe(1);
  expect(api.calls.find(c=>c.endpoint==='update_accreditation_start_date')?.body.institutionId).toBe(100);
});

test('institution image validates file type and persists new image after reload',async({page,signIn,api})=>{
  await signIn();await open(page,instRoute+'/institution-details?uuid=test-institution');
  await page.locator('#fileInput').setInputFiles({name:'malformed.txt',mimeType:'text/plain',buffer:Buffer.from('not image')});
  await expect(page.getByText('Choose a JPG, PNG or GIF image under 5 MB.')).toBeVisible();
  expect(api.calls.filter(c=>c.endpoint==='update_institution_image')).toHaveLength(0);
  const png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR4nGPkj2piYGBgYmBgYGBgAAAKuwDvDaX+TAAAAABJRU5ErkJggg==','base64');
  await page.locator('#fileInput').setInputFiles({name:'institution.png',mimeType:'image/png',buffer:png});
  await expect(page.getByAltText('Institution image')).toHaveAttribute('src',/^data:image\/png;base64,/);
  const photo=await page.getByAltText('Institution image').evaluate(el=>{const r=el.getBoundingClientRect(),style=getComputedStyle(el);return {width:r.width,height:r.height,radius:parseFloat(style.borderTopLeftRadius),fit:style.objectFit};});
  expect(Math.abs(photo.width-photo.height)).toBeLessThanOrEqual(1);
  expect(photo.radius).toBeGreaterThanOrEqual(8);
  expect(photo.radius).toBeLessThan(photo.width/2);
  expect(photo.fit).toBe('contain');
  await expect(page.getByAltText('Profile photo')).toHaveCSS('border-radius','50%');
  expect(api.calls.find(c=>c.endpoint==='update_institution_image')?.body).toMatchObject({institutionId:100,contentType:'image/png',image:png.toString('base64')});
  await page.reload();
  await expect(page.getByAltText('Institution image')).toHaveAttribute('src',/^data:image\/png;base64,/);
});

test('large institution image is compressed before transport',async({page,signIn,api})=>{
  await signIn();await open(page,instRoute+'/institution-details?uuid=test-institution');
  const large=await largeUploadPng(page);
  expect(large.length).toBeGreaterThan(1024*1024);
  await page.locator('#fileInput').setInputFiles({name:'campus-large.png',mimeType:'image/png',buffer:large});
  const avatar=page.getByAltText('Institution image');
  await expect(avatar).toHaveAttribute('src',/^data:image\/jpeg;base64,/);
  const upload=api.calls.find(c=>c.endpoint==='update_institution_image')!;
  expect(upload.body.contentType).toBe('image/jpeg');
  expect(Buffer.byteLength(JSON.stringify(upload.body))).toBeLessThan(300*1024);
  await expect.poll(()=>avatar.evaluate((img:HTMLImageElement)=>[img.naturalWidth,img.naturalHeight])).toEqual([512,384]);
});

test('registration discard requires confirmation and opens a clean form',async({page,signIn,api})=>{
  await signIn();await open(page,'pages/institution-registration');
  await page.getByRole('button',{name:'ADD INSTITUTION'}).click();
  const registration=page.getByRole('dialog',{name:'Add Institution'});
  await registration.locator('#institutionName').fill('Unsaved institution');
  await registration.getByRole('button',{name:'Close',exact:true}).click();
  await confirmation(page).getByRole('button',{name:'No'}).click();
  await expect(registration.locator('#institutionName')).toHaveValue('Unsaved institution');
  await registration.getByRole('button',{name:'Close',exact:true}).click();
  await confirm(page);
  await expect(registration).toBeHidden();
  await page.getByRole('button',{name:'ADD INSTITUTION'}).click();
  await expect(registration.locator('#institutionName')).toHaveValue('');
  await expect(registration.getByRole('button',{name:'Save',exact:true})).toBeDisabled();
  expect(api.calls.filter(c=>c.endpoint==='register_institution')).toHaveLength(0);
});

for (const screen of [
  {name:'course editor',route:'pages/manage-institution/courses-details?uuid=test-institution',role:'ADMIN'},
  {name:'institution confirmation',route:'pages/manage-institution/confirm-details?uuid=test-institution',role:'ADMIN'},
  {name:'supervisor approval',route:'pages/pending-approval-view?uuid=test-institution',role:'SPVS'}
] as const) {
  test('course campuses popover fits '+screen.name+' and retains all address data',async({page,signIn,api},info)=>{
    const first={...address,id:10,addressLine1:'10 Test Road',addressLine2:'Main Campus',addressLine3:'',addressLine4:'',examinationNumber:'EX-001'};
    const second={...address,id:11,addressLine1:'22 Second Campus',addressLine2:'Long campus building name with many words',addressLine3:'',addressLine4:'',examinationNumber:''};
    api.institutions[0].addressList=[second,first];
    api.courses[0].addressList=[second,first];
    if(screen.role==='SPVS') api.institutions[0].status='PENDING-APPROVAL';
    await signIn(screen.role); await open(page,screen.route);
    const trigger=page.getByRole('button',{name:'View course campuses'});
    await trigger.click();
    const popup=page.locator('.p-popover:visible');
    await expect(popup.getByText('22 Second Campus',{exact:true})).toBeVisible();
    await expect(popup.getByText('EX-001',{exact:true})).toBeVisible();
    const table=popup.locator('.p-datatable-table-container');
    const labels=popup.locator('tbody .tv-cell-label');
    if(info.project.name==='desktop') await expect(labels.first()).toBeHidden();
    else await expect(labels.first()).toBeVisible();
    const sizes=await table.evaluate(el=>({scroll:el.scrollWidth,client:el.clientWidth}));
    expect(sizes.scroll,'Campus table must not require horizontal scrolling').toBeLessThanOrEqual(sizes.client+1);
    const bounds=await popup.evaluate(el=>({left:el.getBoundingClientRect().left,right:el.getBoundingClientRect().right,width:innerWidth}));
    expect(bounds.left).toBeGreaterThanOrEqual(-1);
    expect(bounds.right).toBeLessThanOrEqual(bounds.width+1);
    await expect(popup.locator('tbody tr')).toHaveCount(2);
    await expect(popup.locator('tbody tr').first().locator('td[data-tv-label="City"] .tv-cell-value')).toHaveText('Test City');
    await expect(popup.locator('tbody tr').first().locator('td[data-tv-label="Province"] .tv-cell-value')).toHaveText('Test Province');
    await popup.getByRole('columnheader',{name:/Address Line 1/}).click();
    await expect(popup.locator('tbody tr').first().locator('td[data-tv-label="Address Line 1"] .tv-cell-value')).toHaveText('10 Test Road');
    await expect(popup.getByRole('heading',{name:'Course campuses',exact:true})).toBeVisible();
    await screenshot(page,'course-campuses-'+screen.name.replaceAll(' ','-'),info);
    await popup.getByRole('button',{name:'Close course campuses'}).click();
    await expect(popup).toHaveCount(0);
  });
}
