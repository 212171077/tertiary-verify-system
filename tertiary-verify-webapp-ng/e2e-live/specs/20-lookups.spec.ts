import { lookupRow } from '../../e2e/fixtures/lookup-row';
import { test, expect, open, confirm, db, sql, screenshot } from '../fixtures/test';

const editors = [
  { route:'app-config', heading:'Application Configurations', table:'app_config', key:'code', fields:['code','value'] },
  { route:'cities', heading:'Cities', table:'city', key:'description', fields:['description'], choices:['Test Province'] },
  { route:'courses', heading:'Courses', table:'course', key:'description', fields:['description'], choices:['Test Course Type','Test Level'] },
  { route:'course-levels', heading:'Course Levels', table:'course_level', key:'description', fields:['description'] },
  { route:'course-types', heading:'Course Types', table:'course_type', key:'description', fields:['description'] },
  { route:'genders', heading:'Genders', table:'gender', key:'gender_name', fields:['genderName','code'] },
  { route:'institution-types', heading:'Type of Institutions', table:'institution_type', key:'description', fields:['description'] },
  { route:'provinces', heading:'Provinces', table:'province', key:'description', fields:['description','code'] },
  { route:'reject-reasons', heading:'Reject Reasons', table:'reject_reason', key:'description', fields:['description','detailInfo'] },
  { route:'titles', heading:'Titles', table:'title', key:'description', fields:['description','code'] },
] as const;

for(const spec of editors) {
  test(spec.heading+' persists create, update and soft-delete in MySQL',async({page,signIn},info)=>{
    const tag=info.project.name==='desktop'?'D':'M';
    // Fixed per-project test keys, in an entirely new schema on every run.
    const name=spec.key==='code'?'E2ECFG'+tag:spec.key==='gender_name'?'E2EG'+tag:'E2E '+spec.heading+' '+tag;
    const revised=name+'X';
    const column=spec.key==='code'?'Code':spec.key==='gender_name'?'Gender Name':'Description';
    const values=spec.fields.map((field,i)=>i===0?name:field==='code'?'E2E'+tag:'Synthetic value');
    await signIn('admin');
    await open(page,'pages/lookup/'+spec.route);
    await expect(page.getByRole('heading',{name:spec.heading,exact:true})).toBeVisible();
    await expect(page.locator('p-toast')).toHaveCount(1);
    const form=page.locator('#mainForm');
    const submit=form.getByRole('button',{name:'Submit'});
    await expect(submit).toBeDisabled();
    const inputs=form.locator('input[pinputtext]');
    for(let i=0;i<values.length;i++) await inputs.nth(i).fill(values[i]);
    if('choices' in spec) for(let i=0;i<spec.choices.length;i++){
      await form.locator('p-select').nth(i).click();
      await page.getByRole('option',{name:spec.choices[i],exact:true}).click();
    }
    await submit.click();
    const success=page.locator('.p-toast-message').filter({hasText:'Success'});
    await expect(success).toBeVisible();
    expect(await success.count()).toBe(1);
    if(spec.route==='titles') await expect(success).toContainText('Title saved successfully');
    const search=page.getByPlaceholder('Search Keyword');
    await search.fill(name);
    let row=lookupRow(page,column,name);
    await expect(row).toBeVisible();
    await expect.poll(()=>db("SELECT COUNT(*) FROM "+spec.table+" WHERE "+spec.key+"="+sql(name)+" AND deleted=0")).toBe('1');
    await row.locator('button:has(.pi-database)').click();
    await inputs.first().fill(revised);
    await submit.click();
    await search.fill(revised);
    row=lookupRow(page,column,revised);
    await expect(row).toBeVisible();
    expect(await success.count()).toBeLessThanOrEqual(1);
    await expect.poll(()=>db("SELECT COUNT(*) FROM "+spec.table+" WHERE "+spec.key+"="+sql(revised)+" AND deleted=0")).toBe('1');
    expect(db("SELECT COUNT(*) FROM "+spec.table+" WHERE "+spec.key+"="+sql(name)+" AND deleted=0")).toBe('0');
    if(spec.route==='titles') await screenshot(page,'live-lookup',info);
    // Confirm a real soft-delete from the loaded table.
    await row.locator('button:has(.pi-trash)').click();
    await confirm(page);
    const toasts=page.locator('.p-toast-message');
    await expect(toasts.filter({hasText:'The record has been deleted.'})).toBeVisible();
    await expect(toasts).toHaveCount(1, {timeout:500});
    await expect(success).toHaveCount(0);
    if(spec.route==='app-config') await screenshot(page,'single-live-delete-notification',info);
    await expect(row).toHaveCount(0);
    await expect.poll(()=>db("SELECT COUNT(*) FROM "+spec.table+" WHERE "+spec.key+"="+sql(revised)+" AND deleted=1")).toBe('1');
  });
}
for(const entry of [{route:'events',name:'E2E Open Day'},{route:'faculties',name:'E2E Faculty'}]){
  test(entry.route+' loads seeded records from real service',async({page,signIn})=>{
    await signIn('admin');await open(page,'pages/lookup/'+entry.route);
    await expect(lookupRow(page,'Description / Title',entry.name)).toBeVisible();
  });
}
