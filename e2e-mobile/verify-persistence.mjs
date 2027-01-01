import { execFileSync } from 'node:child_process';
import { strict as assert } from 'node:assert';

const run = process.env.TV_E2E_RUN_ID;
assert.match(run ?? '', /^tv-e2e-[a-f0-9]{16}$/);
assert.equal(process.env.E2E_COMPOSE_PROJECT, run);
const base = process.env.E2E_LIVE_BASE_URL;
assert.match(base ?? '', /^http:\/\/127\.0\.0\.1:\d+$/);
const ready = await fetch(base + '/api/test/e2e-ready', {redirect:'error',signal:AbortSignal.timeout(5000)});
assert.equal(ready.status, 200);
assert.deepEqual(await ready.json(), {ready:true,runId:run,database:'tertiary_verify_e2e'});
function query(sql) {
  assert.match(sql, /^SELECT /i);
  assert.ok(!sql.includes(';'));
  const out = execFileSync('docker', ['compose','--env-file','e2e-live/compose.env',
    '--project-name',run,'--file','docker-compose.e2e.yml','--file','docker-compose.mobile-e2e.yml',
    'exec','-T','-e','MYSQL_PWD=tv_e2e_reader_only','db','mysql',
    '--batch','--raw','--skip-column-names','-u','tv_e2e_reader','-D','tertiary_verify_e2e',
    '-e',"SELECT CONCAT(DATABASE(), ':', run_id) FROM e2e_guard; "+sql],
    {encoding:'utf8',timeout:15000}).trim().split('\n');
  assert.equal(out.shift(), 'tertiary_verify_e2e:'+run);
  return out.join('\n');
}
const filters = {
  institution: "r.reporter_email='mobile-institution@example.invalid'",
  linked: "r.reporter_email='mobile-linked@example.invalid'",
  manual: "r.reporter_email='mobile-manual@example.invalid'",
};
for (const [kind, filter] of Object.entries(filters)){
  assert.equal(query("SELECT COUNT(*) FROM reported_institutions r WHERE "+filter), '1', kind + ' report persisted once');
  assert.equal(query("SELECT COUNT(*) FROM reported_institutions r WHERE "+filter+" AND r.investigator_id IS NOT NULL AND r.status=0 AND r.deleted=0"), '1');
  assert.match(query("SELECT ref_number FROM reported_institutions r WHERE "+filter), /^[A-F0-9]{32}$/);
  console.log(kind + ' report and assigned investigator verified');
}
assert.equal(query("SELECT CONCAT_WS('|',r.institution_name,a.address_line_1,a.code,p.description) FROM reported_institutions r JOIN address a ON r.address=a.id JOIN province p ON a.province_id=p.id WHERE "+filters.institution),
  'Mobile E2E Bogus College|11 Mobile Test Road|1234|Gauteng');
assert.equal(query("SELECT COUNT(*) FROM reported_institutions r JOIN reported_institution_course c ON r.id=c.reported_institutions_id JOIN course l ON c.course_id=l.id JOIN institution i ON r.institution_id=i.id WHERE "+filters.linked+" AND l.description='E2E Public Course' AND i.institution_name='E2E Public Approved'"), '1');
assert.equal(query("SELECT COUNT(*) FROM reported_institutions r JOIN reported_institution_course c ON r.id=c.reported_institutions_id WHERE "+filters.manual+" AND c.course_id IS NULL AND c.course_desc='Mobile manual course'"), '1');
assert.equal(query("SELECT COUNT(*) FROM contact_us WHERE email='mobile-contact@example.invalid' AND phone_number='0710000000' AND message='Mobile E2E contact message'"), '1');
assert.equal(query("SELECT COUNT(*) FROM contact_us WHERE email='mobile-failure@example.invalid'"), '0');
assert.ok(Number(query("SELECT COUNT(*) FROM statistic WHERE channel='MOBILE APP'")) > 0);
console.log('Contact persistence, rejected request and mobile usage statistics verified.');
console.log('All independent MySQL persistence checks passed.');
