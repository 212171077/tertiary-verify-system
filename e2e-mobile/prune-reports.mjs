import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const runPattern = /^tv-e2e-[a-f0-9]{16}$/;

export function recoveryDirectory(reports, create = false) {
  const dir = path.join(reports, '.recovery');
  if (create) fs.mkdirSync(dir, { recursive: true });
  if (fs.existsSync(dir)) {
    const stat = fs.lstatSync(dir);
    if (!stat.isDirectory() || stat.isSymbolicLink()) {
      throw new Error('Mobile recovery directory must be a real directory');
    }
    return dir;
  }
  return null;
}

// Keep just enough metadata to recover interrupted Docker/ADB state. Never
// retain old screenshot, log or test result files in the recovery directory.
function preserveRecovery(reports, entry, source) {
  const recovery = recoveryDirectory(reports, true);
  const record = path.join(recovery, entry);
  fs.mkdirSync(record, { recursive: true });
  if (!fs.lstatSync(record).isDirectory() || fs.lstatSync(record).isSymbolicLink()) {
    throw new Error('Invalid mobile recovery record');
  }
  fs.mkdirSync(path.join(record, 'logs'), { recursive: true });
  if (fs.lstatSync(path.join(record, 'logs')).isSymbolicLink()) {
    throw new Error('Invalid mobile recovery log directory');
  }
  const marker = path.join(record, 'logs', 'startup.log');
  if (fs.existsSync(marker)) return;
  const settings = path.join(source, 'run-settings.json');
  if (fs.existsSync(settings) && fs.lstatSync(settings).isFile()) {
    const target = path.join(record, 'run-settings.json');
    if (!fs.existsSync(target)) fs.copyFileSync(settings, target, fs.constants.COPYFILE_EXCL);
  }
  fs.writeFileSync(marker, '', { flag: 'wx' });
}

export function pruneReports(root, keepRunId, log = console.error) {
  if (!runPattern.test(keepRunId)) throw new Error('Invalid mobile run ID');
  const reports = path.join(root, 'test-results', 'mobile');
  const keep = path.join(reports, keepRunId);
  if (!fs.existsSync(keep) || !fs.lstatSync(keep).isDirectory() ||
      fs.lstatSync(keep).isSymbolicLink()) throw new Error('Latest mobile report must exist');
  let count = 0;
  for (const entry of fs.readdirSync(reports, { withFileTypes: true })) {
    if (!entry.isDirectory() || !runPattern.test(entry.name) ||
        entry.name === keepRunId) continue;
    const source = path.join(reports, entry.name);
    if (fs.existsSync(path.join(source, 'logs', 'startup.log')) &&
        !fs.existsSync(path.join(source, 'cleanup-complete'))) {
      preserveRecovery(reports, entry.name, source);
    }
    fs.rmSync(source, { recursive: true, force: true });
    count++;
  }
  log(`Retained latest mobile report ${keepRunId}; removed ${count} older run folder(s).`);
  return count;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try { pruneReports(process.argv[2], process.argv[3]); }
  catch (error) { console.error(String(error)); process.exitCode = 1; }
}
