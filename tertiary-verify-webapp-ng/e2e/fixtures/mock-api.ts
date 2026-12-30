import { BrowserContext, Route } from '@playwright/test';
import { address, course, date, image, institution, lookupSpec, person, Role } from './data';

type Call = { method: string; endpoint: string; body: any };
const ok = { error: false, message: 'Saved successfully' };
const jwt = (lifetimeSeconds = 3600) => 'eyJhbGciOiJub25lIn0.' + Buffer.from(JSON.stringify({ exp: Math.floor(Date.now() / 1000) + lifetimeSeconds })).toString('base64url') + '.fixture';

/** Per-test in-memory backend. Unimplemented APIs fail closed instead of hitting the real service. */
export class MockApi {
  role: Role = 'ADMIN';
  changePassword = false;
  tokenLifetimeSeconds = 3600;
  tasks: any[] = [];
  dashboardMailLogs: any[] = [];
  calls: Call[] = [];
  unexpected: string[] = [];
  errors = new Map<string, { status: number; body: any }>();
  user = person();
  users = [person('USER', 2)];
  institutions: any[] = [structuredClone(institution)];
  courses: any[] = [structuredClone(course)];
  reported: any[] = [{ id: 200, institutionName: 'Reported Test College', reportType: 'Bogus Institution', province: 'Test Province', createDate: date, status: 'Submitted', refNumber: 'REF-TEST', reportedCourseList: [], addressList: [], reportedInstitutionAddressList: [], investigationFeedbackList: [] }];
  lookup = Object.fromEntries(lookupSpec.map(l => [l.list, [{ id: 1, ...l.fields, createDate: date, lastUpdateDate: date,
    ...(l.list === 'cities' ? { province: { id: 1, description: 'Test Province' } } : {}),
    ...(l.list === 'courses' ? { courseType: { id: 1, description: 'Test Course Type' }, courseLevel: { id: 1, description: 'Test Level' } } : {}),
  }]])) as Record<string, any[]>;
  async install(context: BrowserContext, origin: string) {
    await context.route('**/*', async route => {
      const url = new URL(route.request().url());
      if (url.pathname.startsWith('/api/tertiary_verify/')) return this.handle(route, url.pathname.slice('/api/tertiary_verify/'.length));
      if (url.origin === origin || url.protocol === 'data:' || url.protocol === 'blob:') return route.continue();
      // No production, CDN, cloud storage, or email requests can leave the browser.
      return route.abort('blockedbyclient');
    });
  }
  loginResponse() { return { token: jwt(this.tokenLifetimeSeconds), type: 'Bearer', id: 1, username: 'test', email: this.user.email, roles: ['USER', this.role], changePassword: this.changePassword }; }
  async handle(route: Route, endpoint: string) {
    const request = route.request();
    const method = request.method();
    const headers = { 'access-control-allow-origin': '*', 'access-control-allow-methods': 'GET,POST,DELETE,OPTIONS', 'access-control-allow-headers': 'authorization,content-type' };
    const respond = (body: any, status = 200) => route.fulfill({ status, headers, contentType: 'application/json', body: JSON.stringify(body) });
    if (method === 'OPTIONS') return route.fulfill({ status: 204, headers });
    let body: any = null;
    if (request.postData()) { try { body = request.postDataJSON(); } catch { body = request.postData(); } }
    this.calls.push({ method, endpoint, body });
    const error = this.errors.get(endpoint);
    if (error) return respond(error.body, error.status);
    if (endpoint === 'auth/login') return body.password === 'TestPassword123!' ? respond(this.loginResponse()) : respond({ message: 'Invalid login' }, 401);
    if (endpoint === 'auth/forgot_password') return respond({success:true,message:'Password reset'});
    if (endpoint === 'contact_us') return respond(ok);
    if (endpoint.startsWith('auth/refresh_token_expiry_time/')) return respond(this.loginResponse());
    // Test model of authenticated routes (not a substitute for production access-control testing).
    if (!request.headers().authorization?.startsWith('Bearer ')) return respond({ message: 'Unauthorised' }, 401);
    if (endpoint.startsWith('user/find_user_details_by_id/')) return respond(this.user);
    if (endpoint === 'dashboard_cards_report') return respond({ reportedInstitutions: 3, underInvestigationInstitutions: 2, accreditedCourses: 7, approvedInstitutions: 5 });
    if (endpoint.startsWith('find_task_chart/')) return respond({ displayMessage: 'Test tasks', pieChartData: { labels: ['Open', 'Closed'], datasets: [{ data: [2, 1] }] } });
    if (endpoint.startsWith('find_tasks_by_user_id/')) return respond(this.tasks);
    if (['find_all_mailLogs', 'find_pending_email'].includes(endpoint)) return this.role === 'ADMIN' ? respond(endpoint === 'find_all_mailLogs' ? this.dashboardMailLogs : []) : respond({message:'Forbidden'},403);
    if (endpoint.startsWith('get_chart_stats_data_for_year/') || endpoint.startsWith('get_bar_graph_stats_data_for_')) return respond(null);
    if (endpoint.startsWith('lookups/')) {
      const name = endpoint.slice('lookups/'.length);
      if (this.role !== 'ADMIN' && method !== 'GET') return respond({ message: 'Forbidden' }, 402);
      const spec = lookupSpec.find(l => name === 'find_all_' + l.list || ('save' in l && (name === 'save_' + l.save || name.startsWith('delete_' + l.del + '/'))));
      if (spec) {
        const list = this.lookup[spec.list];
        if (method === 'GET') return respond(list);
        if (method === 'POST') {
          const existing = list.findIndex(r => r.id === Number(body.id));
          const row = { ...list[0], ...body, ...(name === 'save_event' ? { imagePath: body.imageUrl, imageUrl: '/assets/images/' + body.imageUrl, dateAndTimeInput: body.dateAndTime.replace(' ', 'T'), dateAndTime: body.dateAndTime.replace(' ', 'T') } : {}), id: existing >= 0 ? Number(body.id) : Math.max(0, ...list.map(r => r.id)) + 1, createDate: date, lastUpdateDate: date };
          if (existing >= 0) list[existing] = row; else list.push(row);
          return respond(ok);
        }
        if (method === 'DELETE') {
          this.lookup[spec.list] = list.filter(r => r.id !== Number(name.split('/').pop()));
          return respond(ok);
        }
      }
    }
    if (endpoint === 'user/find_all_user_details') return this.role === 'ADMIN' ? respond(this.users) : respond({ message: 'Forbidden' }, 402);
    if (endpoint === 'user/find_all_roles') return respond(['ADMIN', 'USER', 'INV', 'SPVS'].map((name, i) => ({ id: i + 1, name, description: name })));
    if (endpoint === 'user/update_user_details') { Object.assign(this.user, body); return respond(ok); }
    if (endpoint === 'user/change_password') { this.changePassword = false; return respond({success:true,message:'Password updated'}); }
    if (['user/update_password', 'user/update_profile_image'].includes(endpoint)) return respond(ok);
    if (endpoint === 'user/register_user') {
      const idx = this.users.findIndex(u => u.id === Number(body.id));
      const user = {
        ...(idx >= 0 ? this.users[idx] : person('USER', 3)), ...body,
        rsaId: body.idNumber, id: idx >= 0 ? Number(body.id) : 3
      };
      if(idx >= 0) this.users[idx] = user;
      else this.users.push(user);
      return respond(ok);
    }

    if (endpoint === 'user/update_user_roles') { const user = this.users.find(u => u.id === Number(body.userId)); if (user) user.roles = body.roleIds.map((id: number) => ({id, name: ['ADMIN','USER','INV','SPVS'][id-1], description: ['ADMIN','USER','INV','SPVS'][id-1]})); return respond(ok); }
    if (endpoint.startsWith('user/delete_user_by_id/')) { this.users = this.users.filter(u=>u.id !== Number(endpoint.split('/').pop())); return respond(ok); }
    if (endpoint === 'find_all_institution_details') return respond(this.institutions);
    if (endpoint.startsWith('find_pending_approval_institution_details/')) return respond(this.institutions);
    if (endpoint.startsWith('find_institution_by_uuid/')) return respond(this.institutions.find(i => i.uuid === endpoint.split('/').pop()) ?? this.institutions[0]);
    if (endpoint.startsWith('find_institution_course_details/')) return respond(this.courses);
    if (endpoint === 'register_institution') { this.institutions.push({ ...institution, ...body, id: 101, uuid: 'new-institution' }); return respond(ok); }
    if (endpoint.startsWith('delete_institution/')) { this.institutions = this.institutions.filter(i=>i.id !== Number(endpoint.split('/').pop())); return respond(ok); }
    if (endpoint === 'save_institution_address') {
      const inst = this.institutions.find(i => i.id === body.institutionId);
      if (!inst) return respond({message:'Invalid institution ID'},400);
      const existing = inst.addressList.findIndex(a=>a.id===body.id);
      if (body.id != null && existing < 0) return respond({message:'Invalid address for this institution'},400);
      const id = existing >= 0 ? body.id : Math.max(10,...inst.addressList.map(a=>a.id))+1;
      const saved = { ...address, ...body, id,
        cityList: [{id:1,option:body.city,selected:true}], provinceList: [{id:1,option:body.province,selected:true}] };
      if (existing >= 0) inst.addressList[existing] = saved; else inst.addressList.push(saved);
      return respond({ ...ok, data: { addressId: id } });
    }
    if (endpoint.startsWith('delete_address/')) {
      const id=Number(endpoint.split('/').pop());
      if(this.courses.some(c=>c.addressList?.some(a=>a.id===id))) return respond({message:'Address is linked to an institution course'},422);
      this.institutions[0].addressList = this.institutions[0].addressList.filter((a:any)=>a.id !== id);
      return respond(ok);
    }
    if (endpoint === 'save_institution_course') {
      const selected = this.lookup.courses.find(c=>c.id===body.courseId);
      const inst = this.institutions.find(i=>i.id===body.institutionId);
      const addresses = inst?.addressList.filter(a=>body.addressIdList.includes(a.id)) || [];
      if (!selected || !addresses.length || addresses.length !== body.addressIdList.length) return respond({message:'Invalid course/campus'},400);
      if(this.courses.some(c=>c.description===selected.description)) return respond({message:'Course already exist'},400);
      this.courses.push({...course, id:21, description:selected.description,addressList:addresses});
      return respond(ok);
    }
    if (endpoint.startsWith('delete_institution_course/')) { this.courses = this.courses.filter(c=>c.id !== Number(endpoint.split('/').pop())); return respond(ok); }
    if (endpoint.startsWith('find_institution_reject_reasons/')) return respond([{description:'Test rejection reason',detailInfo:'Missing documentation'}]);
    if (endpoint === 'update_accreditation_start_date') {
      const inst=this.institutions.find(i=>i.id===body.institutionId);
      if (!inst || !body.startDate) return respond({message:'Invalid start date'},400);
      inst.accreditationStartDate=body.startDate; inst.status='PENDING'; return respond(ok);
    }
    if (endpoint === 'update_institution_status') {
      const inst=this.institutions.find(i=>i.id===body.institutionId);
      if (!inst) return respond({message:'Invalid institution ID'},400);
      inst.status='EXPIRED'; return respond(ok);
    }
    if (endpoint === 'prioritise_institution' || endpoint === 'deprioritise_institution') return respond(ok);
    if (endpoint === 'update_institution_image') {
      const inst=this.institutions.find(i=>i.id===body.institutionId);
      if (!inst || !body.image || !body.contentType) return respond({message:'Invalid image'},400);
      inst.image='data:'+body.contentType+';base64,'+body.image;
      return respond({...ok,data:inst.image});
    }
    if (endpoint === 'update_institution') { Object.assign(this.institutions[0], body); return respond(ok); }
    if (endpoint === 'confirm_institution_details') { this.institutions[0].status = 'PENDING-APPROVAL'; return respond(ok); }
    if (['approve_institution','reject_institution'].includes(endpoint)) { this.institutions = []; return respond(ok); }
    if (['approve_prioritisation', 'reject_prioritisation'].includes(endpoint)) return respond(ok);
    if (endpoint === 'find_all_reported_institution') return respond(this.reported);
    if (endpoint.startsWith('find_open_reported_institution/')) return respond(this.reported.filter(r=>r.status!=='Closed'));
    if (endpoint === 'save_investigation') {
      const row=this.reported.find(r=>r.id===body.reportedInstitutionId);
      if(!row || row.status==='Closed') return respond({message:'This report is already closed'},409);
      if(!body.feedbackDetails?.trim()) return respond({message:'Please enter feedback details'},400);
      const statuses:Record<string,string>={Submitted:'Submitted',UnderInvestigation:'Under Investigation',InvestigationPending:'Investigation Pending',Closed:'Closed'};
      row.status=statuses[body.status];
      row.investigationList=[...(row.investigationList||[]),{feedbackDetails:body.feedbackDetails, createDate:date}];
      return respond(ok);
    }
    this.unexpected.push(method + ' ' + endpoint);
    return respond({ message: 'Unimplemented test endpoint: ' + endpoint }, 501);
  }
}
