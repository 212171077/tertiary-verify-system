import { expect, test, type Page, type Locator } from '@playwright/test';
import { capturePage } from './page-screenshots';
import { lookupSpec } from './data';

// Use a unique document URL so route components re-initialize even when only
// the hash query changes (for example, the two prioritisation variants).
const open = (page: Page, route: string) => page.goto('/?gallery=' + encodeURIComponent(route) + '#/' + route.replace(/^\//, ''));
async function visit(page: Page, route: string, name: string, ready: Locator, endpoint?: string) {
  await test.step(name, async () => {
    if (endpoint) {
      const response = page.waitForResponse(r => new URL(r.url()).pathname.endsWith('/' + endpoint) && r.request().method() === 'GET');
      await open(page, route);
      expect((await response).status(), 'Data loaded for ' + name).toBe(200);
    } else await open(page, route);
    await expect(ready).toBeVisible();
    await expect(page.locator('.p-datatable-mask:visible,.p-datatable-loading-overlay:visible,.p-datatable-loading-icon:visible')).toHaveCount(0);
    await capturePage(page, name);
  });
}

export async function reviewPublicScreens(page: Page) {
  const entries: Array<[string,string,Locator]> = [
    ['login','login',page.getByRole('button',{name:'SIGN IN',exact:true})],
    ['login?dispaly-form=forgot-password','forgot-password',page.locator('#email')],
    ['login?dispaly-form=support','support',page.getByPlaceholder('Full name')],
    ['login?dispaly-form=data-privacy','data-privacy',page.getByRole('heading',{name:'Data Privacy',exact:true})],
    ['access','access-denied',page.getByRole('heading',{name:'Access Denied'})],
    ['error','error',page.getByRole('heading',{name:/Error Occurr?ed/})],
    ['notfound','page-not-found',page.getByRole('heading',{name:'Page Not Found'})],
  ];
  for (const [route,name,ready] of entries) await visit(page,route,name,ready);
}

export async function reviewAdminScreens(page: Page) {
  await expect(page.getByText('REPORTED INSTITUTIONS',{exact:true})).toBeVisible();
  await expect(page.locator('.overview-box-value').first()).not.toHaveText('—');
  await expect(page.locator('.overview-box-value').first()).not.toHaveText('');
  await capturePage(page,'dashboard');
  await visit(page,'pages/profile','my-profile',page.getByRole('heading',{name:'My Profile'}));
  for(const [tooltip,name] of [['Edit profile details','edit-personal-details'],['Update password','update-password']]){
    await page.locator('button[ptooltip="'+tooltip+'"]').click();
    const dialog=page.getByRole('dialog');
    await expect(dialog).toBeVisible();
    await capturePage(page,name);
    await dialog.getByRole('button',{name:'Cancel',exact:true}).click();
    await expect(dialog).toBeHidden();
  }
  await visit(page,'pages/users','user-management',page.getByRole('heading',{name:'User Management'}),'user/find_all_user_details');
  const roles=page.locator('p-table tbody tr button:has(.pi-search-plus)').first();
  await roles.click();
  await expect(page.getByRole('dialog')).toBeVisible();
  await capturePage(page,'user-role-editor');
  await page.getByRole('dialog').getByRole('button',{name:'Close',exact:true}).click();
  await expect(page.getByRole('dialog')).toBeHidden();
  await visit(page,'pages/institution-registration','institution-directory',page.getByRole('heading',{name:'List of Institutions'}),'find_all_institution_details');
  await page.getByRole('button',{name:'ADD INSTITUTION'}).click();
  await expect(page.getByRole('dialog')).toBeVisible();
  await capturePage(page,'register-institution');
  // Navigating to the next screen does not submit or modify this blank form.
  // Page-level report gallery; dialogs are independently exercised by investigation workflow tests.
  await visit(page,'pages/all-reported-institutions','all-reported-institutions',page.getByRole('heading',{name:'All Reported Institutions'}),'find_all_reported_institution');
}

export async function reviewLookupScreens(page: Page) {
  for(const lookup of lookupSpec) {
    await visit(page,'pages/lookup/'+lookup.route,'lookup-'+lookup.route,page.getByRole('heading',{name:lookup.heading,exact:true}),'lookups/find_all_'+lookup.list);
  }
  if(!lookupSpec.some(spec => String(spec.route)==='news')) {
    await visit(page,'pages/lookup/news','lookup-news',page.getByRole('heading',{name:'News',exact:true}).or(page.getByText('news works!',{exact:true})).first());
  }
}

export async function reviewWizardScreens(page:Page, uuid:string, institutionName:string, campus:string, course:string) {
  await visit(page,'pages/manage-institution/institution-details?uuid='+uuid,'institution-details',page.locator('#institutionName'),'find_institution_by_uuid/'+uuid);
  await expect(page.locator('#institutionName')).toHaveValue(institutionName);
  await page.locator('button[label="Next Page"]').click();
  await expect(page.getByText(campus,{exact:true}).first()).toBeVisible();
  await capturePage(page,'institution-addresses');
  await page.locator('button[label="Next Page"]').click();
  await expect(page.getByText('Add course details',{exact:true})).toBeVisible();
  await expect(page.getByText(course,{exact:true}).first()).toBeVisible();
  await capturePage(page,'institution-courses');
  await page.locator('button[label="Next Page"]').click();
  await expect(page.getByRole('heading',{name:'Institution Details',exact:true})).toBeVisible();
  await expect(page.getByText(course,{exact:true}).first()).toBeVisible();
  await capturePage(page,'institution-confirmation');
}

export async function reviewSupervisorScreens(page:Page,uuid:string, institutionName:string, priorityUuid:string) {
  await visit(page,'pages/pending-institutions','pending-approval-list',page.getByRole('heading',{name:'Pending Approval Institutions'}));
  await visit(page,'pages/pending-approval-view?uuid='+uuid,'pending-approval-details',page.getByText(institutionName,{exact:true}).first(),'find_institution_by_uuid/'+uuid);
  for (const action of ['prioritise','deprioritise']) {
    const title=action==='prioritise'?'Prioritise Institution':'De-prioritise Institution';
    await visit(page,'pages/institution-prioritisation?uuid='+priorityUuid+'&action='+action,'institution-'+action,page.getByRole('heading',{name:title,exact:true}),'find_institution_by_uuid/'+priorityUuid);
  }
}
export async function reviewInvestigatorScreens(page:Page) {
  await visit(page,'pages/my-reported-institutions','my-reported-institutions',page.getByRole('heading',{name:'My Reported Institutions'}));
}
export const templateRouteGroups={
  forms: ['uikit/formlayout','uikit/floatlabel','uikit/invalidstate','uikit/input','uikit/button'],
  data: ['uikit/table','uikit/list','uikit/tree','uikit/panel','uikit/overlay'],
  widgets: ['uikit/media','uikit/message','uikit/misc','uikit/charts','uikit/file','utilities/icons'],
  templates: ['pages/crud','pages/calendar','pages/timeline','pages/invoice','pages/help','pages/empty','documentation','blocks'],
  menus: ['uikit/menu/personal','uikit/menu/confirmation','uikit/menu/seat','uikit/menu/payment'],
};
export async function reviewTemplateScreens(page:Page,routes:string[]){
  for(const route of routes) await test.step(route,async()=>{
    await open(page,route);
    await expect(page).toHaveURL(new RegExp(route+'$'));
    await expect(page.locator('.layout-main > .layout-content,.layout-main .layout-content').first()).toBeVisible();
    if(route==='blocks') await expect(page.getByText('Card Title',{exact:true}).first()).toBeVisible();
    else await expect(page.locator('.layout-main .card').first()).toBeVisible();
    await capturePage(page,'template-'+route.replaceAll('/','-'));
  });
}
