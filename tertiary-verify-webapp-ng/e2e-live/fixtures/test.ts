import { capturePage } from '../../e2e/fixtures/page-screenshots';
import { test as base, expect, Page, APIRequestContext, TestInfo } from '@playwright/test';
import { db, environment, sql } from './guard';

export const password = 'E2ePassword123@';
export const email = (alias: string) => alias.includes('@') ? alias : alias + '@example.invalid';
const prefix = '/api/tertiary_verify/';
export const test = base.extend<{ signIn: (username: string, pass?: string) => Promise<void> }>({
  page: async ({page,context}, use, info) => {
    const {base: origin} = environment();
    const errors: string[] = [];
    const serverErrors: string[] = [];
    const external: string[] = [];
    await context.route('**/*', route => {
      const url=new URL(route.request().url());
      if (url.origin===origin || ['data:','blob:'].includes(url.protocol)) return route.continue();
      // Fail closed even if Angular's E2E config accidentally points at production.
      external.push(url.origin === origin ? url.pathname : url.origin);
      return route.abort('blockedbyclient');
    });
    page.on('pageerror', e => errors.push(e.message));
    // Angular's ErrorHandler reports runtime errors to console instead of always throwing pageerror.
    page.on('console', message => {
      if (message.type() === 'error' && /\bNG\d{4,5}\b/.test(message.text())) errors.push(message.text());
    });
    page.on('response', r => {
      if (r.url().startsWith(origin+prefix) && r.status()>=500) serverErrors.push(r.status()+' '+new URL(r.url()).pathname);
    });
    await use(page);
    // Keep a final review screenshot even for tests that do not explicitly attach one.
    // Explicit gallery tests assert all individual screens; teardown capture must not mask genuine failures.
    if (!page.isClosed()) {
      try { await capturePage(page, 'final-page', info); }
      catch (error) { await info.attach('final screenshot unavailable', { body: String(error), contentType: 'text/plain' }); }
    }
    await info.attach('diagnostics',{body:JSON.stringify({errors,serverErrors,blockedExternalOrigins:[...new Set(external)]},null,2),contentType:'application/json'});
    expect(errors,'Uncaught browser errors').toEqual([]);
    expect(serverErrors,'Unexpected API 5xx errors').toEqual([]);
  },
  signIn: async ({page}, use) => {
    await use(async (username, pass=password) => {
      await page.goto('/#/login');
      await page.locator('#input').fill(email(username));
      await page.locator('input[type=password]').fill(pass);
      await page.locator('input[type=password]').press('Tab');
      await page.getByRole('button',{name:'SIGN IN'}).click();
      await expect(page.getByText('REPORTED INSTITUTIONS',{exact:true})).toBeVisible();
    });
  },
});
export {expect, db, sql};
export async function open(page:Page, route:string) {await page.goto('/#/'+route.replace(/^\//,''));}
export async function screenshot(page:Page, name:string, info:TestInfo) {
  await capturePage(page,name,info);
}
export async function select(page:Page, locator:string, name:string) {
  await page.locator(locator).getByRole('combobox').click();
  await page.getByRole('option',{name,exact:true}).click();
}
export async function confirm(page:Page, keyboard=false) {
  const yes=page.locator('.p-confirmpopup:visible, .p-confirmdialog:visible').last().getByRole('button',{name:'Yes'});
  await expect(yes).toBeVisible();
  await yes.click();
}
export async function loginApi(request:APIRequestContext, username:string, pass=password) {
  const r=await request.post(prefix+'auth/login',{data:{username:email(username),password:pass}});
  expect(r.status()).toBe(200); const body=await r.json();
  expect(body.token).toBeTruthy(); return body;
}
export async function getApi(request:APIRequestContext, endpoint:string, token:string) {
  const r=await request.get(prefix+endpoint,{headers:{Authorization:'Bearer '+token}});
  expect(r.status()).toBe(200); return r.json();
}
export async function postApi(request:APIRequestContext, endpoint:string, token:string, data:unknown) {
  return request.post(prefix+endpoint,{headers:{Authorization:'Bearer '+token},data});
}
export async function mailCount(recipient:string,subject:string,contains?:string) {
  const {mail}=environment();
  const r=await fetch(mail+'/api/v1/messages',{redirect:'error',signal:AbortSignal.timeout(5000)});
  if(!r.ok) throw Error('Mailpit returned '+r.status);
  const messages=(await r.json()).messages||[];
  const candidates=messages.filter((m:any)=>m.Subject===subject && (m.To||[]).some((to:any)=>to.Address===recipient));
  if(!contains) return candidates.length;
  let count=0;
  for(const m of candidates){
    const msg=await fetch(mail+'/api/v1/message/'+encodeURIComponent(m.ID),{redirect:'error',signal:AbortSignal.timeout(5000)});
    if(!msg.ok) throw Error('Failed reading test mail');
    const body=await msg.json();
    if ((body.HTML||'').includes(contains)||(body.Text||'').includes(contains)) count++;
  }
  return count;
}
export async function findMail(recipient:string, subject:string) {
  const {mail}=environment();
  const r=await fetch(mail+'/api/v1/messages',{redirect:'error',signal:AbortSignal.timeout(5000)});
  if(!r.ok) throw Error('Mailpit returned '+r.status);
  const m=((await r.json()).messages||[]).find((m:any)=>m.Subject===subject && (m.To||[]).some((to:any)=>to.Address===recipient));
  if(!m) return null;
  const msg=await fetch(mail+'/api/v1/message/'+encodeURIComponent(m.ID),{redirect:'error',signal:AbortSignal.timeout(5000)});
  if(!msg.ok) throw Error('Failed reading test mail');
  return msg.json();
}
