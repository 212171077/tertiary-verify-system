import { test, expect, open, screenshot } from '../fixtures/test';

test('recovery rejects invalid details and renders failed service response without success', async ({page,api}, info) => {
  await open(page,'login?dispaly-form=forgot-password');
  await page.locator('#email').fill('not-an-email');
  await page.locator('#recoveryIdNumber').fill('123');
  const submit=page.getByRole('button',{name:'SUBMIT'});
  await submit.click();
  await expect(page.getByRole('alert')).toHaveText(/valid email address and 13-digit ID/);
  expect(api.calls.filter(c=>c.endpoint==='auth/forgot_password')).toHaveLength(0);
  await page.locator('#email').fill('tester1@example.invalid');
  await page.locator('#recoveryIdNumber').fill('0001010000000');
  api.errors.set('auth/forgot_password',{status:400,body:{success:false,message:'Account details do not match'}});
  await submit.click();
  await expect(page.getByRole('alert')).toContainText('Account details do not match');
  await expect(page.getByText(/password has been successfully reset/)).toHaveCount(0);
  expect(api.calls.find(c=>c.endpoint==='auth/forgot_password')?.body.idNumber).toBe('0001010000000');
  await screenshot(page,'password-recovery-error',info);
  // A legacy HTTP 200 error payload must not show a success message either.
  api.errors.set('auth/forgot_password',{status:200,body:{success:false,message:'Service unavailable'}});
  await submit.click();
  await expect(page.getByRole('alert')).toContainText('Service unavailable');
  await expect(page.getByText(/password has been successfully reset/)).toHaveCount(0);
});

test('session renewal warns before expiry and extends the same signed-in account',async({page,api,signIn},info)=>{
  await page.clock.install();
  api.tokenLifetimeSeconds=65;
  await signIn('USER');
  const initial=await page.evaluate(()=>JSON.parse(sessionStorage.getItem('loginObject')));
  api.tokenLifetimeSeconds=3600;
  await page.clock.fastForward(7000);
  const dialog=page.getByRole('dialog',{name:'Your session is expiring'});
  await expect(dialog).toBeVisible();
  await screenshot(page,'session-expiry-warning',info);
  await dialog.getByRole('button',{name:'CONTINUE'}).click();
  await expect(dialog).toBeHidden();
  await expect.poll(()=>page.evaluate(()=>JSON.parse(sessionStorage.getItem('loginObject')).token)).not.toBe(initial.token);
  expect(await page.evaluate(()=>JSON.parse(sessionStorage.getItem('loginObject')).id)).toBe(initial.id);
  expect(api.calls.filter(c=>c.endpoint.startsWith('auth/refresh_token_expiry_time/'))).toHaveLength(1);
  await page.clock.fastForward(60_000);
  await expect(page.getByText('REPORTED INSTITUTIONS',{exact:true})).toBeVisible();
});

test('session timer survives reload and expiry clears login and profile data',async({page,api,signIn},info)=>{
  await page.clock.install();
  api.tokenLifetimeSeconds=65;
  await signIn('USER');
  await page.clock.fastForward(7000);
  await expect(page.getByRole('dialog',{name:'Your session is expiring'})).toBeVisible();
  await page.reload();
  await expect(page.getByRole('dialog',{name:'Your session is expiring'})).toBeVisible();
  await page.clock.fastForward(60_000);
  await expect(page.getByRole('button',{name:'SIGN IN'})).toBeVisible();
  expect(await page.evaluate(()=>[sessionStorage.getItem('loginObject'),sessionStorage.getItem('userDetails')])).toEqual([null,null]);
  expect(api.calls.filter(c=>c.endpoint.startsWith('auth/refresh_token_expiry_time/'))).toHaveLength(0);
  await screenshot(page,'session-expired-login',info);
});

test('failed renewal clears session and logout cancels the previous timer',async({page,api,signIn})=>{
  await page.clock.install();
  api.tokenLifetimeSeconds=65;
  await signIn('USER');
  const endpoint='auth/refresh_token_expiry_time/'+encodeURIComponent(api.user.email);
  api.errors.set(endpoint,{status:403,body:{success:false,message:'Session invalid'}});
  await page.clock.fastForward(7000);
  const dialog=page.getByRole('dialog',{name:'Your session is expiring'});
  await expect(dialog).toBeVisible();
  await dialog.getByRole('button',{name:'CONTINUE'}).click();
  await expect(page.getByRole('button',{name:'SIGN IN'})).toBeVisible();
  expect(await page.evaluate(()=>[sessionStorage.getItem('loginObject'),sessionStorage.getItem('userDetails')])).toEqual([null,null]);
  api.errors.delete(endpoint);
  api.tokenLifetimeSeconds=180; // Give normal logout click time before the warning opens.
  await signIn('USER');
  await page.locator('.logout-btn').click();
  await page.clock.fastForward(200_000);
  await expect(dialog).toBeHidden();
  await expect(page.getByRole('button',{name:'SIGN IN'})).toBeVisible();
});
