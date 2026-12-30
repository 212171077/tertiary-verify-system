import { lookupRow } from '../fixtures/lookup-row';
import { test, expect, open, confirm } from '../fixtures/test';

const cases = [
  {route:'faculties', kind:'faculty', heading:'Faculties', key:'Description', code:'E2EFACD'},
  {route:'events', kind:'event', heading:'Events', key:'Title', code:'EV002'},
  {route:'news', kind:'news', heading:'News', key:'Title', code:'NEWS02'},
] as const;

for (const item of cases) {
  test(item.heading+' can create, edit, cancel and delete with persisted API payload',async({page,signIn,api})=>{
    // Include a genuine prefix and a longer code so whole-row substring
    // matching is ambiguous even after PrimeNG's delayed global filter runs.
    const records=api.lookup[item.route];
    const seed=records[0];
    seed.code=item.kind==='faculty'?'E2EFAC':item.code.slice(0,-1);
    records.push({...seed,id:2,code:item.code+'X',description:'Similar code',title:'Similar code'});
    await signIn();
    await open(page,'pages/lookup/'+item.route);
    const form=page.locator('#mainForm');
    const editorTitle=item.kind==='news'?'news item':item.kind;
    const editorCard=form.locator('..');
    await expect(editorCard.getByRole('heading')).toHaveText('Add '+editorTitle);
    const actions=form.locator('.tv-editor-actions > button');
    await expect(actions).toHaveCount(2);
    const boxes=await actions.evaluateAll(buttons=>buttons.map(button=>button.getBoundingClientRect().toJSON()));
    expect(Math.abs(boxes[0].top-boxes[1].top)).toBeLessThanOrEqual(2);
    expect(boxes[0].right).toBeLessThan(boxes[1].left);
    const submit=form.getByRole('button',{name:'Submit'});
    const row=lookupRow(page,'Code',item.code);
    const similar=lookupRow(page,'Code',item.code+'X');
    await expect(submit).toBeDisabled();
    await form.getByLabel('Code',{exact:true}).fill('   ');
    await form.getByLabel('Description',{exact:true}).fill('Synthetic description');
    await expect(submit).toBeDisabled();
    await form.getByLabel('Code',{exact:true}).fill(item.code);
    if(item.kind!=='faculty'){
      await form.getByLabel('Title',{exact:true}).fill('Synthetic title');
      await form.getByLabel('Subtitle',{exact:true}).fill('Synthetic subtitle');
      if(item.kind==='news') await expect(submit).toBeDisabled();
      await form.getByLabel('Active (visible in the app)').uncheck();
    }
    if(item.kind==='event'){
      await form.getByLabel('Event date and time (server local time)').fill('2027-02-02T12:30');
      await form.getByLabel('Location',{exact:true}).fill('Synthetic venue');
    }
    await expect(submit).toBeEnabled(); // Event and inactive news can be saved without an image.
    if(item.kind!=='faculty') await form.getByLabel('Image reference').fill('profile.png');
    await submit.click();
    await page.getByPlaceholder('Search Keyword').fill(item.code);
    await expect(row).toBeVisible();
    await expect(similar).toBeVisible();
    const create=api.calls.find(c=>c.endpoint==='lookups/save_'+item.kind)?.body;
    expect(create).toMatchObject({id:null,code:item.code,description:'Synthetic description'});
    if(item.kind!=='faculty') expect(create).toMatchObject({title:'Synthetic title',active:false,imageUrl:'profile.png'});
    if(item.kind==='event') expect(create).toMatchObject({dateAndTime:'2027-02-02 12:30:00',location:'Synthetic venue'});
    await row.getByRole('button',{name:'Edit'}).click();
    await expect(editorCard.getByRole('heading')).toHaveText('Edit '+editorTitle);
    await expect(form.getByLabel('Code',{exact:true})).toHaveValue(item.code);
    if(item.kind!=='faculty') await expect(form.getByLabel('Image reference')).toHaveValue('profile.png');
    await form.getByLabel(item.key,{exact:true}).fill('Discarded edit');
    await form.getByRole('button',{name:'Cancel'}).click();
    await expect(editorCard.getByRole('heading')).toHaveText('Add '+editorTitle);
    await expect(form.getByLabel('Code',{exact:true})).toHaveValue('');
    await expect(row.getByText('Discarded edit',{exact:true})).toHaveCount(0);
    await expect(row.getByText(item.kind==='faculty'?'Synthetic description':'Synthetic title',{exact:true})).toBeVisible();
    await row.getByRole('button',{name:'Edit'}).click();
    await form.getByLabel(item.key,{exact:true}).fill('Updated record');
    if(item.kind!=='faculty') await form.getByLabel('Active (visible in the app)').check();
    await submit.click();
    await expect(row.getByText('Updated record',{exact:true})).toBeVisible();
    const update=api.calls.filter(c=>c.endpoint==='lookups/save_'+item.kind)[1]?.body;
    expect(update.id).toBeTruthy();
    if(item.kind!=='faculty') expect(update).toMatchObject({imageUrl:'profile.png',active:true});
    if(item.kind==='event') expect(update.dateAndTime).toBe('2027-02-02 12:30:00');
    await row.getByRole('button',{name:'Delete'}).click();
    await expect(page.locator('.p-confirmpopup:visible')).toHaveCount(1);
    await page.locator('.p-confirmpopup:visible').getByRole('button',{name:'No'}).click();
    await expect(page.locator('.p-confirmpopup:visible')).toHaveCount(0);
    await expect(row).toBeVisible();
    expect(api.calls.filter(c=>c.endpoint.startsWith('lookups/delete_'+item.kind+'/'))).toHaveLength(0);
    await row.getByRole('button',{name:'Delete'}).click();
    await confirm(page);
    const toasts=page.locator('.p-toast-message');
    await expect(toasts.filter({hasText:'deleted successfully.'})).toBeVisible();
    await expect(toasts).toHaveCount(1,{timeout:500});
    await expect(toasts).not.toContainText('saved successfully');
    await expect(row).toHaveCount(0);
    expect(api.calls.filter(c=>c.endpoint.startsWith('lookups/delete_'+item.kind+'/'))).toHaveLength(1);
    await expect(similar).toBeVisible();
    await page.getByPlaceholder('Search Keyword').clear();
    await expect(lookupRow(page,'Code',seed.code)).toBeVisible();
    expect(api.lookup[item.route].map(record=>record.code).sort()).toEqual([seed.code,item.code+'X'].sort());
  });
}

test('faculty table supports sorting, paging, empty results and recovery from API errors',async({page,signIn,api})=>{
  api.lookup.faculties=Array.from({length:12},(_,i)=>({id:i+1,code:'F'+String(i+1).padStart(2,'0'),description:'Faculty '+String(12-i).padStart(2,'0')}));
  api.errors.set('lookups/find_all_faculties',{status:503,body:{message:'Temporarily unavailable'}});
  await signIn();
  await open(page,'pages/lookup/faculties');
  await expect(page.getByRole('alert')).toContainText('Temporarily unavailable');
  api.errors.delete('lookups/find_all_faculties');
  await page.getByRole('button',{name:'Retry'}).click();
  await expect(page.locator('tbody tr')).toHaveCount(5);
  const first=page.locator('tbody tr').first();
  await expect(first).toContainText('Faculty 12');
  await page.getByRole('columnheader',{name:'Description'}).click();
  await expect(first).toContainText('Faculty 01');
  await page.getByRole('button',{name:'Next Page'}).click();
  await expect(first).toContainText('Faculty 06');
  await page.getByPlaceholder('Search Keyword').fill('does-not-exist');
  await expect(page.getByText('No data found.')).toBeVisible();
  await page.getByRole('button',{name:'Clear',exact:true}).click();
  await expect(page.locator('tbody tr')).toHaveCount(5);
  await page.getByPlaceholder('Search Keyword').fill('F12');
  const row=lookupRow(page,'Code','F12');
  await row.getByRole('button',{name:'Edit'}).click();
  const form=page.locator('#mainForm');
  await form.getByLabel('Description',{exact:true}).fill('Retained draft');
  api.errors.set('lookups/save_faculty',{status:503,body:{message:'Save unavailable'}});
  await form.getByRole('button',{name:'Submit'}).click();
  await expect(form.getByRole('alert')).toContainText('Save unavailable');
  await expect(form.getByLabel('Description',{exact:true})).toHaveValue('Retained draft');
  api.errors.delete('lookups/save_faculty');
  await form.getByRole('button',{name:'Submit'}).click();
  await expect(row).toContainText('Retained draft');
  const id=api.lookup.faculties.find(f=>f.code==='F12').id;
  api.errors.set('lookups/delete_faculty/'+id,{status:503,body:{message:'Delete unavailable'}});
  await row.getByRole('button',{name:'Delete'}).click();
  await confirm(page);
  await expect(page.getByText('Delete unavailable')).toBeVisible();
  await expect(page.locator('.p-toast-message')).toHaveCount(1,{timeout:500});
  await expect(page.locator('.p-confirmpopup:visible')).toHaveCount(0);
  await expect(row).toBeVisible();
  api.errors.delete('lookups/delete_faculty/'+id);
  await row.getByRole('button',{name:'Delete'}).click();
  await confirm(page);
  await expect(page.locator('.p-toast-message').filter({hasText:'Faculty deleted successfully.'})).toBeVisible();
  await expect(page.locator('.p-toast-message')).toHaveCount(1,{timeout:500});
  await expect(page.locator('.p-toast-message')).not.toContainText('Delete unavailable');
  await expect(row).toHaveCount(0);
});
