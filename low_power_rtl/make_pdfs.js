// Builds a PDF next to every .md file in low_power_rtl/ (notes + lab guides).
//
//   cd low_power_rtl
//   node make_pdfs.js
//
// Needs: pandoc, and Node with the `playwright` package (Chromium).
// Links between notes/labs are rewritten to point at the PDFs, and the
// self-test answers (<details>) are printed open.

const { execFileSync } = require('child_process');
const fs = require('fs');
const path = require('path');
const os = require('os');
const { chromium } = require('playwright');

const ROOT = __dirname;

function findMarkdown(dir) {
  let out = [];
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) out = out.concat(findMarkdown(p));
    else if (e.name.endsWith('.md')) out.push(p);
  }
  return out.sort();
}

const CSS = `
  @page { size: A4; margin: 16mm 14mm 18mm 14mm; }
  body { font-family: "DejaVu Sans", Arial, sans-serif, "Noto Color Emoji";
         font-size: 10.5pt; line-height: 1.45; color: #1f2328; }
  h1 { font-size: 20pt; border-bottom: 2px solid #d0d7de; padding-bottom: 4px; margin-top: 0; }
  h2 { font-size: 15pt; border-bottom: 1px solid #d0d7de; padding-bottom: 3px; margin-top: 22px; }
  h3 { font-size: 12.5pt; margin-top: 16px; }
  h1, h2, h3 { page-break-after: avoid; }
  a { color: #0969da; text-decoration: none; }
  code { font-family: "DejaVu Sans Mono", monospace, "Noto Color Emoji"; font-size: 9pt;
         background: #eff1f3; padding: 1px 4px; border-radius: 4px; }
  pre { background: #f6f8fa; border: 1px solid #d0d7de; border-radius: 6px;
        padding: 8px 10px; overflow: hidden; white-space: pre-wrap; word-break: break-word;
        page-break-inside: avoid; }
  pre code { background: none; padding: 0; font-size: 8.6pt; line-height: 1.35; }
  table { border-collapse: collapse; margin: 8px 0; width: 100%; page-break-inside: avoid; }
  th, td { border: 1px solid #d0d7de; padding: 4px 7px; vertical-align: top; font-size: 9.5pt; }
  th { background: #f6f8fa; }
  hr { border: none; border-top: 1px solid #d0d7de; margin: 18px 0; }
  blockquote { margin: 10px 0; padding: 6px 12px; border-left: 4px solid #d0d7de;
               color: #3d444d; background: #fafbfc; page-break-inside: avoid; }
  .callout.tip       { border-left-color: #1a7f37; background: #f0fff4; }
  .callout.note      { border-left-color: #0969da; background: #f0f7ff; }
  .callout.important { border-left-color: #8250df; background: #f8f3ff; }
  .callout.warning   { border-left-color: #9a6700; background: #fff8e5; }
  details { border: 1px solid #d0d7de; border-radius: 6px; padding: 5px 10px; margin: 6px 0;
            page-break-inside: avoid; }
  summary { font-weight: bold; }
  details > :not(summary) { color: #1a7f37; }
  .src { color: #57606a; font-size: 8.5pt; margin-bottom: 10px; }
  /* pandoc syntax highlighting */
  code span.kw { color: #cf222e; } code span.dt { color: #8250df; }
  code span.co { color: #6e7781; font-style: italic; } code span.dv, code span.bn { color: #0550ae; }
  code span.st { color: #0a3069; } code span.op { color: #1f2328; }
`;

function mdToHtml(mdFile) {
  let md = fs.readFileSync(mdFile, 'utf8');
  // pandoc knows "verilog", not "systemverilog"
  md = md.replace(/```systemverilog/g, '```verilog');
  let html = execFileSync('pandoc', ['-f', 'gfm', '-t', 'html5', '--highlight-style=pygments'],
                          { input: md, maxBuffer: 64 * 1024 * 1024 }).toString();

  // GitHub callouts:  > [!TIP]  →  coloured box
  html = html.replace(/<blockquote>\s*<p>\[!(TIP|NOTE|IMPORTANT|WARNING|CAUTION)\]\s*(<br \/>)?\s*/g,
    (_, kind) => `<blockquote class="callout ${kind === 'CAUTION' ? 'warning' : kind.toLowerCase()}"><p>`);
  html = html.replace(/<p>\s*<\/p>/g, '');

  // print self-test answers open
  html = html.replace(/<details>/g, '<details open>');

  // links: notes/lab guides → their PDFs
  html = html.replace(/href="([^"#:]+?)\.md(#[^"]*)?"/g, (_, p) => `href="${p}.pdf"`);
  html = html.replace(/href="(labs\/[^"\/]+\/)"/g, (_, p) => `href="${p}README.pdf"`);

  const rel = path.relative(ROOT, mdFile);
  return `<!doctype html><html><head><meta charset="utf-8"><style>${CSS}</style></head>
<body><div class="src">low_power_rtl/${rel}</div>${html}</body></html>`;
}

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'lp-pdf-'));
  for (const md of findMarkdown(ROOT)) {
    const htmlFile = path.join(tmp, 'page.html');
    fs.writeFileSync(htmlFile, mdToHtml(md));
    await page.goto('file://' + htmlFile);
    const pdf = md.replace(/\.md$/, '.pdf');
    await page.pdf({
      path: pdf, format: 'A4', printBackground: true,
      displayHeaderFooter: true,
      headerTemplate: '<span></span>',
      footerTemplate: `<div style="font-size:8px;width:100%;text-align:center;color:#888;">
        ${path.basename(md, '.md')} · page <span class="pageNumber"></span> / <span class="totalPages"></span></div>`,
      margin: { top: '16mm', bottom: '18mm', left: '14mm', right: '14mm' },
    });
    console.log('  wrote', path.relative(ROOT, pdf));
  }
  await browser.close();
  fs.rmSync(tmp, { recursive: true, force: true });
})();
