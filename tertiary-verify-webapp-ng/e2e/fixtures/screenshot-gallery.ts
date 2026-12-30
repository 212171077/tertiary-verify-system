import type { FullConfig, Reporter, TestCase, TestResult } from '@playwright/test/reporter';
import { mkdirSync, copyFileSync, writeFileSync, rmSync } from 'node:fs';
import { join } from 'node:path';

type Options = { outputDir: string };
type Entry = { project: string; title: string; name: string; file: string; status: string; retry: number };
const escape = (value: string) => value.replace(/[&<>"']/g, character => ({
  '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'
}[character]!));

/** A portable gallery of image attachments from this run, including failed tests.
 * The standard Playwright HTML report continues to contain those attachments. */
export default class ScreenshotGallery implements Reporter {
  private entries: Entry[] = [];
  private started = false;
  constructor(private options: Options) {}
  onBegin(_config: FullConfig) {
    this.entries = [];
    this.started = false;
  }
  onTestEnd(test: TestCase, result: TestResult) {
    // Collect-only (--list) must not delete the previous gallery.
    if (!this.started) {
      this.started = true;
      rmSync(this.options.outputDir, { recursive: true, force: true });
      mkdirSync(join(this.options.outputDir, 'images'), { recursive: true });
    }
    for (const attachment of result.attachments) {
      if (attachment.contentType !== 'image/png' || (!attachment.path && !attachment.body)) continue;
      const file = 'images/' + String(this.entries.length + 1).padStart(4, '0') + '.png';
      const destination = join(this.options.outputDir, file);
      if (attachment.path) copyFileSync(attachment.path, destination);
      else writeFileSync(destination, attachment.body!);
      this.entries.push({
        project: test.parent.project()?.name || 'default',
        title: test.titlePath().slice(2).join(' › '),
        name: attachment.name,
        file, status: result.status, retry: result.retry
      });
    }
  }
  onEnd() {
    if (!this.started) return;
    const ordered = [...this.entries].sort((a, b) => a.project.localeCompare(b.project) || a.title.localeCompare(b.title));
    const projects = [...new Set(ordered.map(entry => entry.project))];
    writeFileSync(join(this.options.outputDir, 'manifest.json'), JSON.stringify(ordered, null, 2));
    const sections = projects.map(project => {
      const entries = ordered.filter(entry => entry.project === project);
      return '<section><h2>' + escape(project) + ' (' + entries.length + ')</h2><div class="grid">' + entries.map(entry =>
        '<article data-status="' + escape(entry.status) + '"><a href="' + entry.file + '" target="_blank" rel="noopener"><img loading="lazy" src="' + entry.file + '" alt="' + escape(entry.name) + '"></a>' +
        '<div class="caption"><strong>' + escape(entry.name) + '</strong><span>' + escape(entry.title) + '</span><small>' + escape(entry.status) +
        (entry.retry ? ' · retry ' + entry.retry : '') + '</small></div></article>'
      ).join('') + '</div></section>';
    }).join('');
    writeFileSync(join(this.options.outputDir, 'index.html'), `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Tertiary Verify — screenshot gallery</title><style>
*{box-sizing:border-box}body{font:15px system-ui,sans-serif;background:#f5f7fa;color:#173349;margin:0;padding:24px}main{max-width:1600px;margin:auto}
.filters{display:flex;flex-wrap:wrap;gap:12px;align-items:center;padding:12px;background:white;border:1px solid #e2e8f0;border-radius:10px}.filters input,.filters select{font:inherit;padding:8px;border:1px solid #b5c1cd;border-radius:6px;max-width:100%}.filters input{flex:1;min-width:180px}[hidden]{display:none!important}
h1{margin:0 0 8px}p{color:#526577}h2{text-transform:capitalize;margin-top:32px}.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,300px),1fr));gap:16px}
article{background:white;border:1px solid #e2e8f0;border-radius:12px;overflow:hidden}article a{display:block;background:#e9edf2}img{display:block;width:100%;height:250px;object-fit:contain;object-position:top}
.caption{padding:12px;display:grid;gap:6px;overflow-wrap:anywhere}.caption span,.caption small{color:#526577}a{color:#086da5}
</style></head><body><main><h1>Tertiary Verify screenshot gallery</h1><p>${ordered.length} screenshots from this test run. Click any image to open the full PNG. Only browser tests generate screenshots; API-only tests have no page.</p>
<p><a href="../html/index.html">Open the Playwright test report</a></p><div class="filters"><label for="search">Find a page</label><input id="search" type="search" placeholder="e.g. institution, profile, login"><label for="status">Status</label><select id="status"><option value="">All results</option><option value="passed">Passed</option><option value="failed">Failed</option><option value="timedOut">Timed out</option></select><span id="shown" role="status"></span></div>${sections || '<p>No browser screenshots were captured in this run.</p>'}</main><script>const search=document.getElementById('search'),statusFilter=document.getElementById('status'),shown=document.getElementById('shown');function filter(){let n=0;const q=search.value.trim().toLowerCase();for(const section of document.querySelectorAll('section')){let sectionCount=0;for(const card of section.querySelectorAll('article')){const match=card.textContent.toLowerCase().includes(q)&&(!statusFilter.value||card.dataset.status===statusFilter.value);card.hidden=!match;if(match){n++;sectionCount++}}section.hidden=sectionCount===0}shown.textContent=n+' images shown'}search.addEventListener('input',filter);statusFilter.addEventListener('change',filter);filter();</script></body></html>`);
    console.log('Screenshot gallery: ' + join(this.options.outputDir, 'index.html'));
  }
}
