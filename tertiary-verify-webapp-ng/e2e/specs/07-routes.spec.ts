import { templateRouteGroups,reviewTemplateScreens } from '../fixtures/gallery-routes';
import { test, expect, open } from '../fixtures/test';

test('unauthenticated browser redirects to login',async({page,api})=>{
  await open(page,'pages/users');
  await expect(page.getByRole('button',{name:'SIGN IN'})).toBeVisible();
  expect(api.calls.filter(c=>c.endpoint==='user/find_all_user_details' && c.method==='GET')).toHaveLength(0);
});
for (const [route, heading] of [['error','Error Occurred'],['access','Access Denied']]) {
  test(route+' screen can return to login',async({page})=>{
    await open(page,route);
    await expect(page.getByRole('heading',{name:heading})).toBeVisible();
    await page.getByRole('button',{name:'GO TO LOGIN'}).click();
    await expect(page.getByRole('button',{name:'SIGN IN'})).toBeVisible();
  });
}
// Legacy template examples are routed pages as well; retain visual coverage.
for (const [group,routes] of Object.entries(templateRouteGroups)) {
  test('legacy template routes: '+group,async({page,signIn})=>{
    test.setTimeout(120000);
    await signIn();
    await reviewTemplateScreens(page,routes);
  });
}
