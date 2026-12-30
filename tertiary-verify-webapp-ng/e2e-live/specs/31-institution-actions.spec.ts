import { largeUploadPng } from '../../e2e/fixtures/large-upload';
import { test, expect, open, select, confirm, db, sql, screenshot, loginApi, getApi, postApi } from '../fixtures/test';
import {refreshInstitutionRow, verifyInstitutionRemoved} from '../../e2e/fixtures/institution-directory';
import { APIRequestContext, Page } from '@playwright/test';

const prefix='/api/tertiary_verify/';
const row=(page:Page,name:string)=>page.locator('p-table tbody tr').filter({hasText:name});
const dialog=(page:Page)=>page.locator('.p-confirmdialog:visible').last();
async function fixture(request:APIRequestContext, admin:any, suffix:string) {
  const accreditation='E2E-CAMPUS-'+suffix;
  const name='E2E Campus '+suffix;
  const res=await postApi(request,'register_institution',admin.token,{
    creatorUserID:admin.id,institutionName:name,contactNumber:'0110000000',
    alternativeContactNumber:'0710000000',email:'campus-'+suffix+'@example.invalid',
    institutionType:'Test College',accreditationNumber:accreditation
  });
  expect(res.status()).toBe(200);
  await expect.poll(()=>db('SELECT COUNT(*) FROM institution WHERE accreditation_number='+sql(accreditation)),{timeout:30_000}).toBe('1');
  const id=Number(db('SELECT id FROM institution WHERE accreditation_number='+sql(accreditation)));
  await expect.poll(()=>db('SELECT COUNT(*) FROM task WHERE class_id='+id+' AND completed=0'),{timeout:30_000}).toBe('1');
  const uuid=db('SELECT uuid FROM institution WHERE id='+id);
  return {id,uuid,name,accreditation};
}
async function openStep(page:Page,part:string,uuid:string) {
  await open(page,'pages/manage-institution/'+part+'?uuid='+encodeURIComponent(uuid));
}
async function addCampus(page:Page,name:string) {
  await page.locator('input#addLine1').fill(name);
  await page.locator('input#addLine2').fill('Campus suburb');
  await select(page,'#province','Test Province'); await select(page,'#city','Test City');
  await page.locator('input#postalCode').fill('1234');
  await page.getByRole('button',{name:'Save',exact:true}).click();
  await expect(row(page,name)).toBeVisible();
}
test('real UI campus edits, multi-campus course assignment, relationship guard and removals',async({page,request,signIn},info)=>{
  test.setTimeout(150_000);
  const admin=await loginApi(request,'admin');
  const own=await fixture(request,admin,info.project.name);
  const foreign=await fixture(request,admin,info.project.name+'-foreign');
  const other=await postApi(request,'save_institution_address',admin.token,{
    institutionId:foreign.id,addressLine1:'Foreign campus',addressLine2:'Foreign suburb',city:'Test City',province:'Test Province',code:'1234'
  });
  expect(other.status()).toBe(200);
  const foreignId=Number(db('SELECT id FROM address WHERE institution_id='+foreign.id));
  const reassign=await postApi(request,'save_institution_address',admin.token,{
    id:foreignId,institutionId:own.id,addressLine1:'Unauthorized transfer',addressLine2:'Other',city:'Test City',province:'Test Province',code:'1234'
  });
  expect(reassign.status()).toBe(400);
  expect(db('SELECT institution_id FROM address WHERE id='+foreignId)).toBe(String(foreign.id));

  await signIn('admin');
  await openStep(page,'address-details',own.uuid);
  await addCampus(page,'10 Main Campus');
  await addCampus(page,'22 Other Campus');
  await expect.poll(()=>db('SELECT COUNT(*) FROM address WHERE institution_id='+own.id)).toBe('2');
  const main=Number(db('SELECT id FROM address WHERE institution_id='+own.id+" AND address_line_1='10 Main Campus'"));
  const second=Number(db('SELECT id FROM address WHERE institution_id='+own.id+" AND address_line_1='22 Other Campus'"));

  await row(page,'10 Main Campus').getByRole('button',{name:'Edit address'}).click();
  await expect(page.locator('input#addLine1')).toHaveValue('10 Main Campus');
  await expect(page.locator('input#postalCode')).toHaveValue('1234');
  await page.locator('input#addLine1').fill('Discarded campus name');
  await page.getByRole('button',{name:'Discard'}).click();await confirm(page);
  await expect(row(page,'10 Main Campus')).toBeVisible();
  expect(db('SELECT address_line_1 FROM address WHERE id='+main)).toBe('10 Main Campus');
  await row(page,'10 Main Campus').getByRole('button',{name:'Edit address'}).click();
  await page.locator('input#addLine1').fill('10 Updated Campus');
  await page.getByRole('button',{name:'Save',exact:true}).click();
  await expect(row(page,'10 Updated Campus')).toBeVisible();
  expect(db('SELECT address_line_1 FROM address WHERE id='+main)).toBe('10 Updated Campus');
  expect(db('SELECT COUNT(*) FROM address WHERE institution_id='+own.id)).toBe('2');

  const courseId=Number(db("SELECT id FROM course WHERE description='Test Computing' AND deleted=0"));
  const invalid=await postApi(request,'save_institution_course',admin.token,{institutionId:own.id,courseId,addressIdList:[main,foreignId]});
  expect(invalid.status()).toBe(400);
  expect(db('SELECT COUNT(*) FROM institution_course WHERE institution_id='+own.id)).toBe('0');

  await page.locator('button[label="Next Page"]').click();
  await page.locator('#courseList input').fill('Test Computing');
  await page.locator('.p-autocomplete-overlay').getByText('Test Computing',{exact:true}).click();
  await row(page,'10 Updated Campus').getByRole('checkbox').check();
  await row(page,'22 Other Campus').getByRole('checkbox').check();
  await page.getByRole('button',{name:'Save',exact:true}).click();
  await expect(page.getByText('Course successfully added')).toBeVisible();
  const institutionCourse=Number(db('SELECT id FROM institution_course WHERE institution_id='+own.id));
  expect(institutionCourse).toBeGreaterThan(0);
  expect(db('SELECT COUNT(*) FROM inst_course_address WHERE institution_course_id='+institutionCourse+' AND address_id IN ('+main+','+second+')')).toBe('2');
  const courseRow=row(page,'Test Computing');
  await courseRow.locator('button:has(.pi-map-marker)').click();
  const popup=page.locator('.p-popover:visible');
  await expect(popup.getByText('22 Other Campus',{exact:true})).toBeVisible();
  await expect(popup.getByRole('heading',{name:'Course campuses'})).toBeVisible();
  const dimensions=await popup.locator('.p-datatable-table-container').evaluate(el=>({scroll:el.scrollWidth,client:el.clientWidth}));
  expect(dimensions.scroll).toBeLessThanOrEqual(dimensions.client+1);
  if(info.project.name==='desktop') await expect(popup.locator('tbody .tv-cell-label').first()).toBeHidden();
  else await expect(popup.locator('tbody .tv-cell-label').first()).toBeVisible();
  await screenshot(page,'linked-campuses',info);
  await page.keyboard.press('Escape');

  await openStep(page,'address-details',own.uuid);
  await row(page,'22 Other Campus').getByRole('button',{name:'Delete address'}).click();
  await confirm(page);
  await expect(page.getByText('Address is in use and cannot be deleted.')).toBeVisible();
  expect(db('SELECT COUNT(*) FROM address WHERE id='+second)).toBe('1');
  expect(db('SELECT COUNT(*) FROM inst_course_address WHERE institution_course_id='+institutionCourse)).toBe('2');

  await openStep(page,'courses-details',own.uuid);
  await courseRow.getByRole('button',{name:'Delete institution course'}).click();
  await dialog(page).getByRole('button',{name:'No'}).click();
  expect(db('SELECT COUNT(*) FROM institution_course WHERE id='+institutionCourse)).toBe('1');
  await courseRow.getByRole('button',{name:'Delete institution course'}).click(); await confirm(page);
  await expect(courseRow).toHaveCount(0);
  expect(db('SELECT COUNT(*) FROM institution_course WHERE id='+institutionCourse)).toBe('0');
  expect(db('SELECT COUNT(*) FROM inst_course_address WHERE institution_course_id='+institutionCourse)).toBe('0');
  expect(db('SELECT COUNT(*) FROM course WHERE id='+courseId)).toBe('1');

  await openStep(page,'address-details',own.uuid);
  await row(page,'22 Other Campus').getByRole('button',{name:'Delete address'}).click();
  await dialog(page).getByRole('button',{name:'No'}).click();
  await expect(row(page,'22 Other Campus')).toBeVisible();
  await row(page,'22 Other Campus').getByRole('button',{name:'Delete address'}).click();await confirm(page);
  await expect(row(page,'22 Other Campus')).toHaveCount(0);
  expect(db('SELECT COUNT(*) FROM address WHERE id='+second)).toBe('0');
  expect(db('SELECT COUNT(*) FROM address WHERE institution_id='+own.id)).toBe('1');
});

test('real institution delete UI cancels safely then persists soft deletion',async({page,request,signIn},info)=>{
  const admin=await loginApi(request,'admin');
  const created=await fixture(request,admin,info.project.name+'-delete');
  await signIn('admin');await open(page,'pages/institution-registration');
  const result=await refreshInstitutionRow(page,created.name,created.accreditation);
  await result.locator('button:has(.pi-trash)').click();
  await dialog(page).getByRole('button',{name:'No'}).click();
  expect(db('SELECT COUNT(*) FROM institution WHERE id='+created.id+' AND deleted=0')).toBe('1');
  await result.locator('button:has(.pi-trash)').click();
  const deletion=page.waitForResponse(r=>r.url().endsWith('/delete_institution/'+created.id)&&r.request().method()==='DELETE');
  await confirm(page);
  expect((await deletion).status()).toBe(200);
  await expect.poll(()=>db('SELECT COUNT(*) FROM institution WHERE id='+created.id+' AND deleted=1')).toBe('1');
  await verifyInstitutionRemoved(page,created.accreditation);
});

test('institution image upload persists actual normalized bytes after reload',async({page,request,signIn},info)=>{
  const admin=await loginApi(request,'admin');
  const inst=await fixture(request,admin,info.project.name+'-image');
  await signIn('admin');await openStep(page,'institution-details',inst.uuid);
  await expect(page.locator('#institutionName')).toHaveValue(inst.name);
  const png=await largeUploadPng(page);
  expect(png.length).toBeGreaterThan(1024*1024);
  const response=page.waitForResponse(r=>r.url().endsWith('/update_institution_image')&&r.request().method()==='POST');
  await page.locator('#fileInput').setInputFiles({name:'campus.png',mimeType:'image/png',buffer:png});
  const uploaded=await response;
  expect(uploaded.status()).toBe(200);
  expect(uploaded.request().postDataJSON().contentType).toBe('image/jpeg');
  expect(Buffer.byteLength(uploaded.request().postData()!)).toBeLessThan(300*1024);
  await expect(page.getByAltText('Institution image')).toHaveAttribute('src',/^data:image\/jpeg;base64,/);
  await page.reload();
  await expect(page.getByAltText('Institution image')).toHaveAttribute('src',/^data:image\/jpeg;base64,/);
  const photo=await page.getByAltText('Institution image').evaluate(el=>{const r=el.getBoundingClientRect(),style=getComputedStyle(el);return {width:r.width,height:r.height,radius:parseFloat(style.borderTopLeftRadius),fit:style.objectFit};});
  expect(Math.abs(photo.width-photo.height)).toBeLessThanOrEqual(1);
  expect(photo.radius).toBeGreaterThanOrEqual(8);
  expect(photo.radius).toBeLessThan(photo.width/2);
  expect(photo.fit).toBe('contain');
  const details=await getApi(request,'find_institution_by_uuid/'+inst.uuid,admin.token);
  expect(details.image).toMatch(/^data:image\/jpeg;base64,/);
  const imageRef=db('SELECT image FROM institution WHERE id='+inst.id);
  expect(imageRef).toMatch(/^institution-image:[0-9]+$/);
  const imageId=Number(imageRef.split(':')[1]);
  expect(db('SELECT COUNT(*) FROM image_model WHERE id='+imageId+" AND type='image/jpeg'")).toBe('1');
  const publicImage=prefix+'institution_image/'+inst.id;
  expect((await request.get(publicImage)).status()).toBe(404);
  // Complete and approve the synthetic institution; only then can visitors see its image.
  const savedAddress=await postApi(request,'save_institution_address',admin.token,{
    institutionId:inst.id,addressLine1:'Image campus',addressLine2:'Test suburb',city:'Test City',province:'Test Province',code:'1234'
  });
  expect(savedAddress.status()).toBe(200);
  const addressId=Number(db('SELECT id FROM address WHERE institution_id='+inst.id));
  const courseId=Number(db("SELECT id FROM course WHERE description='Test Computing' AND deleted=0"));
  expect((await postApi(request,'save_institution_course',admin.token,{institutionId:inst.id,courseId,addressIdList:[addressId]})).status()).toBe(200);
  expect((await postApi(request,'confirm_institution_details',admin.token,{institutionId:inst.id,userId:admin.id})).status()).toBe(200);
  const supervisor=await loginApi(request,'supervisor');
  expect((await postApi(request,'approve_institution',supervisor.token,{institutionId:inst.id,userId:supervisor.id})).status()).toBe(200);
  const imageResponse=await request.get(publicImage);
  expect(imageResponse.status()).toBe(200);
  expect(imageResponse.headers()['content-type']).toContain('image/jpeg');
  await open(page,'pages/institution-registration');
  await page.getByPlaceholder('Search Keyword').fill(inst.name);
  const thumbnail=page.getByAltText(inst.name+' image',{exact:true});
  await expect(thumbnail).toBeVisible();
  const directoryShape=await thumbnail.evaluate(el=>{const r=el.getBoundingClientRect(),style=getComputedStyle(el);return {width:r.width,height:r.height,radius:parseFloat(style.borderRadius),fit:style.objectFit};});
  expect(Math.abs(directoryShape.width-directoryShape.height)).toBeLessThanOrEqual(1);
  expect(directoryShape.radius).toBeGreaterThanOrEqual(6);
  expect(directoryShape.radius).toBeLessThan(directoryShape.width/2);
  expect(directoryShape.fit).toBe('contain');
  await screenshot(page,'live-rounded-institution-directory-image',info);
});
