import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { pruneReports } from './prune-reports.mjs';
import { resetTestState } from './reset-test-state.mjs';

const old = 'tv-e2e-1111111111111111';
const current = 'tv-e2e-2222222222222222';
const clean = 'tv-e2e-3333333333333333';
const device = 'emulator-5554';
function fixture(t) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'mobile-retention-'));
  t.after(() => fs.rmSync(root, { recursive: true, force: true }));
  const reports = path.join(root, 'test-results/mobile');
  for (const id of [old, current, clean, 'personal-files']) {
    fs.mkdirSync(path.join(reports, id, 'logs'), { recursive: true });
    fs.writeFileSync(path.join(reports, id, 'screenshot.png'), 'test');
  }
  fs.writeFileSync(path.join(reports, '.runner.lock'), '');
  fs.writeFileSync(path.join(reports, old, 'logs/startup.log'), 'old lengthy log');
  fs.writeFileSync(path.join(reports, old, 'run-settings.json'), JSON.stringify({
    device, ports: [4411, 8227, 4412],
  }));
  fs.writeFileSync(path.join(reports, clean, 'logs/startup.log'), 'finished');
  fs.writeFileSync(path.join(reports, clean, 'cleanup-complete'), '');
  fs.symlinkSync(path.join(reports, 'personal-files'), path.join(reports, 'tv-e2e-4444444444444444'));
  return { root, reports };
}

test('keeps latest run and unrelated paths; stores only recovery metadata', t => {
  const {root, reports} = fixture(t);
  assert.equal(pruneReports(root, current, () => {}), 2);
  assert.ok(fs.existsSync(path.join(reports, current, 'screenshot.png')));
  assert.ok(fs.existsSync(path.join(reports, 'personal-files', 'screenshot.png')));
  assert.ok(fs.existsSync(path.join(reports, '.runner.lock')));
  assert.ok(fs.lstatSync(path.join(reports, 'tv-e2e-4444444444444444')).isSymbolicLink());
  assert.ok(!fs.existsSync(path.join(reports, old)));
  assert.ok(!fs.existsSync(path.join(reports, clean)));
  const record = path.join(reports, '.recovery', old);
  assert.deepEqual(fs.readdirSync(record).sort(), ['logs','run-settings.json']);
  assert.equal(fs.statSync(path.join(record,'logs','startup.log')).size, 0);
  assert.ok(!fs.existsSync(path.join(reports,'.recovery',clean)));
  assert.equal(pruneReports(root, current, () => {}), 0);
});

test('failed or unit-only run retains recoverability of prior interrupted run', async t => {
  const {root, reports} = fixture(t);
  pruneReports(root, current, () => {});
  const calls = [];
  let mapping = true;
  const exec = (cmd, args) => {
    calls.push([cmd,...args]);
    if (cmd === 'ps') return '';
    if (cmd === 'docker' && args[0] === 'ps') return 'container';
    if (cmd === 'docker') return '';
    if (args.includes('get-state')) return 'device';
    if (args.includes('getprop')) return '1';
    if (args.includes('--list')) return mapping ? 'emulator-5554 tcp:4412 tcp:4412' : '';
    if (args.includes('--remove')) { mapping = false; return ''; }
    return '';
  };
  const ports = [4311,8127,4312];
  await resetTestState({root,device,runId:current,preferred:ports,exec,log:()=>{},pick:async()=>ports});
  assert.ok(calls.some(c=>c[0]==='docker' && c.includes(old) && c.includes('down')));
  assert.ok(calls.some(c=>c[0]==='adb' && c.includes('tcp:4412') && c.includes('--remove')));
  assert.ok(!fs.existsSync(path.join(reports,'.recovery')));
});

test('invalid or missing retained run refuses pruning', t => {
  const {root, reports} = fixture(t);
  assert.throws(()=>pruneReports(root,'../personal-files',()=>{}),/Invalid/);
  assert.throws(()=>pruneReports(root,'tv-e2e-9999999999999999',()=>{}),/must exist/);
  assert.ok(fs.existsSync(path.join(reports,old)));
});
