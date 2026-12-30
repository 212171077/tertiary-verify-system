import { retiredTemplateGroups, verifyRetiredRoutes } from '../../e2e/fixtures/retired-routes';
import { test } from '../fixtures/test';
import { reviewPublicScreens, reviewAdminScreens, reviewLookupScreens, reviewWizardScreens, reviewSupervisorScreens, reviewInvestigatorScreens } from '../../e2e/fixtures/gallery-routes';
test('gallery: public login, recovery, support, privacy and exception pages',async({page})=>{test.setTimeout(120000);await reviewPublicScreens(page);});
test('gallery: administrator dashboard, profile, users, institutions and reports',async({page,signIn})=>{test.setTimeout(120000);await signIn('admin');await reviewAdminScreens(page);});
test('gallery: every lookup page',async({page,signIn})=>{test.setTimeout(120000);await signIn('admin');await reviewLookupScreens(page);});
test('gallery: all institution wizard pages',async({page,signIn})=>{test.setTimeout(120000);await signIn('admin');await reviewWizardScreens(page,'e2e-gallery-pending','E2E Gallery College','12 Gallery Road','Test Computing');});
test('gallery: supervisor pages and priority decisions',async({page,signIn},info)=>{test.setTimeout(120000);await signIn('supervisor');await reviewSupervisorScreens(page,'e2e-gallery-pending','E2E Gallery College','e2e-'+info.project.name+'-prioritise');});
test('gallery: investigator assigned reports',async({page,signIn})=>{await signIn('investigator');await reviewInvestigatorScreens(page);});
for(const [group,routes] of Object.entries(retiredTemplateGroups)) {
  test('retired template routes remain unavailable: '+group,async({page,signIn})=>{await signIn('admin');await verifyRetiredRoutes(page,routes);});
}
