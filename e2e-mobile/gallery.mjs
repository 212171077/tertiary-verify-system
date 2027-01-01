import { readdir, writeFile, mkdir } from 'node:fs/promises';
import { join } from 'node:path';
const [dir, status] = process.argv.slice(2);
if (!dir || !/^\d+$/.test(status ?? '')) throw Error('Usage: gallery.mjs <result-dir> <exit-code>');
await mkdir(join(dir,'screenshots'), {recursive:true});
const pngs = (await readdir(join(dir,'screenshots'))).filter(n => /^[a-z0-9-]+\.png$/.test(n)).sort();
const missing = Array.from({length:47},(_,i)=>String(i+1).padStart(2,'0'))
  .filter(prefix=>!pngs.some(name=>name.startsWith(prefix+'-')));
const passed = status === '0' && missing.length === 0;
const cards = pngs.map(n => '<figure><a href="screenshots/'+n+'"><img loading="lazy" src="screenshots/'+n+'" alt="'+n+'"></a><figcaption>'+n.replace(/\.png$/,'').replace(/-/g,' ')+'</figcaption></figure>').join('');
const logs = (await readdir(join(dir,'logs')).catch(()=>[])).filter(n=>/^[a-z0-9-]+\.log$/.test(n));
await writeFile(join(dir,'index.html'), `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Tertiary Verify mobile tests</title>
<style>body{font:16px system-ui;background:#f1f5f3;color:#153b27;margin:2rem}main{display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:1rem}figure{background:white;padding:1rem;margin:0;border:1px solid #ccd9d0;border-radius:12px}img{width:100%;height:510px;object-fit:contain}a{color:#176849}figcaption{margin-top:.5rem}strong{color:${passed?'#176849':'#b42318'}}</style>
<h1>Tertiary Verify mobile test report</h1><p><strong>${passed?'Passed':'Failed / incomplete'}</strong> · ${pngs.length} screenshots · exit code ${status}${missing.length?' · missing screenshot steps '+missing.join(', '):''}</p>
<p><a href="widget-results.jsonl">Widget/unit results</a> · ${logs.map(n=>'<a href="logs/'+n+'">'+n+'</a>').join(' · ')}</p><main>${cards||'<p>No device screens captured. Review logs.</p>'}</main></html>`);
if(status==='0' && missing.length) throw Error('Missing expected device screenshot steps: '+missing.join(', '));

