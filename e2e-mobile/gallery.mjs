import { readdir, writeFile, mkdir } from 'node:fs/promises';
import { join } from 'node:path';
const [dir, status] = process.argv.slice(2);
if (!dir || !/^\d+$/.test(status ?? '')) throw Error('Usage: gallery.mjs <result-dir> <exit-code>');
await mkdir(join(dir,'screenshots'), {recursive:true});
const pngs = (await readdir(join(dir,'screenshots'))).filter(n => /^[a-z0-9-]+\.png$/.test(n)).sort();
// Exact named checkpoints, not just numeric prefixes: a wrong capture must
// not silently satisfy the review gallery.
const expected = [
  '01-welcome.png',
  '02-home.png',
  '03-institution-search.png',
  '04-institution-expanded.png',
  '05-institution-details.png',
  '06-institution-course-expanded.png',
  '07-institution-empty.png',
  '08-course-search-expanded.png',
  '09-course-institution-details.png',
  '10-course-empty.png',
  '11-contact-form.png',
  '12-contact-validation.png',
  '13-contact-success.png',
  '14-contact-failure.png',
  '15-institution-personal-details.png',
  '16-institution-personal-validation.png',
  '17-institution-report-details.png',
  '18-institution-address.png',
  '19-institution-report-success.png',
  '20-course-personal-details.png',
  '21-course-report-details.png',
  '22-course-validation.png',
  '23-course-linked-completed.png',
  '24-course-manual-completed.png',
  '25-course-linked-success.png',
  '26-course-manual-success.png',
  '27-track-report.png',
  '28-reference-help.png',
  '29-reference-validation.png',
  '30-reference-not-found.png',
  '31-reference-status.png',
  '32-submitted-report-status.png',
  '33-populated-institution-directory.png',
  '34-institutions-by-province.png',
  '35-institution-multiple-campuses.png',
  '36-institution-populated-courses.png',
  '37-populated-course-directory.png',
  '38-course-multiple-institutions.png',
  '39-course-provider-details.png',
  '40-populated-institution-picker.png',
  '41-populated-course-picker.png',
  '42-all-course-institutions.png',
  '43-filtered-course-institutions.png',
  '44-institution-application-link.png',
  '45-expanded-institution-quick-details.png',
  '46-expanded-institution-course-details.png',
  '47-province-suggestions.png',
  '48-contact-retry.png',
  '49-institution-report-failure.png',
  '50-course-report-failure.png',
  '51-course-report-status.png',
  '52-manual-course-report-status.png',
  '53-status-network-failure.png',
  '54-closed-report-status.png',
  '55-institution-search-help.png',
  '56-accreditation-status-help.png',
  '57-profile-course-search-help.png',
  '58-course-search-help.png',
  '59-under-investigation-status.png',
  '60-investigation-pending-status.png',
  '61-fifty-provider-course-preview.png',
  '62-fifty-providers-full-directory.png',
  '63-fifty-providers-directory-bottom.png',
  '64-fifty-providers-filtered.png',
  '65-fifty-provider-selected-profile.png',
];
const missing = expected.filter(name=>!pngs.includes(name));
const passed = status === '0' && missing.length === 0;
const cards = pngs.map(n => '<figure><a href="screenshots/'+n+'"><img loading="lazy" src="screenshots/'+n+'" alt="'+n+'"></a><figcaption>'+n.replace(/\.png$/,'').replace(/-/g,' ')+'</figcaption></figure>').join('');
const logs = (await readdir(join(dir,'logs')).catch(()=>[])).filter(n=>/^[a-z0-9-]+\.log$/.test(n));
await writeFile(join(dir,'index.html'), `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Tertiary Verify mobile tests</title>
<style>body{font:16px system-ui;background:#f1f5f3;color:#153b27;margin:2rem}main{display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:1rem}figure{background:white;padding:1rem;margin:0;border:1px solid #ccd9d0;border-radius:12px}img{width:100%;height:510px;object-fit:contain}a{color:#176849}figcaption{margin-top:.5rem}strong{color:${passed?'#176849':'#b42318'}}</style>
<h1>Tertiary Verify mobile test report</h1><p><strong>${passed?'Passed':'Failed / incomplete'}</strong> · ${pngs.length} screenshots · exit code ${status}${missing.length?' · missing screenshot steps '+missing.join(', '):''}</p>
<p><a href="widget-results.jsonl">Widget/unit results</a> · ${logs.map(n=>'<a href="logs/'+n+'">'+n+'</a>').join(' · ')}</p><main>${cards||'<p>No device screens captured. Review logs.</p>'}</main></html>`);
if(status==='0' && missing.length) throw Error('Missing expected device screenshot steps: '+missing.join(', '));



