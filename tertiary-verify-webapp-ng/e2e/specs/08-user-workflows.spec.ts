import { test, expect, open } from '../fixtures/test';
import { person } from '../fixtures/data';

test('admin edit preserves untouched controls, cancels draft and validates duplicate fields',async({page,signIn,api})=>{
  api.users.push({...person('USER',4),name:'Second',surname:'Account',rsaId:'9001010000015'});
  await signIn();await open(page,'pages/users');
  const row=page.locator('p-table tbody tr').filter({hasText:'Sample'});
  await row.getByRole('button',{name:'Edit user'}).click();
  const form=page.locator('#mainForm');
  const submit=form.getByRole('button',{name:'Submit'});
  const name=form.getByLabel('First name');
  await expect(name).toHaveValue('Sample');
  await expect(form.getByLabel('Surname')).toHaveValue('Worker');
  await expect(form.getByLabel('Email',{exact:true})).toHaveValue('tester2@example.invalid');
  await expect(form.getByLabel('ID Number')).toHaveValue('9001010000000');
  await expect(form.getByLabel('Cell Number')).toHaveValue('0710000000');
  await expect(form.locator('#title').getByRole('combobox')).toHaveText('Test Title');
  await expect(form.locator('#gender').getByRole('combobox')).toHaveText('Test Gender');
  await expect(submit).toBeEnabled();
  await name.fill('Discarded');
  await form.getByRole('button',{name:'Cancel',exact:true}).click();
  await expect(name).toHaveValue('');
  await row.getByRole('button',{name:'Edit user'}).click();
  await expect(name).toHaveValue('Sample');
  await name.fill('Edited Account');
  await form.getByLabel('Email',{exact:true}).fill('tester4@example.invalid');
  await expect(form.getByText('This email address is already registered.')).toBeVisible();
  await expect(submit).toBeDisabled();
  await form.getByLabel('Email',{exact:true}).fill('tester2@example.invalid');
  await form.getByLabel('Cell Number').fill('123');
  await expect(submit).toBeDisabled();
  await form.getByLabel('Cell Number').fill('0710000000');
  await expect(submit).toBeEnabled();
  await submit.click();
  await expect(page.locator('p-table tbody tr').filter({hasText:'Edited Account'})).toBeVisible();
  const payload=api.calls.filter(c=>c.endpoint==='user/register_user').map(c=>c.body);
  expect(payload).toEqual([expect.objectContaining({id:2,name:'Edited Account',surname:'Worker',
    email:'tester2@example.invalid',idNumber:'9001010000000',cellNumber:'0710000000',
    title:expect.objectContaining({id:1}),gender:expect.objectContaining({id:1})})]);
});

test('role editor cancel preserves saved selection and revocation posts only remaining roles',async({page,signIn,api})=>{
  api.users[0].roles.push({id:3,name:'INV',description:'INV'});
  await signIn();await open(page,'pages/users');
  const row=page.locator('p-table tbody tr').filter({hasText:'Sample'});
  const dialog=page.getByRole('dialog',{name:'Update User Roles'});
  const target=dialog.locator('.p-picklist-target-list-container .p-listbox-option');
  await row.getByRole('button',{name:'Update roles'}).click();
  await target.filter({hasText:'INV'}).click();
  await dialog.getByRole('button',{name:'Move to Source',exact:true}).click();
  await dialog.getByRole('button',{name:'Close',exact:true}).click();
  await expect(dialog).toBeHidden();
  expect(api.calls.some(c=>c.endpoint==='user/update_user_roles')).toBe(false);
  await row.getByRole('button',{name:'Update roles'}).click();
  await expect(target.filter({hasText:'INV'})).toBeVisible();
  await target.filter({hasText:'USER'}).click();
  await dialog.getByRole('button',{name:'Move to Source',exact:true}).click();
  await expect(dialog.getByRole('button',{name:'Save',exact:true})).toBeDisabled();
  await dialog.getByRole('button',{name:'Close',exact:true}).click();
  await expect(dialog).toBeHidden();
  await row.getByRole('button',{name:'Update roles'}).click();
  await target.filter({hasText:'INV'}).click();
  await dialog.getByRole('button',{name:'Move to Source',exact:true}).click();
  await dialog.getByRole('button',{name:'Save',exact:true}).click();
  await expect(dialog).toBeHidden();
  expect(api.calls.filter(c=>c.endpoint==='user/update_user_roles').map(c=>c.body)).toEqual([{userId:2,roleIds:[2]}]);
});

test('large user directory paginates and finds exact ID numbers',async({page,signIn,api})=>{
  api.users=Array.from({length:13},(_,i)=>({...person('USER',i+2),name:'User '+i,surname:'Fixture',rsaId:'900101000'+String(i).padStart(4,'0')}));
  await signIn();await open(page,'pages/users');
  const rows=page.locator('p-table tbody tr');
  await expect(rows).toHaveCount(5);
  await expect(rows.first()).toContainText('User 0');
  await page.getByRole('button',{name:'Next Page',exact:true}).click();
  await expect(rows.first()).toContainText('User 5');
  await page.getByPlaceholder('Search Keyword').fill(api.users[12].rsaId);
  await expect(rows).toHaveCount(1);
  await expect(rows.first()).toContainText('User 12');
});
