import { test, expect, open, db, sql, mailCount, email, password, loginApi, postApi, getApi, screenshot } from '../fixtures/test';

test('administrator creates user, verifies role and welcome email, cancels and confirms UI deletion',async({page,request,signIn},info)=>{
  const address='e2e-created-'+info.project.name+'@example.invalid';
  const suffix=info.project.name==='desktop'?'100':'200';
  const prefix='900101000'+suffix; // fabricated digits, never real customer data
  const sum=Array.from(prefix).reverse().reduce((s,d,i)=>{const n=Number(d)*(i%2===0?2:1);return s+(n>9?n-9:n);},0);
  const rsaId=prefix+((10-sum%10)%10);
  await signIn('admin');await open(page,'pages/users');
  const form=page.locator('#mainForm');
  const fields=form.locator('input[pinputtext]:not(.p-select-filter)');
  const submit=form.getByRole('button',{name:'Submit'});
  await expect(submit).toBeDisabled();
  await fields.nth(0).fill('Synthetic');
  await fields.nth(1).fill('Created '+info.project.name);
  await page.locator('#title').getByRole('combobox').click();await page.getByRole('option',{name:'Test Title',exact:true}).click();
  await page.locator('#gender').getByRole('combobox').click();await page.getByRole('option',{name:'Female',exact:true}).click();
  await fields.nth(2).fill('123');await fields.nth(3).fill('0710000000');
  await form.locator('#email').fill(address);
  await expect(submit).toBeDisabled();
  await fields.nth(2).fill(rsaId);
  await submit.click();
  await expect.poll(()=>db('SELECT COUNT(*) FROM users WHERE email='+sql(address)+' AND deleted=0')).toBe('1');
  const id=Number(db('SELECT id FROM users WHERE email='+sql(address)));
  expect(db('SELECT COUNT(*) FROM user_roles ur JOIN roles r ON r.id=ur.role_id WHERE ur.user_id='+id+" AND r.name='ROLE_USER'")).toBe('1');
  await expect.poll(()=>mailCount(address,'Tertiary Verify Account Created'),{timeout:30_000}).toBeGreaterThan(0);
  await page.getByPlaceholder('Search Keyword').fill(address);
  const row=page.locator('p-table tbody tr').filter({hasText:'Created '+info.project.name});
  await expect(row).toBeVisible();
  await row.getByRole('button',{name:'Delete user'}).click();
  const popup=page.locator('.p-confirmpopup:visible');
  await expect(popup).toHaveCount(1);
  await popup.getByRole('button',{name:'No',exact:true}).click();
  await expect(row).toBeVisible();
  expect(db('SELECT COUNT(*) FROM users WHERE id='+id+' AND deleted=0')).toBe('1');
  await expect(popup).toHaveCount(0);
  await row.getByRole('button',{name:'Delete user'}).click();
  const deletion=page.waitForResponse(r=>r.url().endsWith('/user/delete_user_by_id/'+id) && r.request().method()==='DELETE');
  await popup.getByRole('button',{name:'Yes',exact:true}).click();
  expect((await deletion).status()).toBe(200);
  await expect(row).toHaveCount(0);
  expect(db('SELECT deleted FROM users WHERE id='+id)).toBe('1');
});
test('admin grants and revokes investigator role and fresh JWTs reflect both decisions',async({page,request,signIn},info)=>{
  const alias='role-'+info.project.name;
  await signIn('admin');await open(page,'pages/users');
  await page.getByPlaceholder('Search Keyword').fill('Role'+info.project.name);
  const row=page.locator('p-table tbody tr').filter({hasText:'Role'+info.project.name});
  await expect(row).toBeVisible();
  await row.locator('button:has(.pi-search-plus)').click();
  const dialog=page.getByRole('dialog');
  await dialog.locator('.p-picklist-source-list-container .p-listbox-option').filter({hasText:'INV'}).click();
  await dialog.getByRole('button',{name:'Move to Target',exact:true}).click();
  await expect(dialog.locator('.p-picklist-target-list-container .p-listbox-option').filter({hasText:'INV'})).toBeVisible();
  await screenshot(page,'live-role-editor',info);
  await dialog.getByRole('button',{name:'Save'}).click();
  const id=Number(db('SELECT id FROM users WHERE email='+sql(email(alias))));
  await expect.poll(()=>db('SELECT COUNT(*) FROM user_roles ur JOIN roles r ON r.id=ur.role_id WHERE ur.user_id='+id+" AND r.name='ROLE_INV'")).toBe('1');
  const session=await loginApi(request,alias);
  expect(session.roles).toContain('ROLE_INV');
  expect(session.roles).toContain('ROLE_USER');
  expect((await request.get('/api/tertiary_verify/user/find_all_user_details',{headers:{Authorization:'Bearer '+session.token}})).status()).toBe(403);

  // Invalid roles must not clear already persisted privileges.
  const admin=await loginApi(request,'admin');
  const userRoleId=Number(db("SELECT id FROM roles WHERE name='ROLE_USER'"));
  const invRoleId=Number(db("SELECT id FROM roles WHERE name='ROLE_INV'"));
  for (const roleIds of [[999999],[invRoleId],[userRoleId,userRoleId]]) {
    const invalid=await postApi(request,'user/update_user_roles',admin.token,{userId:id,roleIds});
    expect(invalid.status()).toBe(400);
  }
  // The only seeded administrator must not be made inaccessible accidentally.
  expect(db("SELECT COUNT(*) FROM users u JOIN user_roles ur ON ur.user_id=u.id JOIN roles r ON r.id=ur.role_id WHERE r.name='ROLE_ADMIN' AND u.deleted=0")).toBe('1');
  expect((await postApi(request,'user/update_user_roles',admin.token,{userId:admin.id,roleIds:[userRoleId]})).status()).toBe(400);
  const soleAdminDelete=await request.delete('/api/tertiary_verify/user/delete_user_by_id/'+admin.id,{headers:{Authorization:'Bearer '+admin.token}});
  expect(soleAdminDelete.status()).toBe(400);
  expect((await loginApi(request,'admin')).roles).toContain('ROLE_ADMIN');
  expect(db('SELECT COUNT(*) FROM user_roles ur JOIN roles r ON r.id=ur.role_id WHERE ur.user_id='+id+" AND r.name='ROLE_INV'")).toBe('1');

  await expect(dialog).toBeHidden();
  await row.locator('button:has(.pi-search-plus)').click();
  const target=dialog.locator('.p-picklist-target-list-container .p-listbox-option');
  await expect(target.filter({hasText:'INV'})).toBeVisible();
  await target.filter({hasText:'INV'}).click();
  await dialog.getByRole('button',{name:'Move to Source',exact:true}).click();
  await dialog.getByRole('button',{name:'Close',exact:true}).click();
  await expect(dialog).toBeHidden();
  expect(db('SELECT COUNT(*) FROM user_roles ur JOIN roles r ON r.id=ur.role_id WHERE ur.user_id='+id+" AND r.name='ROLE_INV'")).toBe('1');
  // Cancel must not leak the draft into a reopened role editor.
  await row.locator('button:has(.pi-search-plus)').click();
  await expect(target.filter({hasText:'INV'})).toBeVisible();
  await target.filter({hasText:'INV'}).click();
  await dialog.getByRole('button',{name:'Move to Source',exact:true}).click();
  await dialog.getByRole('button',{name:'Save'}).click();
  await expect.poll(()=>db('SELECT COUNT(*) FROM user_roles ur JOIN roles r ON r.id=ur.role_id WHERE ur.user_id='+id+" AND r.name='ROLE_INV'")).toBe('0');
  await expect(dialog).toBeHidden();
  const revoked=await loginApi(request,alias);
  expect(revoked.roles).not.toContain('ROLE_INV');
  expect(revoked.roles).toContain('ROLE_USER');
  const auth={Authorization:'Bearer '+revoked.token};
  expect((await request.get('/api/tertiary_verify/find_open_reported_institution/'+id,{headers:auth})).status()).toBe(403);
});
test('profile updates persist and actual password changes invalidate old credentials',async({page,request,signIn},info)=>{
  const alias='profile-'+info.project.name;
  await signIn(alias);await open(page,'pages/profile');
  await page.locator('button[ptooltip="Edit profile details"]').click();
  let dialog=page.getByRole('dialog',{name:'Update personal details'});
  const saveProfile=dialog.getByRole('button',{name:'Save',exact:true});
  // Verify the independently seeded required values before editing.
  await expect(dialog.locator('#profileName')).toHaveValue('E2E');
  await expect(dialog.locator('#profileSurname')).toHaveValue('Profile');
  await expect(dialog.locator('#profileCellNumber')).toHaveValue('0710000000');
  await expect(dialog.locator('#profileEmail')).toHaveValue(email(alias));
  await expect(dialog.locator('#profileTitle').getByRole('combobox')).toHaveText('Test Title');
  await expect(dialog.locator('#profileGender').getByRole('combobox')).toHaveText('Female');
  await expect(saveProfile).toBeEnabled();
  await dialog.locator('#profileName').fill('Updated '+info.project.name);
  await dialog.locator('#profileEmail').fill('invalid');
  await expect(saveProfile).toBeDisabled();
  await dialog.locator('#profileEmail').fill(email(alias));
  await expect(saveProfile).toBeEnabled();
  await saveProfile.click();
  const profileToast=page.getByText(/Your user details have been successfully updated/);
  await expect(profileToast).toBeVisible();
  await expect(dialog).toBeHidden();
  expect(db('SELECT name FROM users WHERE email='+sql(email(alias)))).toBe('Updated '+info.project.name);
  await page.locator('button[ptooltip="Update password"]').click();
  dialog=page.getByRole('dialog',{name:'Update password'});
  await expect(dialog).toBeVisible();
  await dialog.locator('#oldPassword').fill(password);
  await dialog.locator('#newPassword').fill('UpdatedPassword123@');
  await dialog.locator('#confirmPassword').fill('Mismatch123@');
  const save=dialog.getByRole('button',{name:'Save password'});
  await expect(save).toBeDisabled();await dialog.locator('#confirmPassword').fill('UpdatedPassword123@');
  await expect(save).toBeEnabled();
  await expect(dialog.locator('#oldPassword')).toHaveValue(password);
  await expect(dialog.locator('#newPassword')).toHaveValue('UpdatedPassword123@');
  await expect(dialog.locator('#confirmPassword')).toHaveValue('UpdatedPassword123@');
  const updated=page.waitForResponse(r=>r.url().endsWith('/user/update_password') && r.request().method()==='POST',{timeout:30_000});
  // Check the actual network result as well as the UI; a missing click or a rejected password
  // must not masquerade as an absent, short-lived toast.
  await save.click();
  expect((await updated).status()).toBe(200);
  await expect(page.getByText(/Your password has been successfully updated/)).toBeVisible();
  await expect(dialog).toBeHidden();
  expect((await request.post('/api/tertiary_verify/auth/login',{data:{username:email(alias),password}})).status()).toBe(401);
  const session=await loginApi(request,alias,'UpdatedPassword123@');
  const user=await getApi(request,'user/find_user_details_by_id/'+session.id,session.token);
  expect(user.name).toBe('Updated '+info.project.name);
  await expect.poll(()=>mailCount(email(alias),'Password Updated Successfully'),{timeout:30_000}).toBeGreaterThan(0);
});
