import { test, expect, db, sql, mailCount, loginApi, getApi } from '../fixtures/test';

const prefix='/api/tertiary_verify/';
const reporter=(tag:string)=>({userName:'Synthetic',userSurname:'Reporter',
  userEmail:'report-'+tag+'@example.invalid',userCellNumber:'0710000000'});
const reportInstitution=(tag:string)=>({...reporter(tag),instName:'E2E Bogus '+tag,instKnownAs:'Test Alias',
  instAddressLine1:'11 Test Road',instAddressLine2:'Test Campus',instAddressLine3:'',
  provinceName:'Test Province',instSuburb:'Test Suburb',instPostalCode:'1234',additionalInfo:'Synthetic report details'});

test('public accredited directory and course search exclude all non-current or deleted institutions',async({request})=>{
  const visible=['E2E Public Approved','E2E Public Provisional'];
  const institutions=await request.get(prefix+'find_accredited_institutions');
  expect(institutions.status()).toBe(200);
  const names=(await institutions.json()).map((row:any)=>row.name).filter((name:string)=>name.startsWith('E2E Public ')).sort();
  expect(names).toEqual(visible.sort());
  const courses=await request.get(prefix+'find_accredited_courses');
  expect(courses.status()).toBe(200);
  const course=(await courses.json()).find((row:any)=>row.name==='E2E Public Course');
  expect(course).toBeTruthy();
  expect(course.institutionList.map((row:any)=>row.name).sort()).toEqual(visible.sort());
});

test('public institution report persists address, investigator and reference; anonymous tracking validates reference and mail',async({request},info)=>{
  const payload=reportInstitution('institution-'+info.project.name);
  const submitted=await request.post(prefix+'report_bogus_institution',{data:payload});
  expect(submitted.status()).toBe(200);
  const response=await submitted.json();
  expect(response.success).toBe(true);
  const ref=response.data;
  expect(ref).toMatch(/^[A-F0-9]{32}$/);
  const id=Number(db('SELECT id FROM reported_institutions WHERE reporter_email='+sql(payload.userEmail)));
  expect(id).toBeGreaterThan(0);
  expect(db('SELECT ref_number FROM reported_institutions WHERE id='+id)).toBe(ref);
  expect(db('SELECT status FROM reported_institutions WHERE id='+id)).toBe('0');
  expect(db('SELECT COUNT(*) FROM reported_institutions WHERE id='+id+' AND investigator_id IS NOT NULL')).toBe('1');
  expect(db('SELECT a.address_line_1 FROM address a JOIN reported_institutions r ON r.address=a.id WHERE r.id='+id)).toBe(payload.instAddressLine1);
  const email=db('SELECT u.email FROM users u JOIN reported_institutions r ON r.investigator_id=u.id WHERE r.id='+id);
  expect(email).toMatch(/@example\.invalid$/);
  await expect.poll(()=>mailCount(email,'Reporting a Bogus Institution',ref),{timeout:30_000}).toBeGreaterThan(0);
  await expect.poll(()=>mailCount(payload.userEmail,'Reference Number for Reported Institution',ref),{timeout:30_000}).toBeGreaterThan(0);
  const tracked=await request.get(prefix+'find_reported_institution/'+ref.toLowerCase());
  expect(tracked.status()).toBe(200);
  expect(await tracked.json()).toMatchObject({success:true,institutionName:payload.instName,refNumber:ref,status:'Submitted',reportType:'Bogus Institute'});
  await expect.poll(()=>mailCount(payload.userEmail,'Status of Reported Institution',ref),{timeout:30_000}).toBeGreaterThan(0);
  for(const invalidRef of ['UNKNOWN-REFERENCE-'+info.project.name,'E2E-DELETED-REFERENCE']){
    const missing=await request.get(prefix+'find_reported_institution/'+invalidRef);
    expect(missing.status()).toBe(200);
    expect(await missing.json()).toMatchObject({success:false,errorMessage:'Invalid reference number'});
  }
});

test('public course reporting accepts linked and manually entered details and rejects invalid IDs without persistence',async({request},info)=>{
  const instId=Number(db("SELECT id FROM institution WHERE accreditation_number='E2E-PUBLIC-0'"));
  const courseId=Number(db("SELECT id FROM course WHERE description='E2E Public Course'"));
  const linked={...reporter('linked-'+info.project.name),instId,courseId,instName:'E2E Public Approved',courseDesc:'E2E Public Course'};
  const manual={...reporter('manual-'+info.project.name),instName:'E2E Manual '+info.project.name,courseDesc:'Synthetic course',courseType:'Test Course Type',courseLevel:'Test Level'};
  const refs:string[]=[];
  for (const [payload,expectedName] of [[linked,'E2E Public Approved'],[manual,manual.instName]] as const){
    const submitted=await request.post(prefix+'report_bogus_course',{data:payload});
    expect(submitted.status()).toBe(200);
    const body=await submitted.json();
    expect(body.success).toBe(true);
    refs.push(body.data);
    const id=Number(db('SELECT id FROM reported_institutions WHERE reporter_email='+sql(payload.userEmail)));
    expect(id).toBeGreaterThan(0);
    expect(db('SELECT COUNT(*) FROM reported_institutions WHERE id='+id+' AND investigator_id IS NOT NULL')).toBe('1');
    expect(db('SELECT COUNT(*) FROM reported_institution_course WHERE reported_institutions_id='+id)).toBe('1');
    if(payload===linked){
      expect(db('SELECT institution_id FROM reported_institutions WHERE id='+id)).toBe(String(instId));
      expect(db('SELECT course_id FROM reported_institution_course WHERE reported_institutions_id='+id)).toBe(String(courseId));
    }else{
      expect(db('SELECT course_desc FROM reported_institution_course WHERE reported_institutions_id='+id)).toBe(manual.courseDesc);
    }
    await expect.poll(()=>mailCount(payload.userEmail,'Reference Number for Reported Institution',body.data),{timeout:30_000}).toBeGreaterThan(0);
    const tracked=await request.get(prefix+'find_reported_institution/'+body.data);
    expect(await tracked.json()).toMatchObject({success:true,institutionName:expectedName,reportType:'Bogus Courses',refNumber:body.data});
    const admin=await loginApi(request,'admin');
    const reports=await getApi(request,'find_all_reported_institution',admin.token);
    expect(reports.find((row:any)=>row.id===id).reportedCourseList[0].description).toBe(payload.courseDesc);
  }
  expect(new Set(refs).size).toBe(2);
  for(const [route,payload] of [
    ['report_bogus_course',{...linked,...reporter('bad-course-'+info.project.name),courseId:2147483647}],
    ['report_bogus_course',{...linked,...reporter('bad-inst-'+info.project.name),instId:2147483647}],
    ['report_bogus_course',{...manual,...reporter('blank-course-'+info.project.name),courseDesc:'   '}],
    ['report_bogus_institution',{...reportInstitution('bad-province-'+info.project.name),provinceName:'Not a province'}],
    ['report_bogus_institution',{...reportInstitution('bad-postal-'+info.project.name),instPostalCode:'12345'}]
  ] as const){
    const rejected=await request.post(prefix+route,{data:payload});
    expect(rejected.status()).toBe(400);
    expect(db('SELECT COUNT(*) FROM reported_institutions WHERE reporter_email='+sql(payload.userEmail))).toBe('0');
  }
});
