import { retiredTemplateGroups, verifyRetiredRoutes } from '../fixtures/retired-routes';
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
    await page.getByRole('button',{name:'Go to login',exact:true}).click();
    await expect(page.getByRole('button',{name:'SIGN IN'})).toBeVisible();
  });
}
// Removed Roma demo URLs must not expose placeholder or sample data.
for (const [group,routes] of Object.entries(retiredTemplateGroups)) {
  test('retired template routes are unavailable: '+group,async({page,signIn})=>{
    await signIn();
    await verifyRetiredRoutes(page,routes);
  });
}

for (const [route, heading, code] of [
  ['access','Access Denied','403'],
  ['notfound','Page Not Found','404'],
  ['error','Error Occurred','!'],
]) {
  test(route+' has responsive exception layout and working support navigation',async({page},info)=>{
    await open(page,route);
    await expect(page.locator('.tv-exception-header .tv-exception-label')).toHaveText('Education portal');
    await expect(page.getByRole('link',{name:'Data privacy',exact:true})).toHaveCount(0);
    const main = page.getByRole('main');
    await expect(main.getByRole('heading',{name:heading,exact:true})).toBeVisible();
    await expect(main.locator('.tv-exception-code')).toHaveText(code);
    const geometry = await main.evaluate(el=>{
      const content = el.querySelector('.tv-exception-content')!.getBoundingClientRect();
      const art = el.querySelector('.tv-exception-art')!.getBoundingClientRect();
      return { viewport:innerWidth, scroll:document.documentElement.scrollWidth, content:{left:content.left,right:content.right,top:content.top}, art:{left:art.left,right:art.right,bottom:art.bottom} };
    });
    expect(geometry.scroll).toBeLessThanOrEqual(geometry.viewport+1);
    if (geometry.viewport<=640) expect(geometry.art.bottom).toBeLessThanOrEqual(geometry.content.top+1);
    else expect(geometry.content.right).toBeLessThanOrEqual(geometry.art.left+1);
    await info.attach('exception-'+route,{body:await page.screenshot({fullPage:true,scale:'css'}),contentType:'image/png'});
    await main.getByRole('link',{name:'Contact support'}).click();
    await expect(page.getByPlaceholder('Full name')).toBeVisible();
  });
}
test('not-found dashboard action preserves authentication guard',async({page,signIn})=>{
  await open(page,'notfound');
  await page.getByRole('button',{name:'Go to Dashboard'}).click();
  await expect(page.getByRole('button',{name:'SIGN IN'})).toBeVisible();
  await signIn();
  await open(page,'notfound');
  await page.getByRole('button',{name:'Go to Dashboard'}).click();
  await expect(page.getByText('REPORTED INSTITUTIONS',{exact:true})).toBeVisible();
});
