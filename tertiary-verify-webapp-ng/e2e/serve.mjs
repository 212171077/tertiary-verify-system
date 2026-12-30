// Serve only the local production build; never proxy requests to production.
import { createServer } from 'node:http';
import { createReadStream, statSync } from 'node:fs';
import { resolve, extname, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
const root = resolve(fileURLToPath(new URL('../dist/tertiary-verify-webapp/', import.meta.url)));
const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.png': 'image/png', '.jpg': 'image/jpeg', '.svg': 'image/svg+xml', '.woff': 'font/woff', '.woff2': 'font/woff2', '.ico': 'image/x-icon' };
statSync(resolve(root, 'index.html'));
createServer((req, res) => {
  const pathname = new URL(req.url, 'http://localhost').pathname;
  if (pathname === '/__e2e_health') return res.writeHead(200).end('tertiary-verify-e2e');
  let file;
  try { file = resolve(root, '.' + decodeURIComponent(pathname)); } catch { return res.writeHead(400).end(); }
  if (file !== root && !file.startsWith(root.endsWith(sep) ? root : root + sep)) return res.writeHead(403).end();
  if (pathname.startsWith('/api/')) return res.writeHead(404).end();
  try { if (!statSync(file).isFile()) throw Error(); } catch {
    if (extname(pathname)) return res.writeHead(404).end();
    file = resolve(root, 'index.html');
  }
  res.writeHead(200, { 'Content-Type': types[extname(file)] || 'application/octet-stream', 'Cache-Control': 'no-store' });
  createReadStream(file).pipe(res);
}).listen(Number(process.env.PORT || 4300), '127.0.0.1');
