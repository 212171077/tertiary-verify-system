import { test } from '../fixtures/test';
import { reviewPublicScreens, reviewAdminScreens, reviewLookupScreens, reviewWizardScreens, reviewSupervisorScreens, reviewInvestigatorScreens } from '../fixtures/gallery-routes';
test('gallery: public login, recovery, support, privacy and exception pages',async({page})=>{test.setTimeout(90000);await reviewPublicScreens(page);});
test('gallery: administrator dashboard, profile, users, institutions and reports',async({page,signIn})=>{test.setTimeout(120000);await signIn();await reviewAdminScreens(page);});
test('gallery: every lookup page',async({page,signIn})=>{test.setTimeout(120000);await signIn();await reviewLookupScreens(page);});
test('gallery: all institution wizard pages',async({page,signIn})=>{test.setTimeout(90000);await signIn();await reviewWizardScreens(page,'test-institution','Test College Alpha','10 Test Road','Test Computing');});
test('gallery: supervisor pages and priority decisions',async({page,signIn})=>{test.setTimeout(90000);await signIn('SPVS');await reviewSupervisorScreens(page,'test-institution','Test College Alpha','test-institution');});
test('gallery: investigator assigned reports',async({page,signIn})=>{await signIn('INV');await reviewInvestigatorScreens(page);});
