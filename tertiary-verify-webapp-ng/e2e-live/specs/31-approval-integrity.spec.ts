import { test, expect, db, sql, loginApi, getApi, postApi, mailCount, open, screenshot } from '../fixtures/test';
import { APIRequestContext } from '@playwright/test';
import { environment } from '../fixtures/guard';

type Session = {id:number,token:string};
const status = (id:number) => db('SELECT status FROM institution WHERE id='+id);
const priority = (id:number) => db('SELECT COUNT(*) FROM institution WHERE id='+id+' AND prioritize = TRUE');
const uuid = (id:number) => db('SELECT uuid FROM institution WHERE id='+id);
const invalid = (code:number) => expect([400,403,409]).toContain(code);
const fields = (ref:string, actor:Session) => ({
  creatorUserID:actor.id,institutionName:'E2E '+ref,accreditationNumber:ref,
  contactNumber:'0110000000',alternativeContactNumber:'0710000000',
  email:ref.toLowerCase()+'@example.invalid',institutionType:'Test College',
});
async function complete(request:APIRequestContext, actor:Session, ref:string) {
  const payload=fields(ref,actor);
  expect((await postApi(request,'register_institution',actor.token,payload)).status()).toBe(200);
  await expect.poll(()=>db('SELECT COUNT(*) FROM institution WHERE accreditation_number='+sql(ref))).toBe('1');
  const id=Number(db('SELECT id FROM institution WHERE accreditation_number='+sql(ref)));
  expect((await postApi(request,'save_institution_address',actor.token,{
    institutionId:id,addressLine1:'30 Test Road',addressLine2:'Main Campus',province:'Test Province',city:'Test City',code:'1234'
  })).status()).toBe(200);
  const addressId=Number(db('SELECT id FROM address WHERE institution_id='+id));
  const courseId=Number(db("SELECT id FROM course WHERE description='Test Computing'"));
  expect((await postApi(request,'save_institution_course',actor.token,{institutionId:id,courseId,addressIdList:[addressId]})).status()).toBe(200);
  expect((await postApi(request,'confirm_institution_details',actor.token,{institutionId:id,userId:actor.id})).status()).toBe(200);
  expect(status(id)).toBe('2');
  return {id,payload};
}
async function accredited(request:APIRequestContext,id:number) {
  const result=await request.get('/api/tertiary_verify/find_accredited_institutions');
  expect(result.status()).toBe(200);
  return (await result.json()).some((i:any)=>i.id===id);
}

test('invalid review reasons, impersonation and replay never mutate pending institution; real correction is independently reapproved',async({request,page,signIn},info)=>{
  test.setTimeout(180_000);
  const admin=await loginApi(request,'admin');
  const supervisor=await loginApi(request,'supervisor');
  const worker=await loginApi(request,'worker');
  const ref='E2E-INTEGRITY-'+info.project.name;
  const {id,payload}=await complete(request,admin,ref);
  const reasonId=Number(db("SELECT id FROM reject_reason WHERE description='Test missing documents'"));
  const reject=(reasonIds:number[], token=supervisor.token, userId=supervisor.id) =>
    postApi(request,'reject_institution',token,{institutionId:id,userId,rejectReasonIdList:reasonIds});
  const reasons=()=>db('SELECT COUNT(*) FROM institution_reject_reason WHERE institution_id='+id);
  for (const ids of [[],[reasonId,99999999],[reasonId,reasonId]]) {
    invalid((await reject(ids)).status());
    expect(status(id)).toBe('2');expect(reasons()).toBe('0');
  }
  expect((await reject([reasonId],admin.token,supervisor.id)).status()).toBe(403);
  expect((await reject([reasonId],worker.token,worker.id)).status()).toBe(403);
  expect((await postApi(request,'approve_institution',supervisor.token,{institutionId:id,userId:admin.id})).status()).toBe(403);
  expect((await postApi(request,'approve_institution',admin.token,{institutionId:id,userId:admin.id})).status()).toBe(403);
  expect((await request.get('/api/tertiary_verify/find_pending_approval_institution_details/'+admin.id,
    {headers:{Authorization:'Bearer '+supervisor.token}})).status()).toBe(403);
  expect(status(id)).toBe('2');expect(reasons()).toBe('0');
  expect((await reject([reasonId])).status()).toBe(200);
  expect(status(id)).toBe('1');expect(reasons()).toBe('1');
  const history=await getApi(request,'find_institution_reject_reasons/'+id,admin.token);
  expect(history).toEqual(expect.arrayContaining([expect.objectContaining({description:'Test missing documents'})]));
  invalid((await reject([reasonId])).status());expect(reasons()).toBe('1');
  expect(await accredited(request,id)).toBe(false);

  // Correct existing rejected record, then submit and approve independently.
  expect((await postApi(request,'update_institution',admin.token,{...payload,id,institutionName:payload.institutionName+' Corrected'})).status()).toBe(200);
  expect(status(id)).toBe('8');
  invalid((await postApi(request,'approve_institution',supervisor.token,{institutionId:id,userId:supervisor.id})).status());
  expect((await postApi(request,'confirm_institution_details',admin.token,{institutionId:id,userId:admin.id})).status()).toBe(200);
  expect((await postApi(request,'approve_institution',supervisor.token,{institutionId:id,userId:supervisor.id})).status()).toBe(200);
  expect(status(id)).toBe('0');expect(await accredited(request,id)).toBe(true);

  // Approved edits immediately withdraw public accreditation until another review.
  const current=await getApi(request,'find_institution_by_uuid/'+uuid(id),admin.token);
  expect((await postApi(request,'update_institution',admin.token,{
    ...payload,id,institutionName:payload.institutionName+' Updated',
    accreditationStartDate:current.accreditationStartDate, accreditationEndDate:current.accreditationEndDate
  })).status()).toBe(200);
  expect(status(id)).toBe('8');expect(await accredited(request,id)).toBe(false);
  expect((await postApi(request,'confirm_institution_details',admin.token,{institutionId:id,userId:admin.id})).status()).toBe(200);
  invalid((await postApi(request,'confirm_institution_details',admin.token,{institutionId:id,userId:admin.id})).status());
  await signIn('supervisor');await open(page,'pages/pending-institutions');
  const row=page.locator('tbody tr').filter({hasText:payload.institutionName+' Updated'});
  await expect(row).toBeVisible();await screenshot(page,'reapproval-pending',info);
  expect((await postApi(request,'approve_institution',supervisor.token,{institutionId:id,userId:supervisor.id})).status()).toBe(200);
  expect(status(id)).toBe('0');expect(await accredited(request,id)).toBe(true);
  expect(db('SELECT approved_by_user_id FROM institution WHERE id='+id)).toBe(String(supervisor.id));
  invalid((await postApi(request,'approve_institution',supervisor.token,{institutionId:id,userId:supervisor.id})).status());
  await expect.poll(()=>mailCount('admin@example.invalid','Institution Approved',payload.institutionName+' Updated'),{timeout:30_000}).toBeGreaterThan(0);

  // All four outcomes on one institution include repeated tasks after a completed registration.
  let priorTask=0;
  for (const [action,accept,expected] of [
    ['prioritise',false,'0'], ['prioritise',true,'1'], ['deprioritise',false,'1'], ['deprioritise',true,'0']
  ] as const) {
    const value=action==='prioritise';
    const taskEndpoint=action+'_institution';
    const decision=accept?'approve_prioritisation':'reject_prioritisation';
    const req={uuid:uuid(id),userId:admin.id};
    expect((await postApi(request,taskEndpoint,admin.token,req)).status()).toBe(200);
    invalid((await postApi(request,taskEndpoint,admin.token,req)).status());
    const taskId=Number(db('SELECT id FROM task WHERE class_id='+id+" AND completed=0 AND description='Institution prioritisation'"));
    expect(taskId).toBeGreaterThan(priorTask);priorTask=taskId;
    const decisionData={taskId,institutionId:id,userId:supervisor.id,prioritise:value};
    invalid((await postApi(request,decision,supervisor.token,{...decisionData,prioritise:!value})).status());
    const anotherInstitution=Number(db("SELECT id FROM institution WHERE accreditation_number='E2E-SEED'"));
    expect(anotherInstitution).toBeGreaterThan(0);
    invalid((await postApi(request,decision,supervisor.token,{...decisionData,institutionId:anotherInstitution})).status());
    expect((await postApi(request,decision,admin.token,{...decisionData,userId:admin.id})).status()).toBe(403);
    expect(db('SELECT COUNT(*) FROM task WHERE id='+taskId+' AND completed=0')).toBe('1');
    expect((await postApi(request,decision,supervisor.token,decisionData)).status()).toBe(200);
    expect(priority(id)).toBe(expected);
    invalid((await postApi(request,decision,supervisor.token,decisionData)).status());
  }
  expect(db('SELECT COUNT(*) FROM task WHERE class_id='+id+" AND completed=1 AND description='Institution prioritisation'")).toBe('4');

  // Date renewal records BOTH dates and returns to independent pending approval.
  invalid((await postApi(request,'update_institution_status',admin.token,{institutionId:id,status:'Approved'})).status());
  expect((await postApi(request,'update_institution_status',admin.token,{institutionId:id,status:'Expired'})).status()).toBe(200);
  expect(status(id)).toBe('5');expect(await accredited(request,id)).toBe(false);
  invalid((await postApi(request,'update_accreditation_start_date',admin.token,{institutionId:id,startDate:'1990-01-01T00:00:00Z'})).status());
  expect(status(id)).toBe('5');
  const start=new Date();start.setUTCDate(start.getUTCDate()-1);
  expect((await postApi(request,'update_accreditation_start_date',admin.token,{institutionId:id,startDate:start.toISOString()})).status()).toBe(200);
  expect(status(id)).toBe('2');expect(await accredited(request,id)).toBe(false);
  const renewed=await getApi(request,'find_institution_by_uuid/'+uuid(id),admin.token);
  expect(Math.abs(new Date(renewed.accreditationStartDate).getTime()-start.getTime())).toBeLessThan(2000);
  expect(new Date(renewed.accreditationEndDate).getTime()-start.getTime()).toBeGreaterThan(365*4*86400000);
  expect(new Date(renewed.accreditationEndDate).getTime()-start.getTime()).toBeLessThan(366*5*86400000+86400000);
  expect((await postApi(request,'approve_institution',supervisor.token,{institutionId:id,userId:supervisor.id})).status()).toBe(200);
  expect(status(id)).toBe('0');expect(await accredited(request,id)).toBe(true);
});

test('registration rejects invalid date pairs and scheduler expires only past accredited records',async({request},info)=>{
  const admin=await loginApi(request,'admin');
  const ref='E2E-BAD-DATE-'+info.project.name;
  for (const dates of [
    {accreditationStartDate:'2000-01-01T00:00:00Z'},
    {accreditationEndDate:'2099-01-01T00:00:00Z'},
    {accreditationStartDate:'2099-01-01T00:00:00Z',accreditationEndDate:'2098-01-01T00:00:00Z'},
    {accreditationStartDate:'2000-01-01T00:00:00Z',accreditationEndDate:'2001-01-01T00:00:00Z'}
  ]) invalid((await postApi(request,'register_institution',admin.token,{...fields(ref,admin),...dates})).status());
  expect(db('SELECT COUNT(*) FROM institution WHERE accreditation_number='+sql(ref))).toBe('0');

  const fixture=(scenario:string)=>Number(db('SELECT id FROM institution WHERE accreditation_number='+sql('e2e-expiry-'+scenario)));
  const past=fixture('past'), today=fixture('today'), pending=fixture('pending'), rejected=fixture('rejected'), future=fixture('future');
  // Public listing cannot rely on midnight scheduler having run.
  expect(await accredited(request,past)).toBe(false);
  expect(await accredited(request,today)).toBe(true);
  expect(await accredited(request,future)).toBe(false);
  const trigger=()=>request.post('/api/test/e2e-accreditation-expiry',{headers:{
    Authorization:'Bearer '+admin.token,'X-E2E-Run':environment().run
  }});
  expect((await trigger()).status()).toBe(200);
  expect(status(past)).toBe('6');
  expect(db('SELECT COUNT(*) FROM institution WHERE id='+past+' AND status_updated_by_scheduler=TRUE')).toBe('1');
  expect(status(today)).toBe('0');expect(status(pending)).toBe('2');expect(status(rejected)).toBe('1');expect(status(future)).toBe('9');
  expect((await trigger()).status()).toBe(200); // idempotent
  expect(status(past)).toBe('6');
});
