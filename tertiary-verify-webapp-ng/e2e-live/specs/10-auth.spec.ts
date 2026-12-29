import { test, expect, open, db, sql, password, email, loginApi, getApi, findMail, mailCount, screenshot } from '../fixtures/test';

test('real JWT login, dashboard, logout and denied access',async({page,request,signIn},info)=>{
  await open(page,'login');
  await page.locator('#input').fill(email('admin'));
  await page.locator('input[type=password]').fill('incorrect-password');
  await page.locator('input[type=password]').press('Tab');
  await page.getByRole('button',{name:'SIGN IN'}).click();
  await expect(page.getByText(/Invalid login details/)).toBeVisible();
  await signIn('admin');
  const session=await page.evaluate(()=>JSON.parse(sessionStorage.getItem('loginObject')!));
  expect(session.token.split('.')).toHaveLength(3);
  expect(session.roles).toContain('ROLE_ADMIN');
  const real=await getApi(request,'dashboard_cards_report',session.token);
  expect(real.approvedInstitutions).toBeGreaterThanOrEqual(1);
  await expect(page.locator('.overview-box-value').last()).not.toHaveText('');
  expect(db("SELECT COUNT(*) FROM users WHERE email='admin@example.invalid' AND last_login_date IS NOT NULL")).toBe('1');
  await screenshot(page,'dashboard-live',info);
  await page.locator('.logout-btn').click();
  await expect(page.getByRole('button',{name:'SIGN IN'})).toBeVisible();
  expect(await page.evaluate(()=>sessionStorage.getItem('loginObject'))).toBeNull();
  const denied=await request.get('/api/tertiary_verify/user/find_all_user_details',{headers:{Authorization:'Bearer invalid-token'}});
  expect([401,403]).toContain(denied.status());
});
test('role-based API enforcement with actual signed tokens',async({request})=>{
  for(const [alias,role] of [['admin','ROLE_ADMIN'],['worker','ROLE_USER'],['investigator','ROLE_INV'],['supervisor','ROLE_SPVS']]){
    const session=await loginApi(request,alias);
    expect(session.roles).toContain(role);
    const res=await request.get('/api/tertiary_verify/user/find_all_user_details',{headers:{Authorization:'Bearer '+session.token}});
    if(alias==='admin') expect(res.status()).toBe(200); else expect([401,403]).toContain(res.status());
    if(alias!=='admin') {
      const no=await request.post('/api/tertiary_verify/register_institution',{headers:{Authorization:'Bearer '+session.token},data:{creatorUserID:session.id,institutionName:'Forbidden',contactNumber:'0110000000',alternativeContactNumber:'0710000000',email:'forbidden@example.invalid',accreditationNumber:'FORBIDDEN-'+alias,institutionType:'Test College'}});
      expect([401,403]).toContain(no.status());
    }
  }
  expect(db("SELECT COUNT(*) FROM institution WHERE accreditation_number IN ('FORBIDDEN-worker','FORBIDDEN-investigator','FORBIDDEN-supervisor')")).toBe('0');
});
test('first login changes password in real backend',async({page,request},info)=>{
  const alias='first-'+info.project.name;
  const recipient=email(alias);
  const firstLoginCount=(required:boolean)=>db('SELECT COUNT(*) FROM users WHERE email='+sql(recipient)+' AND change_password = '+(required?'TRUE':'FALSE'));
  expect(firstLoginCount(true),'Fixture requires a first-login password change').toBe('1');
  await open(page,'login');
  await page.locator('#input').fill(email(alias));
  await page.locator('input[type=password]').fill(password);
  await page.locator('input[type=password]').press('Tab');
  await page.getByRole('button',{name:'SIGN IN'}).click();
  await expect(page.locator('input[type=password]')).toHaveCount(2);
  await page.locator('input[type=password]').nth(0).fill('ChangedPassword123@');
  await page.locator('input[type=password]').nth(1).fill('ChangedPassword123@');
  await page.locator('input[type=password]').nth(1).press('Tab');
  await page.getByRole('button',{name:'SUBMIT'}).click();
  await expect(page.getByText('REPORTED INSTITUTIONS',{exact:true})).toBeVisible();
  await expect.poll(()=>firstLoginCount(false),{message:'Persisted first-login flag is false'}).toBe('1');
  const old=await request.post('/api/tertiary_verify/auth/login',{data:{username:email(alias),password}});
  expect(old.status()).toBe(401);
  const fresh=await loginApi(request,alias,'ChangedPassword123@');expect(fresh.changePassword).toBe(false);
  await expect.poll(()=>mailCount(recipient,'Password Updated Successfully'),{timeout:30_000}).toBeGreaterThan(0);
});
test('password reset changes database and sends real captured email',async({page,request},info)=>{
  const alias='reset-'+info.project.name;
  const recipient=email(alias);
  const id=info.project.name==='desktop'?'9001010000050':'9001010000060';
  const before=db('SELECT password FROM users WHERE email='+sql(recipient));
  expect(before,'Existing fixture password hash').not.toBe('');
  expect(db('SELECT COUNT(*) FROM users WHERE email='+sql(recipient)+' AND change_password = FALSE')).toBe('1');
  await open(page,'login?dispaly-form=forgot-password');
  await page.locator('#email').fill(recipient);
  await page.locator('input[type=number]').fill(id);
  await page.locator('input[type=number]').press('Tab');
  const response=page.waitForResponse(r=>r.url().endsWith('/auth/forgot_password')&&r.request().method()==='POST');
  await page.getByRole('button',{name:'SUBMIT'}).click();
  expect((await response).status()).toBe(200);
  // MySQL BIT(1) is returned as binary by the raw CLI; count an actual TRUE row.
  // A missing or NULL flag must not be treated as false, and an empty hash cannot pass.
  await expect.poll(()=>{
    const updated=db('SELECT password FROM users WHERE email='+sql(recipient));
    return updated.length>0 && updated!==before;
  }).toBe(true);
  await expect.poll(()=>db('SELECT COUNT(*) FROM users WHERE email='+sql(recipient)+' AND change_password = TRUE'),{message:'Password reset requires change on next login'}).toBe('1');
  await expect.poll(()=>mailCount(recipient,'New Password for Your Account'),{timeout:30_000}).toBeGreaterThan(0);
  const msg=await findMail(recipient,'New Password for Your Account');
  const newPass=(msg?.HTML||'').match(/New Password:<\/strong>\s*([^<]+)<\/li>/i)?.[1]?.trim();
  expect(newPass,'Mailpit captured the generated synthetic temporary password').toBeTruthy();
  const old=await request.post('/api/tertiary_verify/auth/login',{data:{username:recipient,password}});
  expect(old.status()).toBe(401);
  const session=await loginApi(request,alias,newPass);
  expect(session.changePassword).toBe(true);
});
test('support form persists request and sends confirmation to Mailpit',async({page},info)=>{
  const address='support-form-'+info.project.name+'@example.invalid';
  await open(page,'login?dispaly-form=support');
  const submit=page.locator('button').filter({hasText:/send|submit/i});
  await expect(submit).toBeDisabled();
  await page.getByPlaceholder('Full name').fill('E2E Support');
  await page.getByPlaceholder('Email',{exact:true}).fill(address);
  await page.getByPlaceholder('Phone number').fill('0710000000');
  await page.getByPlaceholder('Enter your message').fill('Synthetic support case '+info.project.name);
  await submit.click();
  await expect(page.getByText(/Message send successfully/)).toBeVisible();
  expect(db('SELECT COUNT(*) FROM contact_us WHERE email='+sql(address))).toBe('1');
  await expect.poll(()=>mailCount(address,'Thank you for Contacting us'),{timeout:30_000}).toBeGreaterThan(0);
});
