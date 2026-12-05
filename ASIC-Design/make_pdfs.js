// Builds a PDF next to every .md file in this folder (README, low-power, power-gating-example,
// timing, upf), or only next to the .md files named on the command line.
//
//   cd ASIC-Design
//   node make_pdfs.js                      (all guides)
//   node make_pdfs.js upf.md README.md     (only these)
//
// Needs: pandoc, and Node with the `playwright` package (Chromium).
// - Folded blocks (<details>: answers and lecture slides) are printed OPEN.
// - GitHub alert boxes (> [!TIP], > [!CAUTION], ...) are printed as coloured boxes.
// - Links between the guides are rewritten to point at the PDFs.
// - Math is rendered with MathML. Wide diagrams/waveforms are shrunk to fit the
//   page instead of wrapping, so their columns stay aligned.

const { execFileSync } = require('child_process');
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const ROOT = __dirname;

const CSS = `
  @page { size: A4; margin: 16mm 14mm 18mm 14mm; }
  body { font-family: "DejaVu Sans", Arial, sans-serif, "Noto Color Emoji";
         font-size: 10.5pt; line-height: 1.45; color: #1f2328; }
  h1 { font-size: 20pt; border-bottom: 2px solid #d0d7de; padding-bottom: 4px; margin-top: 0; }
  h2 { font-size: 15pt; border-bottom: 1px solid #d0d7de; padding-bottom: 3px; margin-top: 22px; }
  h3 { font-size: 12.5pt; margin-top: 16px; }
  h4 { font-size: 11.5pt; margin-top: 14px; }
  h5 { font-size: 10.8pt; margin-top: 12px; margin-bottom: 4px; }
  h1, h2, h3, h4, h5 { page-break-after: avoid; }
  a { color: #0969da; text-decoration: none; }
  code { font-family: "DejaVu Sans Mono", monospace, "Noto Color Emoji"; font-size: 9pt;
         background: #eff1f3; padding: 1px 4px; border-radius: 4px; }
  pre { background: #f6f8fa; border: 1px solid #d0d7de; border-radius: 6px;
        padding: 8px 10px; overflow: hidden; white-space: pre; page-break-inside: avoid; }
  pre code { background: none; padding: 0; font-size: 8.6pt; line-height: 1.35; }
  table { border-collapse: collapse; margin: 8px 0; width: 100%; }
  tr { page-break-inside: avoid; }
  th, td { border: 1px solid #d0d7de; padding: 4px 7px; vertical-align: top; font-size: 9.5pt; }
  th { background: #f6f8fa; }
  hr { border: none; border-top: 1px solid #d0d7de; margin: 18px 0; }
  blockquote { margin: 10px 0; padding: 6px 12px; border-left: 4px solid #d0d7de;
               color: #3d444d; background: #fafbfc; page-break-inside: avoid; }
  details { border: 1px solid #d0d7de; border-radius: 6px; padding: 5px 10px; margin: 6px 0; }
  summary { font-weight: bold; }
  img { max-width: 72%; height: auto; page-break-inside: avoid; display: block; margin: 6px auto; }  /* 2 slides per page */
  img[src^="img/pg/"] { max-width: 100%; }                     /* power-gating figures: full width */
  /* GitHub alert boxes */
  blockquote.alert { color: #1f2328; }
  .alert-title { font-weight: bold; margin: 2px 0 4px; }
  blockquote.alert-note      { border-left-color: #0969da; background: #f3f8ff; } .alert-note .alert-title      { color: #0969da; }
  blockquote.alert-tip       { border-left-color: #1a7f37; background: #f2fbf4; } .alert-tip .alert-title       { color: #1a7f37; }
  blockquote.alert-important { border-left-color: #8250df; background: #f8f5ff; } .alert-important .alert-title { color: #8250df; }
  blockquote.alert-warning   { border-left-color: #9a6700; background: #fff8e6; } .alert-warning .alert-title   { color: #9a6700; }
  blockquote.alert-caution   { border-left-color: #d1242f; background: #fff5f5; } .alert-caution .alert-title   { color: #d1242f; }
  math[display="block"] { margin: 8px 0; }
  .src { color: #57606a; font-size: 8.5pt; margin-bottom: 10px; }
  /* pandoc syntax highlighting */
  code span.kw { color: #cf222e; } code span.dt { color: #8250df; }
  code span.co { color: #6e7781; font-style: italic; } code span.dv, code span.bn { color: #0550ae; }
  code span.st { color: #0a3069; } code span.op { color: #1f2328; }
`;

function mdToHtml(mdFile) {
  let md = fs.readFileSync(mdFile, 'utf8');
  md = md.replace(/```systemverilog/g, '```verilog');           // pandoc knows "verilog"
  let html = execFileSync('pandoc', ['-f', 'gfm+tex_math_dollars', '-t', 'html5', '--mathml',
                                     '--highlight-style=pygments'],
                          { input: md, maxBuffer: 64 * 1024 * 1024 }).toString();
  html = html.replace(/<details>/g, '<details open>');           // print answers and slides open
  // pandoc 3.1 keeps GitHub alerts as plain quotes starting with "[!TIP]": turn them into boxes
  html = html.replace(/<blockquote>\s*<p>\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\]\s*/g, (_, t) =>
    `<blockquote class="alert alert-${t.toLowerCase()}"><p class="alert-title">${t[0] + t.slice(1).toLowerCase()}</p><p>`);
  html = html.replace(/<p>\s*<\/p>/g, '');
  html = html.replace(/href="([^"#:]+?)\.md(#[^"]*)?"/g, (_, p) => `href="${p}.pdf"`);
  const base = 'file://' + ROOT + '/';                           // so img/ and slides/ resolve
  return `<!doctype html><html><head><meta charset="utf-8"><base href="${base}">
<style>${CSS}</style></head>
<body><div class="src">ASIC-Design/${path.basename(mdFile)}</div>${html}</body></html>`;
}

(async () => {
  const browser = await chromium.launch();
  // viewport = printable A4 width (210 mm - 2 x 14 mm = 182 mm = 688 px), so widths measure like in print
  const page = await browser.newPage({ viewport: { width: 688, height: 1000 } });
  const args = process.argv.slice(2);
  const mdFiles = args.length ? args : fs.readdirSync(ROOT).filter(f => f.endsWith('.md')).sort();
  for (const name of mdFiles) {
    const md = path.join(ROOT, name);
    const htmlFile = path.join(ROOT, '.pdf_tmp.html');
    fs.writeFileSync(htmlFile, mdToHtml(md));
    await page.goto('file://' + htmlFile, { waitUntil: 'load' });
    await page.emulateMedia({ media: 'print' });
    // shrink wide code blocks (diagrams, waveforms) so they fit without wrapping
    await page.evaluate(() => {
      for (const pre of document.querySelectorAll('pre')) {
        const code = pre.querySelector('code') || pre;
        let size = parseFloat(getComputedStyle(code).fontSize);
        while (pre.scrollWidth > pre.clientWidth + 1 && size > 5) {
          size -= 0.25;
          code.style.fontSize = size + 'px';
        }
      }
    });
    const pdf = md.replace(/\.md$/, '.pdf');
    await page.pdf({
      path: pdf, format: 'A4', printBackground: true,
      displayHeaderFooter: true,
      headerTemplate: '<span></span>',
      footerTemplate: `<div style="font-size:8px;width:100%;text-align:center;color:#888;">
        ${path.basename(md, '.md')} · page <span class="pageNumber"></span> / <span class="totalPages"></span></div>`,
      margin: { top: '16mm', bottom: '18mm', left: '14mm', right: '14mm' },
    });
    fs.rmSync(htmlFile);
    console.log('  wrote', path.basename(pdf));
  }
  await browser.close();
})();
