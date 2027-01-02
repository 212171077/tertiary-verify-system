import { execFileSync } from 'node:child_process';
import { strict as assert } from 'node:assert';
import { readFile } from 'node:fs/promises';

const run = process.env.TV_E2E_RUN_ID;
const base = process.env.E2E_LIVE_BASE_URL;
const mail = process.env.E2E_MAIL_URL;
assert.equal(process.env.TV_CROSS_PLATFORM, '1');
assert.match(run ?? '', /^tv-e2e-[a-f0-9]{16}$/);
assert.equal(process.env.E2E_COMPOSE_PROJECT, run);
assert.match(base ?? '', /^http:\/\/127\.0\.0\.1:\d+$/);
assert.match(mail ?? '', /^http:\/\/127\.0\.0\.1:\d+$/);
const ready = await fetch(base + '/api/test/e2e-ready', { redirect: 'error', signal: AbortSignal.timeout(5000) });
assert.equal(ready.status, 200);
assert.deepEqual(await ready.json(), { ready: true, runId: run, database: 'tertiary_verify_e2e' });
const cases = JSON.parse(await readFile(new URL('./cross-platform-cases.json', import.meta.url), 'utf8'));
const sql = value => "'" + value.replaceAll("'", "''") + "'";
function query(statement) {
  assert.match(statement, /^SELECT /i);
  assert.ok(!statement.includes(';'));
  const result = execFileSync('docker', ['compose', '--env-file', 'e2e-live/compose.env',
    '--project-name', run, '--file', 'docker-compose.e2e.yml', '--file', 'docker-compose.mobile-e2e.yml',
    '--file', 'docker-compose.cross-platform-e2e.yml',
    'exec', '-T', '-e', 'MYSQL_PWD=tv_e2e_reader_only', 'db', 'mysql', '--batch', '--raw',
    '--skip-column-names', '-u', 'tv_e2e_reader', '-D', 'tertiary_verify_e2e',
    '-e', "SELECT CONCAT(DATABASE(), ':', run_id) FROM e2e_guard; " + statement],
    { encoding: 'utf8', timeout: 15000 }).trim().split('\n');
  assert.equal(result.shift(), 'tertiary_verify_e2e:' + run);
  return result.join('\n');
}
const references = new Set();
for (const entry of cases.reports) {
  const filter = 'r.reporter_email=' + sql(entry.reporter);
  assert.equal(query('SELECT COUNT(*) FROM reported_institutions r WHERE ' + filter), '1');
  const ref = query('SELECT r.ref_number FROM reported_institutions r WHERE ' + filter);
  assert.match(ref, /^[A-F0-9]{32}$/);
  assert.ok(!references.has(ref));
  references.add(ref);
  assert.equal(query('SELECT r.status FROM reported_institutions r WHERE ' + filter), String(entry.databaseStatus));
  assert.equal(query('SELECT r.additional_info FROM reported_institutions r WHERE ' + filter), entry.additionalInfo);
  assert.equal(query('SELECT COUNT(*) FROM investigation i JOIN reported_institutions r ON i.reported_institution_id=r.id WHERE ' + filter + ' AND i.deleted=0'), '1');
  assert.equal(query('SELECT i.description FROM investigation i JOIN reported_institutions r ON i.reported_institution_id=r.id WHERE ' + filter + ' AND i.deleted=0'), entry.feedback);
  console.log(entry.key + ': same report, updated status and exactly one investigator action verified.');
}
for (const source of ['mobile', 'web']) {
  const filter = 'email=' + sql(cases.contact[source + 'Reporter']);
  assert.equal(query('SELECT COUNT(*) FROM contact_us WHERE ' + filter), '1');
  assert.equal(query('SELECT message FROM contact_us WHERE ' + filter), cases.contact[source + 'Message']);
  console.log(source + ' contact: exact message persisted once.');
}
console.log('Cross-platform persistence verified on the shared isolated database.');
