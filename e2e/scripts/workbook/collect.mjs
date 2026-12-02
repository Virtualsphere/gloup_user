// Merges Playwright JSON reports (one per phone) into per-case results for
// build.mjs. Pass = passed on every phone in the reports.
//   node collect.mjs <out.json> <overrides.json|-> <report.json>...
// overrides.json may set { HDnnn: { comment, actual, status }, _run: {...} };
// _run fills the Summary sheet: environment, devices, how, notCovered, notes, notExecuted.
import fs from 'node:fs';

const [, , OUT, OVERRIDES, ...reports] = process.argv;
const overrides = OVERRIDES && OVERRIDES !== '-' && fs.existsSync(OVERRIDES) ? JSON.parse(fs.readFileSync(OVERRIDES, 'utf8')) : {};
const DEVICE = { 'discovery-android-pixel-7': 'Android (Pixel 7)', 'discovery-ios-iphone-15': 'iOS (iPhone 15)' };
const strip = (s) => String(s ?? '').replace(/\u001b\[[0-9;]*m/g, '');

const byCase = {};
function walk(suite) {
  for (const s of suite.suites ?? []) walk(s);
  for (const spec of suite.specs ?? []) {
    const id = spec.title.match(/^(HD\d{3})/)?.[1];
    if (!id) continue;
    for (const t of spec.tests) {
      const res = t.results.at(-1) ?? {};
      const notes = [...(t.annotations ?? []), ...(res.annotations ?? [])].filter((a) => a.type === 'actual').map((a) => a.description);
      const err = strip(res.error?.message ?? res.errors?.[0]?.message ?? '');
      (byCase[id] ??= []).push({ device: DEVICE[t.projectName] ?? t.projectName, status: res.status ?? t.status, notes, err, ms: res.duration });
    }
  }
}
for (const r of reports) walk(JSON.parse(fs.readFileSync(r, 'utf8')));

/** "Expected: X / Received: Y" or the first line of the assertion. */
function shortError(err) {
  const lines = err.split('\n').map((l) => l.trim()).filter(Boolean);
  const head = lines[0]?.replace(/^Error:\s*/, '') ?? '';
  const exp = lines.find((l) => /^Expected/.test(l));
  const rec = lines.find((l) => /^Received/.test(l));
  return [head, exp, rec].filter(Boolean).join(' ').slice(0, 400);
}

const out = {};
for (const [id, runs] of Object.entries(byCase)) {
  const passed = runs.every((r) => r.status === 'passed');
  const skipped = runs.every((r) => r.status === 'skipped');
  const note = runs.find((r) => r.notes.length)?.notes.at(-1);
  let actual;
  if (passed) actual = note ?? `As expected on ${runs.map((r) => r.device).join(' and ')}`;
  else actual = [note, ...runs.map((r) => `${r.device}: ${r.status === 'passed' ? 'passed' : shortError(r.err) || r.status}`)].filter(Boolean).join('\n');
  out[id] = { status: skipped ? 'Not Executed' : passed ? 'Pass' : 'Fail', actual, comment: '', runs: runs.map(({ device, status }) => ({ device, status })) };
  if (overrides[id]) Object.assign(out[id], overrides[id]);
}
if (overrides._run) out._run = overrides._run;
fs.writeFileSync(OUT, JSON.stringify(out, null, 1));
const tally = Object.values(out).filter((r) => r.status).reduce((m, r) => ((m[r.status] = (m[r.status] ?? 0) + 1), m), {});
console.log(`${Object.keys(byCase).length} cases`, tally);
for (const [id, r] of Object.entries(out)) if (r.status === 'Fail') console.log(`FAIL ${id}: ${r.actual.replace(/\n/g, ' | ').slice(0, 300)}`);
