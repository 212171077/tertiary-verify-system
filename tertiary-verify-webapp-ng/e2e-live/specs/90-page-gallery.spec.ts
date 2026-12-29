import { test } from '../fixtures/test';
import { reviewPublicScreens, reviewAdminScreens, reviewLookupScreens, reviewWizardScreens, reviewSupervisorScreens, reviewInvestigatorScreens, templateRouteGroups, reviewTemplateScreens } from '../../e2e/fixtures/gallery-routes';
test('gallery: public login, recovery, support, privacy and exception pages',async({page})=>{test.setTimeout(120000);await reviewPublicScreens(page);});
test('gallery: administrator dashboard, profile, users, institutions and reports',async({page,signIn})=>{test.setTimeout(120000);await signIn('admin');await reviewAdminScreens(page);});
test('gallery: every lookup page',async({page,signIn})=>{test.setTimeout(120000);await signIn('admin');await reviewLookupScreens(page);});
test('gallery: all institution wizard pages',async({page,signIn})=>{test.setTimeout(120000);await signIn('admin');await reviewWizardScreens(page,'e2e-gallery-pending','E2E Gallery College','12 Gallery Road','Test Computing');});
test('gallery: supervisor pages and priority decisions',async({page,signIn},info)=>{test.setTimeout(120000);await signIn('supervisor');await reviewSupervisorScreens(page,'e2e-gallery-pending','E2E Gallery College','e2e-'+info.project.name+'-prioritise');});
test('gallery: investigator assigned reports',async({page,signIn})=>{await signIn('investigator');await reviewInvestigatorScreens(page);});
for(const [group,routes] of Object.entries(templateRouteGroups)) {
  test('gallery: template routes '+group,async({page,signIn})=>{test.setTimeout(120000);await signIn('admin');await reviewTemplateScreens(page,routes);});
}
