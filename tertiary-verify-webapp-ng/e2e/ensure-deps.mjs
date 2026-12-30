// Reinstall when package files change, even if Playwright is already installed.
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';

const hash = createHash('sha256')
  .update(readFileSync('package.json'))
  .update(readFileSync('package-lock.json'))
  .digest('hex');

const stamp = 'node_modules/.tv-e2e-install-hash';
if (existsSync('node_modules/.bin/playwright') &&
    existsSync('node_modules/.bin/ng') &&
    existsSync(stamp) &&
    readFileSync(stamp, 'utf8') === hash) {
  process.exit(0);
}

const result = spawnSync('npm', ['ci'], { stdio: 'inherit' });
if (result.error) throw result.error;
if (result.status !== 0) process.exit(result.status ?? 1);
writeFileSync(stamp, hash);
