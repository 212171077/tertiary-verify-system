export type Role = 'ADMIN' | 'USER' | 'INV' | 'SPVS';
export const date = '2026-01-15T10:00:00';
export const image = 'assets/layout/images/avatar.png';
export const choice = (id: number, option: string) => ({ id, option, selected: true });
export const lookupSpec = [
  { route: 'app-config', list: 'app_configs', save: 'app_config', del: 'app_config', heading: 'Application Configurations', fields: { code: 'TEST_FLAG', value: 'Enabled' } },
  { route: 'cities', list: 'cities', save: 'city', del: 'city', heading: 'Cities', fields: { description: 'Test City' }, dropdowns: ['Test Province'] },
  { route: 'courses', list: 'courses', save: 'course', del: 'course', heading: 'Courses', fields: { description: 'Test Computing' }, dropdowns: ['Test Course Type', 'Test Level'] },
  { route: 'course-levels', list: 'course_levels', save: 'course_levels', del: 'course_level', heading: 'Course Levels', fields: { description: 'Test Level' } },
  { route: 'course-types', list: 'course_types', save: 'course_type', del: 'course_type', heading: 'Course Types', fields: { description: 'Test Course Type' } },
  { route: 'events', list: 'events', save: 'event', del: 'event', heading: 'Events', fields: { title: 'Test Open Day', code: 'EV001', active: true, imagePath: 'profile.png', subTitle: 'Open day', description: 'Demo event', location: 'Test City', imageUrl: image, dateAndTime: date } },
  { route: 'faculties', list: 'faculties', save: 'faculty', del: 'faculty', heading: 'Faculties', fields: { description: 'Test Faculty', code: 'FC001' } },
  { route: 'genders', list: 'genders', save: 'gender', del: 'gender', heading: 'Genders', fields: { genderName: 'Test Gender', code: 'TG' } },
  { route: 'institution-types', list: 'institution_types', save: 'institution_type', del: 'institution_type', heading: 'Type of Institutions', fields: { description: 'Test College' } },
  { route: 'news', list: 'news', save: 'news', del: 'news', heading: 'News', fields: { title: 'Test News', code: 'NEWS01', subTitle: 'Test update', description: 'Synthetic news', imageUrl: 'profile.png', active: true } },
  { route: 'provinces', list: 'provinces', save: 'province', del: 'province', heading: 'Provinces', fields: { description: 'Test Province', code: 'TP' } },
  { route: 'reject-reasons', list: 'reject_reasons', save: 'reject_reason', del: 'reject_reason', heading: 'Reject Reasons', fields: { description: 'Test missing documents', detailInfo: 'Documentation needed' } },
  { route: 'titles', list: 'titles', save: 'title', del: 'title', heading: 'Titles', fields: { description: 'Test Title', code: 'TT' } },
] as const;

const link = (label: string, route: string) => ({ label, icon: 'pi pi-fw pi-list', routerLink: [route] });
export function menus(role: Role) {
  const lookups = (routes: string[]) => lookupSpec.filter(l => routes.includes(l.route)).map(l => link(l.heading, '/pages/lookup/' + l.route));
  const quick = [link('Dashboard', '/'), link('My Profile', '/pages/profile')];
  if (role === 'INV') quick.push(link('Reported Institutions', '/pages/my-reported-institutions'));
  if (role === 'SPVS') quick.push(link('Pending Approval', '/pages/pending-institutions'));
  return [
    { label: 'Quick options', icon: 'pi pi-fw pi-home', items: quick },
    ...(role === 'ADMIN' ? [{ label: 'Configurations', icon: 'pi pi-fw pi-cog', items: [
      { label: 'Lookups', items: [
        { label: 'Location', items: lookups(['cities', 'provinces']) },
        { label: 'Education', items: lookups(['courses', 'course-levels', 'course-types', 'institution-types', 'faculties']) },
        { label: 'News and Events', items: [...lookups(['events']), link('News', '/pages/lookup/news')] },
        { label: 'Miscellaneous', items: lookups(['app-config', 'reject-reasons', 'genders', 'titles']) },
      ] },
      link('User Management', '/pages/users'),
      link('Institutions', '/pages/institution-registration'),
      link('All Reported Institutions', '/pages/all-reported-institutions'),
    ] }] : []),
  ];
}
export function person(role: Role = 'ADMIN', id = 1) {
  return { id, name: id === 1 ? 'Test' : 'Sample', surname: id === 1 ? role : 'Worker', email: 'tester' + id + '@example.invalid', rsaId: '9001010000000', cellNumber: '0710000000', imageUrl: image, status: 'ACTIVE', createDate: date, lastLoginDate: date, dateOfBirth: '1990-01-01', titles: [choice(1, 'Test Title')], genders: [choice(1, 'Test Gender')], roles: [{ id: 2, name: 'USER', description: 'USER' }, ...(role === 'USER' ? [] : [{ id: ['ADMIN','USER','INV','SPVS'].indexOf(role)+1, name: role, description: role }])], menus: menus(role) };
}
export const address = { id: 10, addressLine1: '10 Test Road', addressLine2: 'Test Campus', addressLine3: '', addressLine4: '', suburb: 'Test Suburb', code: '1234', examinationNumber: 'EX-001', provinceList: [choice(1, 'Test Province')], cityList: [choice(1, 'Test City')], province: 'Test Province', city: 'Test City' };
export const institution = { id: 100, uuid: 'test-institution', institutionName: 'Test College Alpha', institutionTypeList: [choice(1, 'Test College')], type: 'Test College', accreditationNumber: 'TEST-001', contactNumber: '0110000000', alternativeContactNumber: '0710000000', email: 'college@example.invalid', status: 'REGISTERING', createDate: date, lastUpdateDate: date, accreditationStartDate: '2026-01-01', accreditationEndDate: '2030-01-01', addressList: [address], courseList: [], creatorUserID: 1, supervisorID: 1, prioritize: false, image, qrCode: image, applyLink: 'https://example.invalid' };
export const course = { id: 20, description: 'Test Computing', courseType: 'Test Course Type', courseLevel: 'Test Level', courseTypeList: [choice(1, 'Test Course Type')], courseLevelList: [choice(1, 'Test Level')], addressList: [address] };
