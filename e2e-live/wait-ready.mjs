const run = process.env.TV_E2E_RUN_ID;
const web = process.env.E2E_LIVE_BASE_URL;
const mail = process.env.E2E_MAIL_URL;
if (!/^tv-e2e-[a-f0-9]{16}$/.test(run ?? '') ||
    !/^http:\/\/127\.0\.0\.1:\d+$/.test(web ?? '') ||
    !/^http:\/\/127\.0\.0\.1:\d+$/.test(mail ?? '')) throw Error('Unsafe test environment');
const deadline = Date.now() + 180_000;
let reason = '';
while (Date.now() < deadline) {
  try {
    const status = await fetch(web + '/api/test/e2e-ready', { signal: AbortSignal.timeout(5000), redirect: 'error' });
    if (status.ok) {
      const body = await status.json();
      if (body.runId !== run || body.database !== 'tertiary_verify_e2e') throw Error('WRONG_E2E_INSTANCE');
      const mailStatus = await fetch(mail + '/api/v1/messages', { signal: AbortSignal.timeout(5000), redirect: 'error' });
      if (body.ready && mailStatus.ok) {
        console.log('Seeded test app and Mailpit are ready.');
        process.exit(0);
      }
    }
    reason = 'waiting for seed or mail service';
  } catch(e) {
    if (e.message === 'WRONG_E2E_INSTANCE') throw e;
    reason = e.message;
  }
  await new Promise(resolve => setTimeout(resolve, 2000));
}
throw Error('Isolated live stack did not become ready: ' + reason);
