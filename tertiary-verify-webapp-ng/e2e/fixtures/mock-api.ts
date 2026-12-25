import { BrowserContext, Route } from '@playwright/test';
import { address, course, date, image, institution, lookupSpec, person, Role } from './data';

type Call = { method: string; endpoint: string; body: any };
const ok = { error: false, message: 'Saved successfully' };
const jwt = () => 'eyJhbGciOiJub25lIn0.' + Buffer.from(JSON.stringify({ exp: Math.floor(Date.now() / 1000) + 3600 })).toString('base64url') + '.fixture';

/** Per-test in-memory backend. Unimplemented APIs fail closed instead of hitting the real service. */
export class MockApi {
  role: Role = 'ADMIN';
  changePassword = false;
  tasks: any[] = [];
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
  loginResponse() { return { token: jwt(), type: 'Bearer', id: 1, username: 'test', email: this.user.email, roles: ['USER', this.role], changePassword: this.changePassword }; }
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
    if (endpoint === 'auth/forgot_password' || endpoint === 'contact_us') return respond(ok);
    if (endpoint.startsWith('auth/refresh_token_expiry_time/')) return respond(this.loginResponse());
    // Test model of authenticated routes (not a substitute for production access-control testing).
    if (!request.headers().authorization?.startsWith('Bearer ')) return respond({ message: 'Unauthorised' }, 401);
    if (endpoint.startsWith('user/find_user_details_by_id/')) return respond(this.user);
    if (endpoint === 'dashboard_cards_report') return respond({ reportedInstitutions: 3, underInvestigationInstitutions: 2, accreditedCourses: 7, approvedInstitutions: 5 });
    if (endpoint.startsWith('find_task_chart/')) return respond({ displayMessage: 'Test tasks', pieChartData: { labels: ['Open', 'Closed'], datasets: [{ data: [2, 1] }] } });
    if (endpoint.startsWith('find_tasks_by_user_id/')) return respond(this.tasks);
    if (['find_all_mailLogs', 'find_pending_email'].includes(endpoint)) return respond([]);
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
          const row = { ...list[0], ...body, id: existing >= 0 ? Number(body.id) : Math.max(0, ...list.map(r => r.id)) + 1, createDate: date, lastUpdateDate: date };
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
    if (['user/change_password', 'user/update_password', 'user/update_profile_image'].includes(endpoint)) return respond(ok);
    if (endpoint === 'user/register_user') { const idx = this.users.findIndex(u => u.id === Number(body.id)); const user = { ...person('USER', 3), ...body, rsaId: body.idNumber, id: idx >= 0 ? Number(body.id) : 3 }; if (idx >= 0) this.users[idx] = user; else this.users.push(user); return respond(ok); }
    if (endpoint === 'user/update_user_roles') { const user = this.users.find(u => u.id === Number(body.userId)); if (user) user.roles = body.roleIds.map((id: number) => ({id, name: ['ADMIN','USER','INV','SPVS'][id-1], description: ['ADMIN','USER','INV','SPVS'][id-1]})); return respond(ok); }
    if (endpoint.startsWith('delete_user_by_id/')) { this.users = this.users.filter(u=>u.id !== Number(endpoint.split('/').pop())); return respond(ok); }
    if (endpoint === 'find_all_institution_details') return respond(this.institutions);
    if (endpoint.startsWith('find_pending_approval_institution_details/')) return respond(this.institutions);
    if (endpoint.startsWith('find_institution_by_uuid/')) return respond(this.institutions.find(i => i.uuid === endpoint.split('/').pop()) ?? this.institutions[0]);
    if (endpoint.startsWith('find_institution_course_details/')) return respond(this.courses);
    if (endpoint === 'register_institution') { this.institutions.push({ ...institution, ...body, id: 101, uuid: 'new-institution' }); return respond(ok); }
    if (endpoint.startsWith('delete_institution/')) { this.institutions = this.institutions.filter(i=>i.id !== Number(endpoint.split('/').pop())); return respond(ok); }
    if (endpoint === 'save_institution_address') {
      this.institutions[0].addressList.push({ ...address, ...body, id: 11 });
      return respond({ ...ok, data: { addressId: 11 } });
    }
    if (endpoint.startsWith('delete_address/')) { this.institutions[0].addressList = this.institutions[0].addressList.filter((a:any)=>a.id !== Number(endpoint.split('/').pop())); return respond(ok); }
    if (endpoint === 'save_institution_course') { const selected = this.lookup.courses.find(c=>c.id===body.courseId); this.courses.push({...course, id:21, description:selected.description}); return respond(ok); }
    if (endpoint.startsWith('delete_institution_course/')) { this.courses = this.courses.filter(c=>c.id !== Number(endpoint.split('/').pop())); return respond(ok); }
    if (endpoint === 'update_institution') { Object.assign(this.institutions[0], body); return respond(ok); }
    if (endpoint === 'confirm_institution_details') { this.institutions[0].status = 'PENDING-APPROVAL'; return respond(ok); }
    if (['approve_institution','reject_institution'].includes(endpoint)) { this.institutions = []; return respond(ok); }
    if (['approve_prioritisation', 'reject_prioritisation'].includes(endpoint)) return respond(ok);
    if (endpoint === 'find_all_reported_institution' || endpoint.startsWith('find_open_reported_institution/')) return respond(this.reported);
    if (endpoint === 'save_investigation') { Object.assign(this.reported[0], {status: body.status}); return respond(ok); }
    this.unexpected.push(method + ' ' + endpoint);
    return respond({ message: 'Unimplemented test endpoint: ' + endpoint }, 501);
  }
}
