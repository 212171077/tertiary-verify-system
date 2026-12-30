import { largeUploadPng } from '../fixtures/large-upload';
import { setRole } from '../fixtures/role-select';
import { test, expect, open, screenshot } from '../fixtures/test';
import { Role } from '../fixtures/data';

test('user list, filtering, and role editor', async ({page, signIn, api}, info) => {
  await signIn();
  await open(page,'pages/users');
  await expect(page.getByRole('heading',{name:'User Management'})).toBeVisible();
  const editorHeading=page.getByRole('heading',{name:'Add user',exact:true});
  await expect(editorHeading).toBeVisible();
  await expect(editorHeading.locator('..').getByRole('heading')).toHaveCount(1);
  const row = page.locator('p-table tbody tr').filter({hasText:'Sample'});
  await expect(row).toBeVisible();
  await page.getByPlaceholder('Search Keyword').fill('not-a-user');
  await expect(row).toHaveCount(0);
  await page.getByPlaceholder('Search Keyword').clear();
  await row.locator('button:has(.pi-search-plus)').click();
  const dialog = page.getByRole('dialog');
  await expect(dialog).toBeVisible();
  await expect(dialog.locator('.p-panel-header')).toHaveCount(0);
  await expect(dialog.locator('p-multiselect').getByText('General user',{exact:true})).toBeVisible();
  await setRole(page,dialog,'Investigator',true);
  await screenshot(page,'user-roles',info);
  await dialog.getByRole('button',{name:'Save'}).click();
  await expect.poll(() => api.calls.find(c=>c.endpoint==='user/update_user_roles')?.body.roleIds).toEqual([2,3]);
});
test('profile edit validation and persisted name', async ({page,signIn,api},info) => {
  await signIn('USER');
  await open(page,'pages/profile');
  await expect(page.getByRole('heading',{name:'My Profile'})).toBeVisible();
  await page.locator('button[ptooltip="Edit profile details"]').click();
  const dialog=page.getByRole('dialog');
  const save=dialog.getByRole('button',{name:'Save',exact:true});
  await expect(dialog.locator('#profileName')).toHaveValue('Test');
  await expect(dialog.locator('#profileSurname')).toHaveValue('USER');
  await expect(dialog.locator('#profileCellNumber')).toHaveValue('0710000000');
  await expect(dialog.locator('#profileTitle').getByRole('combobox')).toHaveText('Test Title');
  await expect(dialog.locator('#profileGender').getByRole('combobox')).toHaveText('Test Gender');
  await expect(save).toBeEnabled();
  await dialog.locator('#profileName').fill('Discarded');
  await dialog.locator('#profileEmail').fill('invalid');
  await expect(save).toBeDisabled();
  await dialog.getByRole('button',{name:'Cancel',exact:true}).click();
  await expect(dialog).toBeHidden();
  await page.locator('button[ptooltip="Edit profile details"]').click();
  await expect(dialog.locator('#profileName')).toHaveValue('Test');
  await expect(dialog.locator('#profileEmail')).toHaveValue('tester1@example.invalid');
  await expect(save).toBeEnabled();
  await dialog.locator('#profileName').fill('Updated');
  // Restoring the original email must enable saving; repeating the transition
  // catches a second model overwriting the current reactive-control value.
  for (const valid of ['tester1@example.invalid','test-update@example.invalid']) {
    await dialog.locator('#profileEmail').fill('invalid');
    await expect(save).toBeDisabled();
    await dialog.locator('#profileEmail').fill(valid);
    await expect(save).toBeEnabled();
  }
  await save.click();
  await expect(page.getByText(/Your user details have been successfully updated/)).toBeVisible();
  expect(api.calls.filter(c=>c.endpoint==='user/update_user_details').map(c=>c.body)).toEqual([expect.objectContaining({name:'Updated',surname:'USER',email:'test-update@example.invalid',cellNumber:'0710000000',title:expect.objectContaining({id:1,option:'Test Title'}),gender:expect.objectContaining({id:1,option:'Test Gender'})})]);
  await screenshot(page,'profile-updated',info);
});
test('password change checks confirmation and replaces the personal details notification', async ({page,signIn,api},info) => {
  await signIn('USER');
  await open(page,'pages/profile');
  await page.locator('button[ptooltip="Edit profile details"]').click();
  const profile=page.getByRole('dialog',{name:'Update personal details'});
  await profile.locator('#profileName').fill('Updated Profile');
  await profile.getByRole('button',{name:'Save',exact:true}).click();
  const profileToast=page.getByText(/Your user details have been successfully updated/);
  await expect(profileToast).toBeVisible();
  await expect(profile).toBeHidden();
  await page.locator('button[ptooltip="Update password"]').click();
  const dialog=page.getByRole('dialog',{name:'Update password'});
  await expect(dialog).toBeVisible();
  await dialog.locator('#oldPassword').fill('TestPassword123!');
  await dialog.locator('#newPassword').fill('UpdatedPassword123@');
  await dialog.locator('#confirmPassword').fill('Mismatch123!');
  const save=dialog.getByRole('button',{name:'Save password'});
  await expect(save).toBeDisabled();
  await dialog.locator('#confirmPassword').fill('UpdatedPassword123@');
  await expect(save).toBeEnabled();
  await expect(dialog.locator('#oldPassword')).toHaveValue('TestPassword123!');
  await expect(dialog.locator('#newPassword')).toHaveValue('UpdatedPassword123@');
  await expect(dialog.locator('#confirmPassword')).toHaveValue('UpdatedPassword123@');
  await save.click();
  await expect(page.getByText(/Your password has been successfully updated/)).toBeVisible();
  await expect(page.locator('.p-toast-message')).toHaveCount(1,{timeout:500});
  await expect(profileToast).toHaveCount(0);
  await expect(dialog).toBeHidden();
  await screenshot(page,'single-profile-password-notification',info);
  expect(api.calls.filter(c=>c.endpoint==='user/update_password').map(c=>c.body)).toEqual([{userId:1,oldPassword:'TestPassword123!',newPassword:'UpdatedPassword123@',confirmPassword:'UpdatedPassword123@'}]);
});
for (const role of ['USER','INV','SPVS','ADMIN'] as Role[]) {
  test(role+' sees appropriate navigation',async({page,signIn},info)=>{
    await signIn(role);
    if (info.project.name==='mobile') await page.locator('.layout-menu-button').click();
    const menu=page.locator('.layout-menu');
    await expect(menu.locator('a').filter({hasText:'Dashboard'})).toBeVisible();
    await expect(menu.locator('.layout-menuitem-root-text').filter({hasText:'Configurations'})).toHaveCount(role==='ADMIN'?1:0);
    await expect(menu.locator('a[href="#/pages/my-reported-institutions"]')).toHaveCount(role==='INV'?1:0);
    await expect(menu.locator('a[href="#/pages/pending-institutions"]')).toHaveCount(role==='SPVS'?1:0);
  });
}
test('restricted user receives access-denied screen from denied API',async({page,signIn})=>{
  await signIn('USER');
  await open(page,'pages/users');
  await expect(page).toHaveURL(/access/);
});

test('profile image rejects unsupported types and accepts a PNG',async({page,signIn,api})=>{
  await signIn('USER');
  await open(page,'pages/profile');
  const input=page.locator('#profileImageInput');
  await input.setInputFiles({name:'bad.txt',mimeType:'text/plain',buffer:Buffer.from('test')});
  await expect(page.getByText('Choose a JPEG, PNG, or GIF image.')).toBeVisible();
  expect(api.calls.some(c=>c.endpoint==='user/update_profile_image')).toBe(false);
  await input.setInputFiles({name:'pixel.png',mimeType:'image/png',buffer:Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+RzEAAAAAASUVORK5CYII=','base64')});
  await expect(page.getByText('Your profile image has been updated.')).toBeVisible();
  expect(api.calls.find(c=>c.endpoint==='user/update_profile_image')?.body.contentType).toBe('image/png');
  const avatar=page.getByAltText('Profile image');
  await expect(avatar).toHaveCSS('border-radius','50%');
  const box=await avatar.boundingBox();
  expect(box!.width).toBeGreaterThanOrEqual(75);
  expect(Math.abs(box!.width-box!.height)).toBeLessThanOrEqual(1);
  const camera=await page.locator('.profile-image-upload').boundingBox();
  expect(camera!.width).toBeGreaterThanOrEqual(36);
});

test('large profile image is resized before transport and interrupted JSON is retryable',async({page,signIn,api})=>{
  await signIn('USER');
  await open(page,'pages/profile');
  const input=page.locator('#profileImageInput');
  const avatar=page.getByAltText('Profile image');
  const original=await avatar.getAttribute('src');
  const large=await largeUploadPng(page);
  expect(large.length).toBeGreaterThan(1024*1024);
  expect(large.length).toBeLessThan(5*1024*1024);
  api.errors.set('user/update_profile_image',{status:400,body:{message:'JSON conversion problem: Unexpected end-of-input in VALUE_STRING'}});
  await input.setInputFiles({name:'large.png',mimeType:'image/png',buffer:large});
  await expect(page.getByText('The image upload was incomplete. Please try again.')).toBeVisible();
  await expect(avatar).toHaveAttribute('src',original!);
  await expect(input).toBeEnabled();
  api.errors.set('user/update_profile_image',{status:413,body:{message:'Request Entity Too Large'}});
  await input.setInputFiles({name:'large.png',mimeType:'image/png',buffer:large});
  await expect(page.getByText('The image upload is too large for the server. Please try a smaller image.')).toBeVisible();
  await expect(input).toBeEnabled();
  api.errors.delete('user/update_profile_image');
  await input.setInputFiles({name:'large.png',mimeType:'image/png',buffer:large});
  await expect(page.getByText('Your profile image has been updated.')).toBeVisible();
  const uploads=api.calls.filter(c=>c.endpoint==='user/update_profile_image');
  expect(uploads).toHaveLength(3);
  for(const upload of uploads){
    expect(upload.body.contentType).toBe('image/jpeg');
    expect(Buffer.byteLength(JSON.stringify(upload.body))).toBeLessThan(300*1024);
  }
  await expect(avatar).toHaveAttribute('src',/^data:image\/jpeg;base64,/);
  await expect.poll(()=>avatar.evaluate((img:HTMLImageElement)=>[img.naturalWidth,img.naturalHeight])).toEqual([512,384]);
});

test('administrator creates a user and confirms removal',async({page,signIn,api})=>{
  await signIn();
  await open(page,'pages/users');
  const form=page.locator('#mainForm');
  const fields=form.locator('input[pinputtext]:not(.p-select-filter)');
  const submit=form.getByRole('button',{name:'Submit'});
  await expect(submit).toBeDisabled();
  await fields.nth(0).fill('Automation');
  await fields.nth(1).fill('Tester');
  await page.locator('#title').getByRole('combobox').click();
  await page.getByRole('option',{name:'Test Title'}).click();
  await page.locator('#gender').getByRole('combobox').click();
  await page.getByRole('option',{name:'Test Gender'}).click();
  // Synthetic ID, generated with Luhn check digit from non-real fixture digits.
  const prefix='000101000000';
  const sum=Array.from(prefix).reverse().reduce((s,d,i)=>{const n=Number(d)*(i%2===0?2:1);return s+(n>9?n-9:n);},0);
  const id=prefix+((10-sum%10)%10);
  await fields.nth(2).fill('123');
  await fields.nth(3).fill('0710000000');
  await form.locator('#email').fill('automation@example.invalid');
  await expect(submit).toBeDisabled();
  await fields.nth(2).fill(id);
  await submit.click();
  const row=page.locator('p-table tbody tr').filter({hasText:'Automation'});
  await expect(row).toBeVisible();
  expect(api.calls.find(c=>c.endpoint==='user/register_user')?.body).toMatchObject({name:'Automation',surname:'Tester',email:'automation@example.invalid'});
  await row.locator('button:has(.pi-trash)').click();
  await page.locator('.p-confirmpopup:visible').last().getByRole('button',{name:'Yes'}).click();
  await expect(row).toHaveCount(0);
});
