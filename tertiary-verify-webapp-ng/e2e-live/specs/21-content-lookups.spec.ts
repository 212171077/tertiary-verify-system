import { lookupRow } from '../../e2e/fixtures/lookup-row';
import { test, expect, open, confirm, db, sql, screenshot, loginApi, postApi } from '../fixtures/test';

const cases = [
  {route:'faculties', kind:'faculty', table:'faculty', heading:'Faculties', key:'Description', prefix:'FAC'},
  {route:'events', kind:'event', table:'event', heading:'Events', key:'Title', prefix:'EVT'},
  {route:'news', kind:'news', table:'news', heading:'News', key:'Title', prefix:'NEW'},
] as const;

for(const item of cases){
  test(item.heading+' persists create, update, cancellation and soft-deletion in MySQL',async({page,signIn},info)=>{
    const code='E2E'+item.prefix+(info.project.name==='desktop'?'D':'M');
    const label='Synthetic '+item.heading+' '+info.project.name;
    const primary=item.kind==='faculty'?'description':'title';
    await signIn('admin');await open(page,'pages/lookup/'+item.route);
    await expect(page.getByRole('heading',{name:item.heading,exact:true})).toBeVisible();
    const form=page.locator('#mainForm');
    const submit=form.getByRole('button',{name:'Submit'});
    await expect(submit).toBeDisabled();
    await form.getByLabel('Code',{exact:true}).fill(code);
    await form.getByLabel('Description',{exact:true}).fill(label);
    if(item.kind!=='faculty'){
      await form.getByLabel('Title',{exact:true}).fill(label);
      await form.getByLabel('Subtitle',{exact:true}).fill('Synthetic subtitle');
      await form.getByLabel('Image reference').fill('profile.png');
      await form.getByLabel('Active (visible in the app)').uncheck();
    }
    if(item.kind==='event'){
      await form.getByLabel('Event date and time (server local time)').fill('2027-02-02T12:30');
      await form.getByLabel('Location',{exact:true}).fill('Test venue');
    }
    await submit.click();
    const search=page.getByPlaceholder('Search Keyword');
    await search.fill(code);
    const row=lookupRow(page,'Code',code);
    await expect(row).toBeVisible();
    const primaryCell=row.locator('td[data-tv-label="Description / Title"] .tv-cell-value');
    await expect(primaryCell).toHaveText(label);
    const count=(where:string)=>db('SELECT COUNT(*) FROM '+item.table+' WHERE code='+sql(code)+' AND '+where);
    await expect.poll(()=>count('deleted=0 AND '+primary+'='+sql(label))).toBe('1');
    const id=db('SELECT id FROM '+item.table+' WHERE code='+sql(code)+' AND deleted=0');
    expect(Number(id)).toBeGreaterThan(0);
    if(item.kind!=='faculty') expect(count('deleted=0 AND active=0 AND image_url='+sql('profile.png'))).toBe('1');
    if(item.kind==='event') expect(count('deleted=0 AND date_and_time='+sql('2027-02-02 12:30:00')+' AND location='+sql('Test venue'))).toBe('1');

    await row.getByRole('button',{name:'Edit'}).click();
    await expect(form.getByLabel(item.key,{exact:true})).toHaveValue(label);
    if(item.kind!=='faculty') await expect(form.getByLabel('Image reference')).toHaveValue('profile.png');
    await form.getByLabel(item.key,{exact:true}).fill('Discarded edit');
    await form.getByRole('button',{name:'Cancel'}).click();
    expect(count('deleted=0 AND '+primary+'='+sql(label))).toBe('1');

    await row.getByRole('button',{name:'Edit'}).click();
    const revised=label+' revised';
    await form.getByLabel(item.key,{exact:true}).fill(revised);
    if(item.kind!=='faculty') await form.getByLabel('Active (visible in the app)').check();
    await submit.click();
    await expect(primaryCell).toHaveText(revised);
    await expect.poll(()=>count('deleted=0 AND '+primary+'='+sql(revised))).toBe('1');
    expect(count('deleted=0 AND id='+Number(id))).toBe('1');
    if(item.kind!=='faculty') expect(count('deleted=0 AND active=1 AND image_url='+sql('profile.png'))).toBe('1');
    if(item.kind==='event') expect(count('deleted=0 AND date_and_time='+sql('2027-02-02 12:30:00'))).toBe('1');
    if(item.kind==='faculty'){
      // Updating other fields without changing the description is a valid edit.
      await row.getByRole('button',{name:'Edit'}).click();
      await submit.click();
      await expect(form.getByLabel('Code',{exact:true})).toHaveValue('');
      expect(count('deleted=0 AND id='+Number(id))).toBe('1');
    }
    await screenshot(page,item.route,info);

    await row.getByRole('button',{name:'Delete'}).click();
    const popup=page.locator('.p-confirmpopup:visible');
    await expect(popup).toHaveCount(1);
    await popup.getByRole('button',{name:'No'}).click();
    await expect(popup).toHaveCount(0);
    await expect(row).toBeVisible();
    expect(count('deleted=0')).toBe('1');
    await row.getByRole('button',{name:'Delete'}).click();
    await confirm(page);
    await expect(row).toHaveCount(0);
    await expect.poll(()=>count('deleted=1 AND id='+Number(id))).toBe('1');
    await page.reload();
    await search.fill(code);
    await expect(row).toHaveCount(0);
    if(item.kind==='faculty'){
      // The original E2EFAC faculty must remain untouched by the E2EFACD/M flow.
      await search.clear();
      const seeded=lookupRow(page,'Code','E2EFAC');
      await expect(seeded.getByRole('cell',{name:'E2E Faculty',exact:true})).toBeVisible();
      expect(db("SELECT COUNT(*) FROM faculty WHERE code='E2EFAC' AND description='E2E Faculty' AND deleted=0")).toBe('1');
    }
  });
}

test('non-admins cannot modify lookups or read sensitive configuration; server rejects invalid content',async({request})=>{
  for(const alias of ['worker','investigator','supervisor']){
    const session=await loginApi(request,alias);
    const response=await postApi(request,'lookups/save_faculty',session.token,{code:'DENIED',description:'Denied faculty'});
    expect([401,403]).toContain(response.status());
    const sensitive=await request.get('/api/tertiary_verify/lookups/find_all_app_configs',{headers:{Authorization:'Bearer '+session.token}});
    expect([401,403]).toContain(sensitive.status());
    const province=await request.get('/api/tertiary_verify/lookups/find_all_provinces',{headers:{Authorization:'Bearer '+session.token}});
    if(alias==='worker') expect([401,403]).toContain(province.status()); else expect(province.status()).toBe(200);
    const deniedConfig=await postApi(request,'lookups/save_app_config',session.token,{code:'DENIED',value:'Forbidden'});
    expect([401,403]).toContain(deniedConfig.status());
    const deniedTitle=await postApi(request,'lookups/save_title',session.token,{code:'DENIED',description:'Forbidden title'});
    expect([401,403]).toContain(deniedTitle.status());
    const deniedDelete=await request.delete('/api/tertiary_verify/lookups/delete_faculty/2147483647',{headers:{Authorization:'Bearer '+session.token}});
    expect([401,403]).toContain(deniedDelete.status());
  }
  for(const table of ['faculty','app_config','title']) expect(db("SELECT COUNT(*) FROM "+table+" WHERE code='DENIED'")).toBe('0');
  const admin=await loginApi(request,'admin');
  const duplicateFaculty=await postApi(request,'lookups/save_faculty',admin.token,{code:'DUPFAC',description:'E2E Faculty'});
  expect(duplicateFaculty.status()).toBe(400);
  expect(db("SELECT COUNT(*) FROM faculty WHERE code='DUPFAC'")).toBe('0');
  const invalid=await postApi(request,'lookups/save_event',admin.token,{code:'INVALID',title:'Invalid event',subTitle:'Synthetic',
    imageUrl:'profile.png',description:'Invalid date',location:'Test',active:true,dateAndTime:'2027-02-31 12:30:00'});
  expect(invalid.status()).toBe(400);
  expect(db("SELECT COUNT(*) FROM event WHERE code='INVALID'")).toBe('0');
  const activeWithoutImage=await postApi(request,'lookups/save_news',admin.token,{code:'NOIMAGE',title:'Synthetic news',
    subTitle:'Synthetic',imageUrl:'',description:'Needs an image',active:true});
  expect(activeWithoutImage.status()).toBe(400);
  expect(db("SELECT COUNT(*) FROM news WHERE code='NOIMAGE'")).toBe('0');
  const noRecord=await postApi(request,'lookups/save_news',admin.token,{id:2147483647,code:'INVALID',title:'Synthetic news',
    subTitle:'Synthetic',imageUrl:'profile.png',description:'No such record',active:true});
  expect(noRecord.status()).toBe(400);
  expect(db("SELECT COUNT(*) FROM news WHERE code='INVALID'")).toBe('0');
});
