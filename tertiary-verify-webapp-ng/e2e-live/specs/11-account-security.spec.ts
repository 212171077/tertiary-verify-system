import { test,expect,db,sql,loginApi,getApi,postApi,email,password } from '../fixtures/test';

test('signed tokens cannot renew, read or mutate another account',async({request},info)=>{
  const worker=await loginApi(request,'worker');
  const admin=await loginApi(request,'admin');
  const targetEmail=email('admin');
  const prefix='/api/tertiary_verify/';
  const workerHeaders={Authorization:'Bearer '+worker.token};
  const targetBefore=db('SELECT CONCAT(name, email, password) FROM users WHERE email='+sql(targetEmail));
  const addressBefore=db('SELECT COALESCE(residential_address, 0) FROM users WHERE email='+sql(targetEmail));
  const renew=await request.get(prefix+'auth/refresh_token_expiry_time/'+encodeURIComponent(targetEmail),{headers:workerHeaders});
  expect(renew.status()).toBe(403);
  expect((await request.get(prefix+'user/find_user_details_by_id/'+admin.id,{headers:workerHeaders})).status()).toBe(403);
  const own=await getApi(request,'user/find_user_details_by_id/'+worker.id,worker.token);
  expect(own.id).toBe(worker.id);
  const details=await getApi(request,'user/find_user_details_by_id/'+admin.id,admin.token);
  const title=details.titles.find((item:any)=>item.selected);
  const gender=details.genders.find((item:any)=>item.selected);
  expect(title).toBeTruthy();expect(gender).toBeTruthy();
  const forgedDetails=await postApi(request,'user/update_user_details',worker.token,{id:admin.id,name:'Forbidden',surname:details.surname,email:targetEmail,cellNumber:details.cellNumber,title,gender});
  expect(forgedDetails.status()).toBe(403);
  const forgedAddress=await postApi(request,'user/update_address_details',worker.token,{userId:admin.id,addressType:'RESIDENTIAL_ADDRESS',addressLine1:'Forbidden',addressLine2:'Test',addressLine3:'Test',city:{id:1,option:'Test City'},province:{id:1,option:'Test Province'},code:'1234'});
  expect(forgedAddress.status()).toBe(403);
  const change={newPassword:'ForbiddenPassword123@',confirmPassword:'ForbiddenPassword123@'};
  expect((await postApi(request,'user/change_password',worker.token,{...change,userId:admin.id})).status()).toBe(403);
  expect((await postApi(request,'user/update_password',worker.token,{...change,userId:admin.id,oldPassword:password})).status()).toBe(403);
  // Neither a normal account nor an administrator may invoke the passwordless change endpoint for an ordinary account.
  expect((await postApi(request,'user/change_password',worker.token,{...change,userId:worker.id})).status()).toBe(403);
  expect((await postApi(request,'user/change_password',admin.token,{...change,userId:admin.id})).status()).toBe(403);
  const before=db('SELECT password FROM users WHERE email='+sql(email('worker')));
  expect((await postApi(request,'user/update_password',worker.token,{...change,userId:worker.id,oldPassword:'WrongPassword123@'})).status()).toBe(400);
  expect((await postApi(request,'user/update_password',worker.token,{...change,userId:worker.id,oldPassword:password,confirmPassword:'forbiddenPassword123@'})).status()).toBe(400);
  expect(db('SELECT password FROM users WHERE email='+sql(email('worker')))).toBe(before);
  expect(db('SELECT CONCAT(name, email, password) FROM users WHERE email='+sql(targetEmail))).toBe(targetBefore);
  expect(db('SELECT COALESCE(residential_address, 0) FROM users WHERE email='+sql(targetEmail))).toBe(addressBefore);
  const ownRenewal=await getApi(request,'auth/refresh_token_expiry_time/'+encodeURIComponent(email('worker')),worker.token);
  expect(ownRenewal.id).toBe(worker.id);
  expect(ownRenewal.token).not.toBe(worker.token);
  expect(ownRenewal.roles).toContain('ROLE_USER');
  expect(ownRenewal.roles).not.toContain('ROLE_ADMIN');
  expect((await request.get(prefix+'user/find_all_user_details',{headers:{Authorization:'Bearer '+ownRenewal.token}})).status()).toBe(403);
  expect((await request.get(prefix+'auth/refresh_token_expiry_time/'+encodeURIComponent(email('worker')))).status()).toBeGreaterThanOrEqual(400);
});


test('own account may update profile, address and email without changing token identity',async({request},info)=>{
  const worker=await loginApi(request,'worker');
  const original=email('worker');
  const own=await getApi(request,'user/find_user_details_by_id/'+worker.id,worker.token);
  const profile={id:worker.id,name:own.name,surname:own.surname,email:original,cellNumber:own.cellNumber,title:own.titles.find((item:any)=>item.selected),gender:own.genders.find((item:any)=>item.selected)};
  expect(profile.title).toBeTruthy();expect(profile.gender).toBeTruthy();
  const duplicate=await postApi(request,'user/update_user_details',worker.token,{...profile,email:email('admin')});
  expect(duplicate.status()).toBe(400);
  const cityId=Number(db("SELECT id FROM city WHERE description='Test City' AND deleted=0"));
  const provinceId=Number(db("SELECT id FROM province WHERE description='Test Province' AND deleted=0"));
  expect(cityId).toBeGreaterThan(0);expect(provinceId).toBeGreaterThan(0);
  const line='Own synthetic address '+info.project.name;
  const address=await postApi(request,'user/update_address_details',worker.token,{userId:worker.id,addressType:'RESIDENTIAL_ADDRESS',addressLine1:line,addressLine2:'Test',addressLine3:'Test City',city:{id:cityId,option:'Test City'},province:{id:provinceId,option:'Test Province'},code:'1234'});
  expect(address.status()).toBe(200);
  expect(db('SELECT a.address_line_1 FROM address a JOIN users u ON a.id=u.residential_address WHERE u.id='+worker.id)).toBe(line);
  const renamed='worker-'+info.project.name+'-changed@example.invalid';
  const changed=await postApi(request,'user/update_user_details',worker.token,{...profile,email:renamed});
  expect(changed.status()).toBe(200);
  // The original signed token still identifies this account by its signed ID, not the stale email.
  const updated=await getApi(request,'user/find_user_details_by_id/'+worker.id,worker.token);
  expect(updated.email).toBe(renamed);
  expect(updated.id).toBe(worker.id);
  const renewed=await getApi(request,'auth/refresh_token_expiry_time/'+encodeURIComponent(renamed),worker.token);
  expect(renewed.id).toBe(worker.id);
  expect(renewed.email).toBe(renamed);
  const restored=await postApi(request,'user/update_user_details',renewed.token,profile);
  expect(restored.status()).toBe(200);
  expect((await loginApi(request,'worker')).id).toBe(worker.id);
});
