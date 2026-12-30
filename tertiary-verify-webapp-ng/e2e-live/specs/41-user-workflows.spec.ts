import { largeUploadPng } from '../../e2e/fixtures/large-upload';
import { test, expect, open, db, sql, email, loginApi, postApi, getApi, screenshot } from '../fixtures/test';

const pixel=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEUlEQVR4nGP4z8DA8B+MgBgAHfAD/dPQfSYAAAAASUVORK5CYII=','base64');

test('administrator edits existing user, preserves untouched fields, rejects duplicate and invalid data',async({page,request,signIn},info)=>{
  const address=email('role-'+info.project.name);
  const id=Number(db('SELECT id FROM users WHERE email='+sql(address)));
  expect(id).toBeGreaterThan(0);
  const admin=await loginApi(request,'admin');
  const before=await getApi(request,'user/find_user_details_by_id/'+id,admin.token);
  const beforeDb=db("SELECT surname, email, rsa_id, cell_number, title_id, gender_id, password FROM users WHERE id="+id);
  await signIn('admin');await open(page,'pages/users');
  const search=page.getByPlaceholder('Search Keyword');
  await search.fill(address);
  const row=page.locator('p-table tbody tr').filter({hasText:before.surname});
  await expect(row).toBeVisible();
  const edit=row.getByRole('button',{name:'Edit user'});
  await edit.click();
  const form=page.locator('#mainForm');
  const submit=form.getByRole('button',{name:'Submit'});
  const name=form.getByLabel('First name');
  await expect(name).toHaveValue(before.name);
  await expect(form.getByLabel('Surname')).toHaveValue(before.surname);
  await expect(form.getByLabel('ID Number')).toHaveValue(before.rsaId);
  await expect(form.getByLabel('Email',{exact:true})).toHaveValue(address);
  await expect(form.getByLabel('Cell Number')).toHaveValue(before.cellNumber);
  await expect(form.locator('#title').getByRole('combobox')).toHaveText(before.titles.find((r:any)=>r.selected).option);
  await expect(form.locator('#gender').getByRole('combobox')).toHaveText(before.genders.find((r:any)=>r.selected).option);
  await expect(submit).toBeEnabled();
  await name.fill('Discarded draft');
  await form.getByRole('button',{name:'Cancel',exact:true}).click();
  await expect(name).toHaveValue('');
  await edit.click();
  await expect(name).toHaveValue(before.name);
  await name.fill('Edited '+info.project.name);
  await form.getByLabel('Cell Number').fill('123');
  await expect(submit).toBeDisabled();
  await form.getByLabel('Cell Number').fill(before.cellNumber);
  await form.getByLabel('Email',{exact:true}).fill(email('worker'));
  await expect(form.getByText('This email address is already registered.')).toBeVisible();
  await expect(submit).toBeDisabled();
  await form.getByLabel('Email',{exact:true}).fill(address);
  await expect(submit).toBeEnabled();
  const updated=page.waitForResponse(r=>r.url().endsWith('/user/register_user') && r.request().method()==='POST');
  await submit.click();
  expect((await updated).status()).toBe(200);
  await expect(row).toContainText('Edited '+info.project.name);
  expect(db('SELECT name FROM users WHERE id='+id)).toBe('Edited '+info.project.name);
  expect(db("SELECT surname, email, rsa_id, cell_number, title_id, gender_id, password FROM users WHERE id="+id)).toBe(beforeDb);
  const original={id,name:before.name,surname:before.surname,email:address,cellNumber:before.cellNumber,
    idNumber:before.rsaId,title:before.titles.find((r:any)=>r.selected),gender:before.genders.find((r:any)=>r.selected)};
  // Duplicate, invalid IDs and missing referenced lookup values must be rejected by the backend too.
  const worker=await loginApi(request,'worker');
  const workerDetails=await getApi(request,'user/find_user_details_by_id/'+worker.id,worker.token);
  for(const invalid of [
    {...original,email:email('worker')},
    {...original,idNumber:workerDetails.rsaId},
    {...original,idNumber:'123'},
    {...original,title:{id:999999}},
    {...original,cellNumber:'123'},
    {...original,id:999999},
  ]){
    expect((await postApi(request,'user/register_user',admin.token,invalid)).status()).toBe(400);
  }
  expect(db('SELECT name FROM users WHERE id='+id)).toBe('Edited '+info.project.name);
  expect(db("SELECT surname, email, rsa_id, cell_number, title_id, gender_id, password FROM users WHERE id="+id)).toBe(beforeDb);
  await screenshot(page,'user-admin-edit',info);
});

test('profile image validates actual uploads and persists normalized DB bytes on fresh login',async({page,request,signIn},info)=>{
  const alias='role-'+info.project.name;
  const session=await loginApi(request,alias);
  const initial=await getApi(request,'user/find_user_details_by_id/'+session.id,session.token);
  await signIn(alias);await open(page,'pages/profile');
  const file=page.locator('#profileImageInput');
  await file.setInputFiles({name:'invalid.txt',mimeType:'text/plain',buffer:Buffer.from('not an image')});
  await expect(page.getByText('Choose a JPEG, PNG, or GIF image.')).toBeVisible();
  await file.setInputFiles({name:'too-large.png',mimeType:'image/png',buffer:Buffer.alloc(5*1024*1024+1)});
  await expect(page.getByText('Profile images must be 5 MB or smaller.')).toBeVisible();
  const wrongImage=await postApi(request,'user/update_profile_image',session.token,
      {image:Buffer.from('not an image').toString('base64'),contentType:'image/png'});
  expect(wrongImage.status()).toBe(400);
  const truncated=await request.post('/api/tertiary_verify/user/update_profile_image',{
    headers:{Authorization:'Bearer '+session.token,'Content-Type':'application/json'},data:'{"image":"truncated'
  });
  expect(truncated.status()).toBe(400);
  expect(await truncated.json()).toMatchObject({success:false,message:'The image upload was incomplete or invalid. Please try again.'});
  const oversized=await postApi(request,'user/update_profile_image',session.token,
      {image:Buffer.alloc(5*1024*1024+1).toString('base64'),contentType:'image/png'});
  expect(oversized.status()).toBe(400);
  expect((await getApi(request,'user/find_user_details_by_id/'+session.id,session.token)).imageUrl).toBe(initial.imageUrl);
  const large=await largeUploadPng(page);
  expect(large.length).toBeGreaterThan(1024*1024);
  expect(large.length).toBeLessThan(5*1024*1024);
  const response=page.waitForResponse(r=>r.url().endsWith('/user/update_profile_image')&&r.request().method()==='POST');
  await file.setInputFiles({name:'large.png',mimeType:'image/png',buffer:large});
  const uploaded=await response;
  expect(uploaded.status()).toBe(200);
  expect(uploaded.request().postDataJSON().contentType).toBe('image/jpeg');
  expect(Buffer.byteLength(uploaded.request().postData()!)).toBeLessThan(300*1024);
  const payload=await uploaded.json();
  expect(payload.data).toMatch(/^data:image\/jpeg;base64,/);
  const avatar=page.getByRole('img',{name:'Profile image'});
  await expect(avatar).toHaveAttribute('src',payload.data);
  await expect.poll(()=>avatar.evaluate((img:HTMLImageElement)=>img.complete&&img.naturalWidth>0)).toBe(true);
  const imageRef=db('SELECT image FROM users WHERE id='+session.id);
  expect(imageRef).toMatch(/^profile-image:\d+$/);
  const imageId=Number(imageRef.split(':')[1]);
  expect(db("SELECT COUNT(*) FROM image_model WHERE id="+imageId+" AND type='image/jpeg' AND OCTET_LENGTH(pic)>0")).toBe('1');
  await page.locator('.logout-btn').click();
  await expect(page.getByRole('button',{name:'SIGN IN'})).toBeVisible();
  await signIn(alias);await open(page,'pages/profile');
  await expect(page.getByRole('img',{name:'Profile image'})).toHaveAttribute('src',payload.data);
  await expect.poll(()=>page.getByRole('img',{name:'Profile image'}).evaluate((img:HTMLImageElement)=>img.complete&&img.naturalWidth>0)).toBe(true);
  // The legacy metadata endpoint cannot bind another user's image or forge an internal reference.
  const admin=await loginApi(request,'admin');
  const adminBefore=(await getApi(request,'user/find_user_details_by_id/'+admin.id,admin.token)).imageUrl;
  expect((await postApi(request,'update_image',session.token,
      {imageType:'USER_PROFILE_IMAGE',id:admin.id,imageName:'forbidden.png'})).status()).toBe(403);
  expect((await postApi(request,'update_image',session.token,
      {imageType:'USER_PROFILE_IMAGE',id:session.id,imageName:'profile-image:'+imageId})).status()).toBe(400);
  expect((await getApi(request,'user/find_user_details_by_id/'+admin.id,admin.token)).imageUrl).toBe(adminBefore);
  const institutionId=Number(db("SELECT id FROM institution WHERE uuid='e2e-seed-college'"));
  expect((await postApi(request,'update_image',session.token,
      {imageType:'INSTITUTION_IMAGE',id:institutionId,imageName:'forbidden.png'})).status()).toBe(403);
  expect((await postApi(request,'update_institution_image',session.token,
      {institutionId,image:pixel.toString('base64'),contentType:'image/png'})).status()).toBe(403);
  await screenshot(page,'profile-image-persisted',info);
});
