import { lookupRow } from '../fixtures/lookup-row';
import { lookupSpec } from '../fixtures/data';
import { test, expect, open, confirm, screenshot } from '../fixtures/test';

const editorName = (route:string) => ({'app-config':'application configuration','cities':'city','courses':'course','course-levels':'course level','course-types':'course type','events':'event','faculties':'faculty','genders':'gender','institution-types':'institution type','news':'news item','provinces':'province','reject-reasons':'reject reason','titles':'title'}[route]);

for (const spec of lookupSpec) {
  const column=spec.route==='app-config'?'Code':spec.route==='genders'?'Gender Name':
    ['faculties','events','news'].includes(spec.route)?'Description / Title':'Description';
  test(spec.heading + ' list and filter', async ({ page, signIn }) => {
    await signIn();
    await open(page, 'pages/lookup/' + spec.route);
    const listHeading=page.getByRole('heading', { name: spec.heading, exact: true });
    const editorHeading=page.getByRole('heading', { name: 'Add '+editorName(spec.route), exact:true });
    await expect(listHeading).toBeVisible();
    await expect(editorHeading).toBeVisible();
    const card=editorHeading.locator('..');
    await expect(card.getByRole('heading')).toHaveCount(1);
    await expect(card.locator('.p-panel-header')).toHaveCount(0);
    await expect(listHeading.locator('..').getByRole('heading')).toHaveCount(1);
    await expect(page.locator('p-toast')).toHaveCount(1);
    const row = lookupRow(page,column,Object.values(spec.fields)[0]);
    await expect(row).toBeVisible();
    const search = page.getByPlaceholder('Search Keyword');
    await search.fill('no-match-test');
    await expect(row).toHaveCount(0);
    await search.clear();
    await expect(row).toBeVisible();
  });
  if ('save' in spec && !['events','faculties','news'].includes(spec.route)) test(spec.heading + ' create, edit and delete with confirmation', async ({ page, signIn, api }, info) => {
    await signIn();
    await open(page, 'pages/lookup/' + spec.route);
    const form = page.locator('#mainForm');
    const submit = form.getByRole('button', { name: 'Submit' });
    await expect(submit).toBeDisabled();
    const fields = form.locator('input[pinputtext]');
    const values = Object.entries(spec.fields).map(([k, v]) => k === 'code' ? 'E2E' : v + ' Added');
    for (let i = 0; i < values.length; i++) await fields.nth(i).fill(values[i]);
    if ('dropdowns' in spec) {
      for (let i = 0; i < spec.dropdowns.length; i++) {
        await form.locator('p-select').nth(i).click();
        await page.getByRole('option', { name: spec.dropdowns[i], exact: true }).click();
      }
    }
    await submit.click();
    let row = lookupRow(page,column,values[0]);
    await expect(row).toBeVisible();
    expect(api.calls.some(c => c.endpoint === 'lookups/save_' + spec.save && c.method === 'POST')).toBe(true);
    await row.locator('button:has(.pi-database)').click();
    await expect(form.getByRole('heading',{name:'Edit '+editorName(spec.route),exact:true})).toBeVisible();
    const updated = values[0] + ' Edit';
    await fields.first().fill(updated);
    await submit.click();
    if (spec.route === 'titles') await screenshot(page, 'lookup-title', info);
    row = lookupRow(page,column,updated);
    await expect(row).toBeVisible();
    await expect(form.getByRole('heading',{name:'Add '+editorName(spec.route),exact:true})).toBeVisible();
    await row.locator('button:has(.pi-trash)').click();
    await page.locator('.p-confirmpopup:visible').last().getByRole('button', { name: 'No' }).click();
    await expect(row).toBeVisible();
    await expect(page.locator('.p-confirmpopup:visible')).toHaveCount(0);
    // Cancellation must preserve the row and allow the next confirmation without reloading.
    await row.locator('button:has(.pi-trash)').click();
    await confirm(page);
    const toasts = page.locator('.p-toast-message');
    await expect(toasts.filter({hasText:'The record has been deleted.'})).toBeVisible();
    await expect(toasts).toHaveCount(1, {timeout:500});
    await expect(toasts).not.toContainText('saved successfully');
    await expect(row).toHaveCount(0);
    expect(api.calls.filter(c => c.endpoint.startsWith('lookups/delete_' + spec.del + '/'))).toHaveLength(1);
  });
}

test('Titles save and edit show one notification, with later feedback still available', async ({page, signIn, api}, info) => {
  await signIn();
  await open(page, 'pages/lookup/titles');
  const form = page.locator('#mainForm');
  const fields = form.locator('input[pinputtext]');
  const submit = form.getByRole('button', {name:'Submit'});
  const toasts = page.locator('.p-toast-message');
  await fields.nth(0).fill('Notification title');
  await fields.nth(1).fill('NOT');
  await submit.click();
  let row = lookupRow(page,'Description','Notification title');
  await expect(row).toBeVisible();
  await expect(toasts).toHaveCount(1);
  await row.locator('button:has(.pi-database)').click();
  await fields.first().fill('Notification title updated');
  await submit.click();
  row = lookupRow(page,'Description','Notification title updated');
  await expect(row).toBeVisible();
  expect(api.calls.filter(c=>c.endpoint==='lookups/save_title')).toHaveLength(2);
  await expect(toasts).toHaveCount(1, {timeout: 500});
  await expect(toasts).toContainText('Title saved successfully');
  await screenshot(page, 'single-title-notification', info);

  // Dismissing a toast must not suppress subsequent feedback with the same text.
  if (await toasts.count()) await toasts.locator('.p-toast-close-button').click();
  await expect(toasts).toHaveCount(0);
  await row.locator('button:has(.pi-database)').click();
  await fields.first().fill('Notification title final');
  await submit.click();
  await expect(lookupRow(page,'Description','Notification title final')).toBeVisible();
  await expect(toasts).toHaveCount(1);
  await expect(toasts).toContainText('Title saved successfully');
});

test('Titles repeated and distinct errors replace the previous notification', async ({page, signIn, api}) => {
  await signIn();
  await open(page, 'pages/lookup/titles');
  const form = page.locator('#mainForm');
  const submit = form.getByRole('button', {name:'Submit'});
  const toasts = page.locator('.p-toast-message');
  await form.locator('input[pinputtext]').nth(0).fill('Notification error');
  await form.locator('input[pinputtext]').nth(1).fill('ERR');
  api.errors.set('lookups/save_title', {status:400,body:{message:'Title already exists'}});
  await submit.click();
  await expect(toasts).toHaveText(/Title already exists/);
  // Wait for the second response, then allow Angular to render it before checking duplicates.
  await Promise.all([page.waitForResponse(r=>r.url().endsWith('/lookups/save_title') && r.status()===400),submit.click()]);
  await page.evaluate(()=>new Promise<void>(resolve=>requestAnimationFrame(()=>requestAnimationFrame(()=>resolve()))));
  expect(await toasts.filter({hasText:'Title already exists'}).count()).toBe(1);
  api.errors.set('lookups/save_title', {status:400,body:{message:'Code already exists'}});
  await submit.click();
  await expect(toasts.filter({hasText:'Code already exists'})).toHaveCount(1);
  await expect(toasts).toHaveCount(1, {timeout: 500});
  await expect(toasts.filter({hasText:'Title already exists'})).toHaveCount(0);
});

test('Application configurations delete replaces the still-visible save notification', async ({page, signIn, api}, info) => {
  await signIn();
  await open(page, 'pages/lookup/app-config');
  const form = page.locator('#mainForm');
  const toasts = page.locator('.p-toast-message');
  const fields = form.locator('input[pinputtext]');
  await fields.nth(0).fill('TOAST');
  await fields.nth(1).fill('Notification check');
  await form.getByRole('button', {name:'Submit'}).click();
  const row = lookupRow(page,'Code','TOAST');
  await expect(row).toBeVisible();
  await expect(toasts).toHaveCount(1);
  await expect(toasts).toContainText('App config saved successfully');
  await row.locator('button:has(.pi-trash)').click();
  await expect(toasts).toContainText('App config saved successfully');
  await confirm(page);
  await expect(toasts.filter({hasText:'The record has been deleted.'})).toBeVisible();
  await expect(toasts).toHaveCount(1, {timeout:500});
  await expect(toasts).not.toContainText('App config saved successfully');
  await expect(row).toHaveCount(0);
  expect(api.calls.filter(c=>c.endpoint.startsWith('lookups/delete_app_config/'))).toHaveLength(1);
  await screenshot(page, 'single-delete-notification', info);
  await toasts.locator('.p-toast-close-button').click();
  await expect(toasts).toHaveCount(0);
});
