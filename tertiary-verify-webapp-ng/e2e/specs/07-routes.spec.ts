import { test, expect, open } from '../fixtures/test';

test('unauthenticated browser redirects to login',async({page,api})=>{
  await open(page,'pages/users');
  await expect(page.getByRole('button',{name:'SIGN IN'})).toBeVisible();
  expect(api.calls.filter(c=>c.endpoint==='user/find_all_user_details' && c.method==='GET')).toHaveLength(0);
});
for (const [route, heading] of [['error','Error Occured'],['access','Access Denied']]) {
  test(route+' screen can return to login',async({page})=>{
    await open(page,route);
    await expect(page.getByRole('heading',{name:heading})).toBeVisible();
    await page.getByRole('button',{name:'GO TO LOGIN'}).click();
    await expect(page.getByRole('button',{name:'SIGN IN'})).toBeVisible();
  });
}
// Theme/template routes are not business workflows, but remain routable in app-routing.module.ts.
for (const [group,routes] of Object.entries({
  forms: ['uikit/formlayout','uikit/floatlabel','uikit/invalidstate','uikit/input','uikit/button'],
  data: ['uikit/table','uikit/list','uikit/tree','uikit/panel','uikit/overlay'],
  widgets: ['uikit/media','uikit/message','uikit/misc','uikit/charts','uikit/file','utilities/icons'],
  templates: ['pages/crud','pages/calendar','pages/timeline','pages/invoice','pages/help','pages/empty','documentation','blocks'],
  menus: ['uikit/menu/personal','uikit/menu/confirmation','uikit/menu/seat','uikit/menu/payment'],
})) {
  test('legacy template routes: '+group,async({page,signIn})=>{
    test.setTimeout(90000);
    await signIn();
    for(const route of routes) await test.step(route,async()=>{
      await open(page,route);
      await expect(page).toHaveURL(new RegExp(route+'$'));
      await expect(page.locator('.layout-main > .layout-content, .layout-main .layout-content').first()).toBeVisible();
      if (route === 'blocks') await expect(page.getByText('Card Title', { exact: true }).first()).toBeVisible();
      else await expect(page.locator('.layout-main .card').first()).toBeVisible();
    });
  });
}
