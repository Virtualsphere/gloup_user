// Builds Gloup_UserApp_HomeDiscovery_UITestCases_Report.xlsx (ticket #7) in the
// same layout as the other Gloup_UserApp_*_UITestCases_Report.xlsx files. The
// cases live in cases.mjs; tests/discovery.spec.ts has one test per case.
//
//   node build.mjs template <out.xlsx>                  blank (Not Executed)
//   node build.mjs template <out.xlsx> results.json     with run results
//
// results.json comes from collect.mjs (Playwright JSON reports → per case).
// `template` holds the styles and theme of the existing reports.
import fs from 'node:fs';
import zlib from 'node:zlib';
import { scenarios } from './cases.mjs';

const [, , TPL, OUT, RESULTS] = process.argv;
// Optional: { HD001: { status, actual, comment }, ..., _run: { ... } } from the Playwright run.
const results = RESULTS ? JSON.parse(fs.readFileSync(RESULTS, 'utf8')) : null;
const resultOf = (id) => results?.[id.replace('TC_GLOUP_', '')] ?? null;
// Today as an Excel date serial (days since 1899-12-30, local time).
const DATE = Math.floor((Date.now() - new Date().getTimezoneOffset() * 60_000) / 86_400_000) + 25569;
const PREFIX = 'HD';
const STATUSES = ['Pass', 'Fail', 'Not Executed'];

// ---------- shared strings ----------
const sst = [];
const sstIndex = new Map();
const esc = (s) => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const si = (s) => {
  s = String(s);
  if (!sstIndex.has(s)) { sstIndex.set(s, sst.length); sst.push(s); }
  return sstIndex.get(s);
};
const colLetter = (i) => String.fromCharCode(65 + i);
const str = (ref, s, style) => `<c r="${ref}" s="${style}" t="s"><v>${si(s)}</v></c>`;
const num = (ref, n, style) => `<c r="${ref}" s="${style}"><v>${n}</v></c>`;
const fml = (ref, f, cached, style, isStr = false) =>
  `<c r="${ref}" s="${style}"${isStr ? ' t="str"' : ''}><f>${esc(f)}</f><v>${esc(cached)}</v></c>`;
const empty = (ref, style) => `<c r="${ref}" s="${style}"/>`;

// Row height from wrapped text: Arial 12 fits about width/1.2 characters per line.
const rowHeight = (cells, widths) => {
  let lines = 1;
  cells.forEach((text, i) => {
    if (text == null) return;
    const per = Math.max(8, Math.floor(widths[i] / 1.2));
    const l = String(text).split('\n').reduce((n, part) => n + Math.max(1, Math.ceil(part.length / per)), 0);
    lines = Math.max(lines, l);
  });
  return Math.max(30, Math.min(409, lines * 15.75 + 6));
};

const HEAD = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">';
const cols = (ws) => `<cols>${ws.map((w, i) => `<col min="${i + 1}" max="${i + 1}" width="${w}" customWidth="1"/>`).join('')}</cols>`;
const TAIL = '<pageMargins left="0.7" right="0.7" top="0.75" bottom="0.75" header="0.3" footer="0.3"/></worksheet>';
const row = (r, ht, cells) => `<row r="${r}" ht="${ht}" customHeight="1">${cells.join('')}</row>`;

// ---------- number the cases ----------
let n = 0;
scenarios.forEach((sc, i) => {
  sc.id = `SC_GLOUP_${PREFIX}${String(i + 1).padStart(3, '0')}`;
  sc.first = n + 1;
  sc.cases = sc.cases.map(([sub, type, desc, path, steps, data, expected, comment]) => ({
    id: `TC_GLOUP_${PREFIX}${String(++n).padStart(3, '0')}`,
    sub, type, desc, path, data, expected, comment: comment ?? '',
    steps: steps.map((s, k) => `${k + 1}. ${s}`).join('\n'),
  }));
  sc.last = n;
});
const total = n;

// ---------- Scenarios sheet ----------
const scenarioSheet = (() => {
  const w = [34.86, 62, 50, 23.43];
  const rows = [
    row(2, 18.75, [str('A2', 'Task name:-', 1), str('B2', 'Gloup Customer App – Home & Discovery UI (Ticket #7)', 2)]),
    row(3, 56, [str('A3', 'Task description:-', 1), str('B3', 'UI Test Scenarios and Test Cases: Bottom Navigation Bar, Home header and content, Welcome Offer pop-up, Filters & Sort sheets, Category page and Favorites, aligned with Figma nodes 3-2, 5-2, 6-2, 67-2', 2)]),
    row(4, 18.75, [str('A4', 'Tester name:-', 1), results ? str('B4', 'QA (automated – Playwright)', 2) : empty('B4', 2)]),
    row(5, 18.75, [str('A5', 'Date:-', 1), num('B5', DATE, 3)]),
    row(7, 15.75, ['Scenario ID', 'Scenario Description', 'Precondition', 'No. of Test Cases'].map((t, i) => str(`${colLetter(i)}7`, t, 4))),
  ];
  scenarios.forEach((sc, i) => {
    const r = 8 + i;
    rows.push(row(r, rowHeight([null, sc.desc, sc.pre, null], w), [
      str(`A${r}`, sc.id, 5), str(`B${r}`, sc.desc, 6), str(`C${r}`, sc.pre, 6), str(`D${r}`, `${sc.first}-${sc.last}`, 7),
    ]));
  });
  return `${HEAD}<dimension ref="A2:D${7 + scenarios.length}"/><sheetViews><sheetView workbookViewId="0"/></sheetViews><sheetFormatPr defaultRowHeight="15"/>${cols(w)}<sheetData>${rows.join('')}</sheetData>${TAIL}`;
})();

// ---------- Summary sheet ----------
const watchouts = scenarios.flatMap((sc) => sc.cases.filter((c) => c.comment.startsWith('Code review: likely')).map((c) => c.id));
const checks = scenarios.flatMap((sc) => sc.cases.filter((c) => c.comment.startsWith('Code review: check')).map((c) => c.id));
const summarySheet = (() => {
  const w = [23, 30, 14, 11, 11, 17, 16];
  const rows = [
    row(1, 18, ['A', 'B', 'C', 'D', 'E', 'F', 'G'].map((c, i) => (i === 0 ? str('A1', 'Test Execution Summary', 8) : empty(`${c}1`, 8)))),
    row(3, 31.5, ['Scenario ID', 'Module', 'Total Test Cases', 'Pass', 'Fail', 'Not Executed', 'Pass % (of run)'].map((t, i) => str(`${colLetter(i)}3`, t, 4))),
  ];
  scenarios.forEach((sc, i) => {
    const r = 4 + i;
    const q = `'${sc.sheet}'`;
    const cnt = sc.cases.length;
    const count = (st) => sc.cases.filter((c) => (resultOf(c.id)?.status ?? 'Not Executed') === st).length;
    const pass = count('Pass'); const fail = count('Fail'); const ne = count('Not Executed');
    sc.tally = { pass, fail, ne };
    rows.push(row(r, 15.75, [
      str(`A${r}`, sc.id, 9),
      fml(`B${r}`, `HYPERLINK("#${q}!A1","${sc.module}")`, sc.module, 10, true),
      fml(`C${r}`, `COUNTA(${q}!A4:A1000)`, cnt, 9),
      fml(`D${r}`, `COUNTIF(${q}!M4:M1000,"Pass")`, pass, 9),
      fml(`E${r}`, `COUNTIF(${q}!M4:M1000,"Fail")`, fail, 9),
      fml(`F${r}`, `COUNTIF(${q}!M4:M1000,"Not Executed")`, ne, 9),
      (pass + fail) ? fml(`G${r}`, `IF((D${r}+E${r})=0,"-",D${r}/(D${r}+E${r}))`, pass / (pass + fail), 11) : fml(`G${r}`, `IF((D${r}+E${r})=0,"-",D${r}/(D${r}+E${r}))`, '-', 11, true),
    ]));
  });
  const t = 4 + scenarios.length;
  const last = t - 1;
  const sum = (k) => scenarios.reduce((n, sc) => n + sc.tally[k], 0);
  const [P, F, NE] = [sum('pass'), sum('fail'), sum('ne')];
  rows.push(row(t, 15.75, [
    str(`A${t}`, 'Total', 12), empty(`B${t}`, 12),
    fml(`C${t}`, `SUM(C4:C${last})`, total, 12),
    fml(`D${t}`, `SUM(D4:D${last})`, P, 12),
    fml(`E${t}`, `SUM(E4:E${last})`, F, 12),
    fml(`F${t}`, `SUM(F4:F${last})`, NE, 12),
    fml(`G${t}`, `IF((D${t}+E${t})=0,0,D${t}/(D${t}+E${t}))`, P + F ? P / (P + F) : 0, 13),
  ]));
  const run = results?._run;
  const info = run ? [
    ['Environment', run.environment, 14],
    ['Run date', DATE, 14],
    ['Devices', run.devices, 14],
    ['How it was tested', run.how, 14],
    ['Not covered', run.notCovered, 14],
    ['Re-run', 'cd e2e\nnpm run build   (after any Dart change)\nnpm run test:discovery   (both phones)\nnpm run report   (HTML report with a screenshot of every test)', 14],
    ['Run notes', run.notes, 14],
    ['Pass', 'The screen behaved as expected on both phones', 17],
    ['Fail', 'Did not behave as expected on at least one phone – see Actual Result and Comment', 18],
    ['Not Executed', run.notExecuted, 19],
  ] : [
    ['Build under test', 'Fill in: app version and build number for Android and iOS (debug builds talk to UAT; release builds talk to production).', 14],
    ['Run date', null, 14],
    ['Devices', 'Fill in. Suggested: one Android phone (Android 12+) and one iPhone (iOS 17+), plus one small screen (360×640 or iPhone SE) for the layout cases.', 14],
    ['Test data', 'Account A: logged in, wallet 250.00, 3+ favourites (one with an offer, one with 0 reviews).\nAccount B: logged in, active welcome offer on UAT.\nGuest: fresh install, tap Skip on Login.\nLocation: Anna Nagar, Chennai (GPS or picked). Countdown, expiry and empty/error cases need the backend team to change UAT data or block a request.', 14],
    ['How to test', 'Manual, on real devices, against UAT. Write what you saw in Actual Result, pick Pass / Fail / Not Executed in Status (the Summary counts update by themselves), and add bug IDs or screenshots in Comment.', 14],
    ['Watch-outs', `Code review of the current branch suggests these may fail; run them early: ${watchouts.join(', ')}.\nThese need a product or backend decision before a bug is raised: ${checks.join(', ')}.`, 14],
    ['Not covered', 'Booking and payment after Salon details, Bookings and Profile tabs, Explore search results, push notifications, and analytics events.', 14],
    ['Pass', 'The screen behaved as expected on every device tested', 17],
    ['Fail', 'Did not behave as expected on at least one device – see Actual Result and Comment', 18],
    ['Not Executed', 'Not run yet, or blocked (say why in Comment)', 19],
  ];
  const merges = ['A1:G1'];
  info.forEach(([label, text, style], i) => {
    const r = t + 2 + i;
    const cells = [str(`A${r}`, label, style), text == null ? empty(`B${r}`, 16) : typeof text === 'number' ? num(`B${r}`, text, 16) : str(`B${r}`, text, 15)];
    for (const c of ['C', 'D', 'E', 'F', 'G']) cells.push(empty(`${c}${r}`, 15));
    const ht = text == null || typeof text === 'number' ? 18 : rowHeight([null, text], [0, 99]);
    rows.push(row(r, ht, cells));
    merges.push(`B${r}:G${r}`);
  });
  const end = t + 1 + info.length;
  return `${HEAD}<dimension ref="A1:G${end}"/><sheetViews><sheetView workbookViewId="0"/></sheetViews><sheetFormatPr defaultRowHeight="15"/>${cols(w)}<sheetData>${rows.join('')}</sheetData><mergeCells count="${merges.length}">${merges.map((m) => `<mergeCell ref="${m}"/>`).join('')}</mergeCells>${TAIL}`;
})();

// ---------- test-case sheets ----------
const W = [19, 20, 30, 19, 16, 48, 38, 52, 46, 22, 44, 34, 15, 46];
const HEADERS = ['Test Case ID', 'Module', 'Sub Module', 'Scenario ID', 'TC Date', 'Test Case Description', 'Test Path', 'Test Steps', 'Test Data', 'Types of Test Cases', 'Expected Result', 'Actual Result', 'Status', 'Comment'];
const caseSheet = (sc) => {
  const rows = [
    row(1, 24, ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'].map((c, i) => (i === 0 ? str('A1', sc.desc, 20) : empty(`${c}1`, 20)))),
    row(3, 31.5, HEADERS.map((h, i) => str(`${colLetter(i)}3`, h, 21))),
  ];
  sc.cases.forEach((c, i) => {
    const r = 4 + i;
    const res = resultOf(c.id);
    const path = results ? `${c.path} · e2e/tests/discovery.spec.ts` : c.path;
    const vals = [c.id, sc.module, c.sub, sc.id, null, c.desc, path, c.steps, c.data, c.type, c.expected, res?.actual ?? '', res?.status ?? 'Not Executed', res ? (res.comment ?? '') : c.comment];
    rows.push(row(r, rowHeight(vals, W), vals.map((v, k) => {
      const ref = `${colLetter(k)}${r}`;
      if (k === 4) return num(ref, DATE, 22);
      if (v === '') return empty(ref, 6);
      return str(ref, v, k === 12 ? 24 : 6);
    })));
  });
  const end = 3 + sc.cases.length;
  const cf = STATUSES.map((s, i) => `<cfRule type="cellIs" dxfId="${i}" priority="${i + 1}" operator="equal"><formula>"${s}"</formula></cfRule>`).join('');
  return `${HEAD}<dimension ref="A1:N${end}"/><sheetViews><sheetView workbookViewId="0"><pane ySplit="3" topLeftCell="A4" activePane="bottomLeft" state="frozen"/><selection pane="bottomLeft" activeCell="L4" sqref="L4"/></sheetView></sheetViews><sheetFormatPr defaultRowHeight="15"/>${cols(W)}<sheetData>${rows.join('')}</sheetData><mergeCells count="1"><mergeCell ref="A1:H1"/></mergeCells><conditionalFormatting sqref="M4:M1000">${cf}</conditionalFormatting><dataValidations count="1"><dataValidation type="list" allowBlank="1" showErrorMessage="1" errorTitle="Status" error="Pick Pass, Fail or Not Executed" sqref="M4:M1000"><formula1>"${STATUSES.join(',')}"</formula1></dataValidation></dataValidations>${TAIL}`;
};

// ---------- styles: template + a centred Status style (24) + dxfs ----------
let styles = fs.readFileSync(`${TPL}/xl/styles.xml`, 'utf8');
styles = styles
  .replace('<cellXfs count="24">', '<cellXfs count="25">')
  .replace('</cellXfs>', '<xf numFmtId="0" fontId="3" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="top" wrapText="1"/></xf></cellXfs>')
  .replace('<dxfs count="0"/>', '<dxfs count="3">'
    + '<dxf><font><color rgb="FF274E13"/></font><fill><patternFill patternType="solid"><bgColor rgb="FFD9EAD3"/></patternFill></fill></dxf>'
    + '<dxf><font><color rgb="FF990000"/></font><fill><patternFill patternType="solid"><bgColor rgb="FFF4CCCC"/></patternFill></fill></dxf>'
    + '<dxf><font><color rgb="FF7F6000"/></font><fill><patternFill patternType="solid"><bgColor rgb="FFFFF2CC"/></patternFill></fill></dxf>'
    + '</dxfs>');
if (!styles.includes('<cellXfs count="25">') || !styles.includes('<dxfs count="3">')) throw new Error('styles template changed');

// ---------- package ----------
const sheets = [
  { name: 'Scenarios', xml: scenarioSheet },
  { name: 'Summary', xml: summarySheet },
  ...scenarios.map((sc) => ({ name: sc.sheet, xml: caseSheet(sc) })),
];
sheets.forEach((s) => { if (s.name.length > 31 || /[\\/?*[\]:]/.test(s.name)) throw new Error(`bad sheet name ${s.name}`); });

const files = {
  '[Content_Types].xml': `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>${sheets.map((_, i) => `<Override PartName="/xl/worksheets/sheet${i + 1}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>`).join('')}<Override PartName="/xl/theme/theme1.xml" ContentType="application/vnd.openxmlformats-officedocument.theme+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/><Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/><Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/><Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/></Types>`,
  '_rels/.rels': fs.readFileSync(`${TPL}/_rels/.rels`, 'utf8'),
  'docProps/app.xml': `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties" xmlns:vt="http://schemas.openxmlformats.org/officeDocument/2006/docPropsVTypes"><Application>Microsoft Excel</Application><DocSecurity>0</DocSecurity><ScaleCrop>false</ScaleCrop><HeadingPairs><vt:vector size="2" baseType="variant"><vt:variant><vt:lpstr>Worksheets</vt:lpstr></vt:variant><vt:variant><vt:i4>${sheets.length}</vt:i4></vt:variant></vt:vector></HeadingPairs><TitlesOfParts><vt:vector size="${sheets.length}" baseType="lpstr">${sheets.map((s) => `<vt:lpstr>${esc(s.name)}</vt:lpstr>`).join('')}</vt:vector></TitlesOfParts><LinksUpToDate>false</LinksUpToDate><SharedDoc>false</SharedDoc><HyperlinksChanged>false</HyperlinksChanged><AppVersion>16.0300</AppVersion></Properties>`,
  'docProps/core.xml': `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" xmlns:dcmitype="http://purl.org/dc/dcmitype/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"><dc:creator>QA</dc:creator><dc:title>Gloup Customer App – Home &amp; Discovery UI test cases</dc:title><cp:lastModifiedBy>QA</cp:lastModifiedBy><dcterms:created xsi:type="dcterms:W3CDTF">2026-12-02T10:50:00Z</dcterms:created><dcterms:modified xsi:type="dcterms:W3CDTF">2026-12-02T10:50:00Z</dcterms:modified></cp:coreProperties>`,
  'xl/workbook.xml': `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><workbookPr defaultThemeVersion="164011"/><bookViews><workbookView activeTab="0"/></bookViews><sheets>${sheets.map((s, i) => `<sheet name="${esc(s.name)}" sheetId="${i + 1}" r:id="rId${i + 4}"/>`).join('')}</sheets><calcPr calcId="171027" fullCalcOnLoad="1"/></workbook>`,
  'xl/_rels/workbook.xml.rels': `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme" Target="theme/theme1.xml"/><Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/sharedStrings" Target="sharedStrings.xml"/>${sheets.map((_, i) => `<Relationship Id="rId${i + 4}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet${i + 1}.xml"/>`).join('')}</Relationships>`,
  'xl/styles.xml': styles,
  'xl/theme/theme1.xml': fs.readFileSync(`${TPL}/xl/theme/theme1.xml`, 'utf8'),
};
sheets.forEach((s, i) => { files[`xl/worksheets/sheet${i + 1}.xml`] = s.xml; });
// Shared strings last: every sheet has registered its strings by now.
files['xl/sharedStrings.xml'] = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="${sst.length}" uniqueCount="${sst.length}">${sst.map((s) => `<si><t xml:space="preserve">${esc(s)}</t></si>`).join('')}</sst>`;

// ---------- minimal zip writer (deflate) ----------
const crcTable = new Int32Array(256).map((_, k) => { let c = k; for (let j = 0; j < 8; j++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1; return c; });
const crc32 = (buf) => { let c = -1; for (const b of buf) c = crcTable[(c ^ b) & 0xff] ^ (c >>> 8); return (c ^ -1) >>> 0; };
const locals = []; const centrals = []; let offset = 0;
for (const [name, text] of Object.entries(files)) {
  const data = Buffer.from(text, 'utf8');
  const comp = zlib.deflateRawSync(data, { level: 9 });
  const nameBuf = Buffer.from(name, 'utf8');
  const crc = crc32(data);
  const lh = Buffer.alloc(30);
  lh.writeUInt32LE(0x04034b50, 0); lh.writeUInt16LE(20, 4); lh.writeUInt16LE(0x0800, 6); lh.writeUInt16LE(8, 8);
  lh.writeUInt16LE(0, 10); lh.writeUInt16LE(0x5d82, 12); lh.writeUInt32LE(crc, 14);
  lh.writeUInt32LE(comp.length, 18); lh.writeUInt32LE(data.length, 22); lh.writeUInt16LE(nameBuf.length, 26); lh.writeUInt16LE(0, 28);
  const ch = Buffer.alloc(46);
  ch.writeUInt32LE(0x02014b50, 0); ch.writeUInt16LE(20, 4); ch.writeUInt16LE(20, 6); ch.writeUInt16LE(0x0800, 8); ch.writeUInt16LE(8, 10);
  ch.writeUInt16LE(0, 12); ch.writeUInt16LE(0x5d82, 14); ch.writeUInt32LE(crc, 16); ch.writeUInt32LE(comp.length, 20);
  ch.writeUInt32LE(data.length, 24); ch.writeUInt16LE(nameBuf.length, 28); ch.writeUInt32LE(offset, 42);
  locals.push(lh, nameBuf, comp); centrals.push(ch, nameBuf);
  offset += 30 + nameBuf.length + comp.length;
}
const cd = Buffer.concat(centrals);
const end = Buffer.alloc(22);
end.writeUInt32LE(0x06054b50, 0); end.writeUInt16LE(Object.keys(files).length, 8); end.writeUInt16LE(Object.keys(files).length, 10);
end.writeUInt32LE(cd.length, 12); end.writeUInt32LE(offset, 16);
fs.writeFileSync(OUT, Buffer.concat([...locals, cd, end]));
console.log(`Wrote ${OUT}: ${sheets.length} sheets, ${total} test cases`);
scenarios.forEach((sc) => console.log(`  ${sc.id} ${sc.sheet}: ${sc.cases.length} (${sc.first}-${sc.last})`));
console.log('Watch-outs:', watchouts.join(', '), '| Checks:', checks.join(', '));
