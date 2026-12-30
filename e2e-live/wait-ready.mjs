import { pathToFileURL } from 'node:url';
import { setTimeout as sleep } from 'node:timers/promises';

const localUrl = /^http:\/\/127\.0\.0\.1:\d+$/;
const readyPath = '/api/test/e2e-ready';

function describe(error) {
  const cause = error.cause;
  return cause ? `${error.message} (${cause.code ?? cause.message})` : error.message;
}

async function probe(base, path, check, timeoutMs) {
  const url = base + path;
  try {
    const response = await fetch(url, {
      signal: AbortSignal.timeout(timeoutMs),
      redirect: 'error',
    });
    if (!response.ok) return `${url}: HTTP ${response.status}`;
    return await check(response);
  } catch (error) {
    if (error.message === 'WRONG_E2E_INSTANCE') throw error;
    return `${url}: ${describe(error)}`;
  }
}

// Validate identity before any Playwright test can write to the database.
export async function waitForReady({
  run, web, mail, timeoutMs = 180_000, intervalMs = 2_000,
  probeTimeoutMs = 5_000, log = console.log,
}) {
  if (!/^tv-e2e-[a-f0-9]{16}$/.test(run ?? '') ||
      !localUrl.test(web ?? '') || !localUrl.test(mail ?? '')) {
    throw Error('Unsafe test environment');
  }
  const deadline = Date.now() + timeoutMs;
  let last = '', lastLog = 0;
  do {
    const proxy = await probe(web, '/__e2e_health', async response =>
      (await response.text()) === 'tertiary-verify-e2e-proxy' ? null : 'Unexpected HTTP proxy response', probeTimeoutMs);
    const app = await probe(web, readyPath, async response => {
      const body = await response.json();
      if (body.runId !== run || body.database !== 'tertiary_verify_e2e') throw Error('WRONG_E2E_INSTANCE');
      return body.ready === true ? null : 'Application has not finished seeding';
    }, probeTimeoutMs);
    const mailpit = await probe(mail, '/api/v1/messages', async response => {
      const body = await response.json();
      return body && typeof body.total === 'number' && (Array.isArray(body.messages) || body.messages === null) ? null : 'Unexpected Mailpit response';
    }, probeTimeoutMs);
    const status = [proxy, app, mailpit].filter(Boolean).join('; ');
    if (!status) {
      log('Seeded test app and Mailpit are ready.');
      return;
    }
    if (status !== last || Date.now() - lastLog >= 15_000) {
      log('Waiting for isolated stack: ' + status);
      lastLog = Date.now();
    }
    last = status;
    if (Date.now() < deadline) await sleep(Math.min(intervalMs, deadline - Date.now()));
  } while (Date.now() < deadline);
  throw Error('Isolated live stack did not become ready: ' + last);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const seconds = Number(process.env.E2E_READY_TIMEOUT_SECONDS ?? 180);
  if (!Number.isInteger(seconds) || seconds < 15 || seconds > 600) {
    throw Error('E2E_READY_TIMEOUT_SECONDS must be an integer between 15 and 600');
  }
  await waitForReady({
    run: process.env.TV_E2E_RUN_ID,
    web: process.env.E2E_LIVE_BASE_URL,
    mail: process.env.E2E_MAIL_URL,
    timeoutMs: seconds * 1000,
  });
}
