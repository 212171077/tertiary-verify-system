import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { waitForReady } from './wait-ready.mjs';

const run = 'tv-e2e-1234567812345678';
const ready = { runId: run, database: 'tertiary_verify_e2e', ready: true };
const json = (res, body, status = 200) => {
  res.writeHead(status, { 'content-type': 'application/json' });
  res.end(JSON.stringify(body));
};
async function listen(t, callback) {
  const server = createServer(callback);
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  t.after(() => { server.closeAllConnections(); return new Promise(resolve => server.close(resolve)); });
  return `http://127.0.0.1:${server.address().port}`;
}
async function servers(t, { app = res => json(res, ready), mail = res => json(res, { total: 0, messages: [] }), proxy = res => res.end('tertiary-verify-e2e-proxy') } = {}) {
  const web = await listen(t, (req, res) => {
    if (req.url === '/__e2e_health') proxy(res);
    else app(res, req);
  });
  return { run, web, mail: await listen(t, (req, res) => mail(res, req)), timeoutMs: 1000, intervalMs: 10, probeTimeoutMs: 200, log: () => {} };
}

test('ready when the real instance marker matches and empty Mailpit is reachable', async t => {
  const env = await servers(t, { mail: res => json(res, { total: 0, messages: null }) });
  await waitForReady(env);
});

test('retries an upstream 502 during Spring startup and unseeded responses', async t => {
  let probes = 0;
  const env = await servers(t, { app: res => {
    ++probes;
    if (probes === 1) json(res, {}, 502);
    else json(res, { ...ready, ready: probes >= 3 });
  } });
  const logs = [];
  await waitForReady({ ...env, log: message => logs.push(message) });
  assert.equal(probes, 3);
  assert(logs.some(line => line.includes('HTTP 502')));
  assert(logs.some(line => line.includes('not finished seeding')));
});

test('fails immediately for a different test marker', async t => {
  const env = await servers(t, { app: res => json(res, { ...ready, runId: 'other' }) });
  await assert.rejects(waitForReady(env), /WRONG_E2E_INSTANCE/);
});

test('reports the exact endpoint and HTTP status instead of generic fetch failure', async t => {
  const env = await servers(t, { mail: res => json(res, {}, 503) });
  await assert.rejects(waitForReady({ ...env, timeoutMs: 150 }), error => {
    assert(error.message.includes(env.mail + '/api/v1/messages: HTTP 503'));
    return true;
  });
});

test('reports network errors including the failing loopback endpoint', async t => {
  const env = await servers(t, { mail: res => res.destroy() });
  await assert.rejects(waitForReady({ ...env, timeoutMs: 150 }), error => {
    assert(error.message.includes(env.mail + '/api/v1/messages'));
    assert(error.message.includes('fetch failed'));
    assert(/UND_ERR_SOCKET|ECONNRESET|other side closed/i.test(error.message));
    return true;
  });
});

test('rejects unsafe, non-loopback environments before issuing requests', async () => {
  await assert.rejects(waitForReady({ run, web: 'https://example.invalid', mail: 'http://127.0.0.1:10000' }), /Unsafe test environment/);
});

test('rejects the wrong database even when the run ID matches', async t => {
  const env = await servers(t, { app: res => json(res, { ...ready, database: 'wrong_database' }) });
  await assert.rejects(waitForReady(env), /WRONG_E2E_INSTANCE/);
});

test('does not treat an arbitrary HTTP success as an initialized proxy', async t => {
  const env = await servers(t, { proxy: res => res.end('unrelated web app') });
  await assert.rejects(waitForReady({ ...env, timeoutMs: 100 }), /Unexpected HTTP proxy response/);
});

test('does not accept a generic success page in place of Mailpit', async t => {
  const env = await servers(t, { mail: res => json(res, { ready: true }) });
  await assert.rejects(waitForReady({ ...env, timeoutMs: 100 }), /Unexpected Mailpit response/);
});
