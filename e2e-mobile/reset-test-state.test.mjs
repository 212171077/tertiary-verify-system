import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import net from 'node:net';
import { resetTestState, choosePorts } from './reset-test-state.mjs';

const old = 'tv-e2e-1111111111111111';
const current = 'tv-e2e-2222222222222222';
const other = 'tv-e2e-3333333333333333';
const device = 'emulator-5554';
const preferred = [4311, 8127, 4312];
function fixture(t, { active = false, oldStack = true } = {}) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'tv-mobile-reset-'));
  t.after(() => fs.rmSync(root, { recursive: true, force: true }));
  const reports = path.join(root, 'test-results/mobile');
  for (const id of [old, current, other]) fs.mkdirSync(path.join(reports, id, 'logs'), { recursive: true });
  fs.writeFileSync(path.join(reports, old, 'logs/startup.log'), 'started');
  // Other was never started by this checkout: no startup log.
  fs.writeFileSync(path.join(reports, old, 'run-settings.json'), JSON.stringify({
    device, ports: [4411, 8227, 4412],
  }));
  const calls = [];
  const rules = new Map([['tcp:4311','tcp:4311'], ['tcp:8127','tcp:8127'],
    ['tcp:4411','tcp:4411'], ['tcp:4412','tcp:4412'],
    ['tcp:4312','tcp:9900'], ['tcp:7777','tcp:7777']]);
  const exec = (program, args, options) => {
    calls.push({ program, args, options });
    if (program === 'ps') return active ? `flutter drive --dart-define=TV_E2E_RUN_ID=${old}` : '';
    if (program === 'docker') {
      if (args[0] === 'compose') return '';
      assert.ok(args.includes(`label=com.docker.compose.project=${old}`));
      return args[0] === 'ps' && oldStack ? 'container' : '';
    }
    assert.equal(program, 'adb');
    assert.deepEqual(args.slice(0, 2), ['-s', device]);
    const action = args.slice(2).join(' ');
    if (action === 'get-state') return 'device';
    if (action === 'shell getprop sys.boot_completed') return '1';
    if (action === 'reverse --list') return [...rules].map(([a,b]) => `emulator-5554 ${a} ${b}`).join('\n');
    if (action.startsWith('reverse --remove ')) { rules.delete(args.at(-1)); return ''; }
    if (action.startsWith('shell pm list packages')) return 'package:com.tertiary.verify.tertiary_verify';
    if (action.startsWith('uninstall ')) return 'Success';
    throw new Error(action);
  };
  const pick = async (ports, reserved) => {
    assert.deepEqual(ports, preferred);
    assert.deepEqual([...reserved], [4312, 7777]);
    return [4311, 8127, 49152];
  };
  return {root, reports, calls, rules, exec, pick};
}

test('recovers only previous mobile project, app and matching stale ports', async t => {
  const f = fixture(t);
  const result = await resetTestState({...f, device, runId: current, preferred, log: () => {}});
  assert.deepEqual(result, [4311, 8127, 49152]);
  const down = f.calls.filter(c => c.program === 'docker' && c.args[0] === 'compose');
  assert.equal(down.length, 1);
  assert.equal(down[0].options.env.TV_E2E_RUN_ID, old);
  assert.ok(down[0].args.includes('-v'));
  assert.deepEqual([...f.rules], [['tcp:4312','tcp:9900'], ['tcp:7777','tcp:7777']]);
  assert.equal(f.calls.filter(c => c.args.includes('uninstall')).length, 1);
  assert.ok(fs.existsSync(path.join(f.reports, old, 'cleanup-complete')));
  assert.equal(JSON.parse(fs.readFileSync(path.join(f.reports, current, 'run-settings.json'))).ports[2], 49152);
});

test('refuses active previous run before performing destructive actions', async t => {
  const f = fixture(t, {active:true});
  await assert.rejects(resetTestState({...f, device, runId: current, preferred, log: () => {}}), /active runner/);
  assert.equal(f.calls.filter(c => c.args.includes('down') || c.args.includes('uninstall') || c.args.includes('--remove')).length, 0);
});

test('physical device rejected before any Docker or ADB action', async t => {
  const f = fixture(t);
  await assert.rejects(resetTestState({...f, device: 'physical-phone', runId: current, preferred, log: () => {}}), /dedicated emulator/);
  assert.equal(f.calls.length, 0);
});

test('finds alternative real loopback ports and leaves unrelated listeners running', async t => {
  const listener = net.createServer();
  await new Promise(resolve => listener.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise(resolve => listener.close(resolve)));
  const occupied = listener.address().port;
  const ports = await choosePorts([occupied, 4311, 8127], new Set([4311]), () => {});
  assert.equal(new Set(ports).size, 3);
  assert.ok(!ports.includes(occupied));
  assert.ok(!ports.includes(4311));
  assert.equal(listener.listening, true);
});

test('clears mappings even after previous Docker stack already stopped', async t => {
  const f = fixture(t, {oldStack:false});
  await resetTestState({...f, device, runId: current, preferred, log: () => {}});
  assert.equal(f.calls.filter(c => c.args.includes('down')).length, 0);
  assert.equal(f.calls.filter(c => c.args.includes('--remove')).length, 4);
});
