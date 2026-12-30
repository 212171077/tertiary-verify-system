import { expect, test, type Page } from '@playwright/test';

export const retiredTemplateGroups={
  forms: ['uikit/formlayout','uikit/floatlabel','uikit/invalidstate','uikit/input','uikit/button'],
  data: ['uikit/table','uikit/list','uikit/tree','uikit/panel','uikit/overlay'],
  widgets: ['uikit/media','uikit/message','uikit/misc','uikit/charts','uikit/file','utilities/icons'],
  templates: ['pages/crud','pages/calendar','pages/timeline','pages/invoice','pages/help','pages/empty','documentation','blocks'],
  menus: ['uikit/menu','uikit/menu/personal','uikit/menu/confirmation','uikit/menu/seat','uikit/menu/payment']
};

export async function verifyRetiredRoutes(page: Page, routes: string[]) {
  for(const route of routes){
    await test.step(route,async()=>{
      await page.goto('/#/'+route);
      await expect(page).toHaveURL(/#\/notfound$/);
      await expect(page.getByRole('heading',{name:'Page Not Found',exact:true})).toBeVisible();
    });
  }
}
