import fs from 'node:fs';
import path from 'node:path';
import net from 'node:net';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { recoveryDirectory } from './prune-reports.mjs';

const runPattern = /^tv-e2e-[a-f0-9]{16}$/;
const devicePattern = /^emulator-[0-9]+$/;
const appId = 'com.tertiary.verify.tertiary_verify';
const validPort = p => Number.isInteger(Number(p)) && Number(p) >= 1024 && Number(p) <= 65535;

function command(program, args, options = {}) {
  const result = spawnSync(program, args, { encoding: 'utf8', timeout: 90000, ...options });
  if (result.error || result.status !== 0) {
    throw new Error(`${program} ${args.join(' ')} failed: ${result.error || result.stderr || result.status}`);
  }
  return result.stdout.trim();
}

// Keep all selected sockets open until the complete set is available.
export async function choosePorts(preferred, reserved, log = console.error) {
  const sockets = [];
  const selected = [];
  const bind = port => new Promise((resolve, reject) => {
    const socket = net.createServer();
    socket.once('error', reject);
    socket.listen(port, '127.0.0.1', () => resolve(socket));
  });
  try {
    for (const port of preferred) {
      let socket;
      if (!reserved.has(port) && !selected.includes(port)) {
        try { socket = await bind(port); }
        catch (error) {
          if (!['EADDRINUSE', 'EACCES'].includes(error.code)) throw error;
        }
      }
      for (let attempt = 0; !socket && attempt < 30; attempt++) {
        const candidate = await bind(0);
        if (reserved.has(candidate.address().port)) {
          await new Promise(resolve => candidate.close(resolve));
          continue;
        }
        socket = candidate;
      }
      if (!socket) throw new Error('Could not allocate a free loopback test port');
      sockets.push(socket);
      const actual = socket.address().port;
      selected.push(actual);
      if (actual !== port) log(`Port ${port} belongs to another process; using ${actual} instead.`);
    }
    return selected;
  } finally {
    await Promise.all(sockets.map(socket => new Promise(resolve => socket.close(resolve))));
  }
}

export async function resetTestState({ root, device, runId, preferred, exec = command, log = console.error, pick = choosePorts }) {
  if (!runPattern.test(runId) || !devicePattern.test(device) ||
      preferred.length !== 3 || preferred.some(p => !validPort(p)) ||
      new Set(preferred.map(Number)).size !== 3) {
    throw new Error('Expected dedicated emulator, valid run ID and three distinct test ports.');
  }
  const ports = preferred.map(Number);
  const reports = path.join(root, 'test-results', 'mobile');
  const ownedMappings = new Set([4311, 4312, 8127, ...ports]);
  const recoverable = [];
  // A prior report with startup.log is proof this checkout started that
  // exact randomly named mobile test project. Never scan/prune all of Docker.
  const archived = recoveryDirectory(reports);
  const candidates = [reports, ...(archived ? [archived] : [])].flatMap(parent =>
    fs.readdirSync(parent, { withFileTypes: true }).map(entry => ({parent, entry})));
  for (const {parent, entry} of candidates) {
    const old = entry.name;
    const dir = path.join(parent, old);
    if (!entry.isDirectory() || old === runId || !runPattern.test(old) ||
        !fs.existsSync(path.join(dir, 'logs', 'startup.log')) ||
        fs.existsSync(path.join(dir, 'cleanup-complete'))) continue;

    let saved = {};
    try { saved = JSON.parse(fs.readFileSync(path.join(dir, 'run-settings.json'), 'utf8')); }
    catch { /* Old runner did not write metadata; default ports are known. */ }
    if (saved.device === device && Array.isArray(saved.ports)) {
      for (const p of saved.ports) if (validPort(p)) ownedMappings.add(Number(p));
    }
    const label = `label=com.docker.compose.project=${old}`;
    const containers = exec('docker', ['ps', '-aq', '--filter', label]);
    const volumes = exec('docker', ['volume', 'ls', '-q', '--filter', label]);
    const networks = exec('docker', ['network', 'ls', '-q', '--filter', label]);
    if (containers || volumes || networks) {
      // Do not tear down an older runner that is still executing.
      const processes = exec('ps', ['-eo', 'args']);
      if (processes.split('\n').some(line =>
        line.includes(`--dart-define=TV_E2E_RUN_ID=${old}`) ||
        line.includes(`--project-name ${old}`) && /\bup\b/.test(line))) {
        throw new Error(`Test project ${old} still has an active runner. Stop that run first.`);
      }
      log(`Removing previous mobile test stack ${old}`);
      const args = ['compose', '--env-file', path.join(root, 'e2e-live/compose.env'),
        '--project-name', old, '--file', path.join(root, 'docker-compose.e2e.yml'),
        '--file', path.join(root, 'docker-compose.mobile-e2e.yml'),
        'down', '-v', '--remove-orphans'];
      const out = exec('docker', args, {
        env: { ...process.env, TV_E2E_RUN_ID: old, COMPOSE_PROJECT_NAME: old,
          E2E_WEB_PORT: String(validPort(saved.ports?.[0]) ? saved.ports[0] : 4311),
          E2E_MAIL_PORT: String(validPort(saved.ports?.[1]) ? saved.ports[1] : 8127) },
      });
      if (out) log(out);
    }
    if (!saved.device || saved.device === device) recoverable.push(dir);
    // Keep reports. Do not mark cleanup complete until emulator state is also reset.
  }

  const adb = args => exec('adb', ['-s', device, ...args]);
  const mappings = () => adb(['reverse', '--list']).split('\n')
    .map(line => line.trim().split(/\s+/).slice(-2))
    .filter(parts => parts.length === 2 && parts[0].startsWith('tcp:'));
  if (adb(['get-state']) !== 'device' || adb(['shell', 'getprop', 'sys.boot_completed']) !== '1') {
    throw new Error(`${device} is no longer ready`);
  }
  for (const [local, remote] of mappings()) {
    if (local === remote && ownedMappings.has(Number(local.slice(4)))) {
      log(`Removing stale test mapping ${local}`);
      adb(['reverse', '--remove', local]);
    }
  }
  // User explicitly requested a clean dedicated test emulator on each run.
  // Inspect installed packages first; never reset or uninstall other apps.
  const packages = adb(['shell', 'pm', 'list', 'packages', appId]);
  if (packages.split('\n').some(line => line.trim() === `package:${appId}`)) {
    log(`Removing the previous Tertiary Verify test installation from ${device}`);
    adb(['uninstall', appId]);
  }
  for (const dir of recoverable) {
    if (archived && path.dirname(dir) === archived) {
      fs.rmSync(dir, { recursive: true, force: true });
    } else {
      fs.writeFileSync(path.join(dir, 'cleanup-complete'), 'recovered\n');
    }
  }
  if (archived && fs.readdirSync(archived).length === 0) fs.rmdirSync(archived);
  const reserved = new Set(mappings().map(([port]) => Number(port.slice(4))));
  const selected = await pick(ports, reserved, log);
  fs.writeFileSync(path.join(reports, runId, 'run-settings.json'),
    JSON.stringify({device, ports: selected}, null, 2) + '\n');
  log(`Using API ${selected[0]}, Mailpit ${selected[1]}, screenshots ${selected[2]}`);
  return selected;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const [root, device, runId, ...preferred] = process.argv.slice(2);
  const logPath = path.join(root, 'test-results', 'mobile', runId, 'logs', 'preflight.log');
  const log = message => {
    console.error(message);
    fs.appendFileSync(logPath, message + '\n');
  };
  try {
    const ports = await resetTestState({root, device, runId, preferred, log});
    process.stdout.write(ports.join(' ') + '\n');
  } catch (error) {
    log(String(error));
    process.exitCode = 1;
  }
}
