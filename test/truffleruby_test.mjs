// Headless test for the TruffleRuby lesson ("engine": "truffleruby";
// docs/HANDOVER.md §6z): its cells run on TruffleRuby 40 in a real Linux -
// unkernel, Linux compiled to WebAssembly - in a Web Worker
// (truffleruby_worker.js, truffleruby_kernel.rb), not on CRuby. The boot
// with its progress bar, every demo cell (Linux and aarch64, files and
// processes, the JIT making fib(20) fast, fib(25) after it, blocks,
// deoptimization), the exercise's two-part check (the probe in
// TruffleRuby), CRuby's explanation of a syntax error, a line mark for a
// runtime error, a cell run first that brings the cells above along,
// ■ Stop on an endless loop (Ctrl-C: the variables stay) while the page
// stays responsive - and no worker for other lessons. Needs
// html/assets/truffleruby/ (tools/vendor_truffleruby.rb). About three minutes.
//
//   BASE=http://127.0.0.1:8011/ node test/truffleruby_test.mjs   (the default: the dev server's port)
import { chromium } from './playwright.mjs';

const BASE = process.env.BASE || 'http://127.0.0.1:8011/';
// BASE is the site, whose "/" is the landing page (HANDOVER §7c); the course:
const COURSE = new URL('learn', BASE).href;
const browser = await chromium.launch();
let failures = 0;
const check = (name, cond) => { console.log(`${cond ? 'PASS' : 'FAIL'} ${name}`); if (!cond) failures++; };
const errors = [];

async function open(ctx, hash) {
  const page = await ctx.newPage();
  page.on('pageerror', e => { errors.push(e.message); console.log('[pageerror]', e.message); });
  page.on('console', m => { if (m.type() === 'error' && !m.text().startsWith('Failed to load resource')) { errors.push(m.text()); console.log('  [console.error]', m.text().slice(0, 160)); } });
  // (the legal pages exist only where the operator put them: legal_links.js asks)
  page.on('response', r => { if (r.status() >= 400 && !r.url().includes('/compile/toolchain/') && !/\/(impressum|datenschutz)\.html$/.test(r.url())) { errors.push(`${r.status()} ${r.url()}`); console.log('  [http]', r.status(), r.url()); } });
  await page.goto(COURSE + hash, { waitUntil: 'domcontentloaded' });
  await page.waitForSelector('#app', { state: 'visible', timeout: 120000 });
  await page.waitForFunction(() => window.ChunkyBridge && window.ChunkyBridge.ready, null, { timeout: 120000 });
  return page;
}
const out = (page, idx) => page.evaluate(i => {
  const el = document.getElementById('cell-out-' + i);
  return el && el.style.display !== 'none' ? el.textContent : '';
}, idx);
const codeCells = page => page.$$eval('.cell .run-cell', buttons => buttons.map(b => Number(b.getAttribute('data-idx'))));
const code = (page, idx) => page.evaluate(i => window.cellEditors[i].getValue(), idx);
async function run(page, idx, text, timeout = 90000) {
  if (text !== undefined) await page.evaluate(([i, t]) => window.setCellCode(i, t), [idx, text]);
  await page.evaluate(() => { window.__ran = null; window.addEventListener('chunky:ran', e => { window.__ran = e.detail; }, { once: true }); });
  await page.click(`.run-cell[data-idx="${idx}"]`);
  await page.waitForFunction(() => window.__ran, null, { timeout });
  return out(page, idx);
}
const responsive = async page => {
  const started = Date.now();
  await page.evaluate(() => 1 + 1);
  return Date.now() - started < 1000;
};
const timings = {};
const ctx = await browser.newContext({ locale: 'de-DE' });

// ---------- another lesson: no TruffleRuby ----------
{
  const page = await open(ctx, '#hallo');
  const requested = [];
  page.on('request', r => { if (r.url().includes('/assets/truffleruby/')) requested.push(r.url()); });
  await page.waitForTimeout(1500);
  check('a CRuby lesson starts no TruffleRuby worker', await page.evaluate(() => window.chunkyTruffleRuby.worker === null && !window.chunkyTruffleRuby.loading));
  check('...and loads none of its files', requested.length === 0);
  await page.close();
}

const page = await open(ctx, '#truffleruby');
const bootStarted = Date.now();
await page.waitForFunction(() => document.querySelector('.truffleruby-status progress'), null, { timeout: 30000 });
const bar = await page.evaluate(() => {
  const el = document.querySelector('.truffleruby-status');
  return { state: el.dataset.state, text: el.textContent, bar: !el.querySelector('progress').hidden };
});
check('the lesson starts TruffleRuby, with a status line and a progress bar', ['download', 'boot', 'ready'].includes(bar.state) && (bar.state === 'ready' || bar.bar));
check('...which says what it loads', /Linux|TruffleRuby/.test(bar.text));
await page.waitForFunction(() => window.chunkyTruffleRuby.ready, null, { timeout: 180000 });
timings.boot = Date.now() - bootStarted;
const ready = await page.textContent('.truffleruby-status');
check('TruffleRuby is ready, says the status line, with its processors', ready.includes('TruffleRuby ist bereit') && ready.includes('aarch64-linux') && /Prozessoren: \d/.test(ready));
check('...and the bar is gone', await page.evaluate(() => document.querySelector('.truffleruby-status progress').hidden));

const cells = await codeCells(page);
const cellWith = async text => {
  for (const idx of cells) if ((await code(page, idx)).includes(text)) return idx;
  return null;
};
const timed = async (name, idx) => {
  const started = Date.now();
  const text = await run(page, idx);
  timings[name] = Date.now() - started;
  return text;
};

// ---------- the demos run on TruffleRuby, in Linux ----------
const where = await timed('where', await cellWith('/proc/version'));
check('the cells run on TruffleRuby with a JIT', where.includes('truffleruby 40.') && where.includes('JIT-Compiler: true'));
check('...in Linux on an emulated ARM CPU', where.includes('Linux version') && where.includes('=> "aarch64\\n"'));
const linux = await timed('linux', await cellWith('spawn('));
check('files and processes: wc, a child shell, its parent is TruffleRuby', linux.includes('3 /tmp/speck.txt') && /Ich bin Prozess \d+, mein Elternprozess ist (\d+)[\s\S]*Prozess \1/.test(linux));
check('...and the tools next to the running Ruby', linux.includes('"gem"') && linux.includes('"truffleruby"'));
// the live display: show_rounds updates a card below the cell while it runs
const jitIdx = await cellWith('def fib');
const seen = [];
const watching = setInterval(async () => {
  try { seen.push(await page.evaluate(i => { const c = document.querySelector(`#cell-out-${i} .tr-live`); return c ? c.textContent : ''; }, jitIdx)); } catch (e) {}
}, 300);
const jit = await timed('jit', jitIdx);
clearInterval(watching);
const live = seen.filter(Boolean);
check(`the live card is there while the JIT cell runs, and changes (${new Set(live).size} states)`, live.length >= 2 && new Set(live).size >= 2);
check('...and stays after it, with the speed-up', await page.evaluate(i => /schneller[\s\S]*\d×/.test(document.querySelector(`#cell-out-${i} .tr-live`)?.textContent || ''), jitIdx));
const first = Number((jit.match(/Runde 1: ([\d.]+) ms/) || [])[1]);
const lastMatch = [...jit.matchAll(/Runde (\d+): ([\d.]+) ms/g)].at(-1);
check(`the JIT makes fib(20) fast: ${first} ms -> ${lastMatch && lastMatch[2]} ms in ${lastMatch && lastMatch[1]} rounds`,
  lastMatch && Number(lastMatch[1]) >= 3 && Number(lastMatch[2]) < 20 && first > 5 * Number(lastMatch[2]));
const fib25 = await timed('fib25', await cellWith('fib(25)'));
const fib25ms = Number((fib25.match(/=> ([\d.]+)/) || [])[1]);
check(`...and it stays compiled: fib(25) in ${fib25ms} ms (interpreted it is over a second)`, fib25ms > 0 && fib25ms < 600);
const blocks = await timed('blocks', await cellWith('quadrate_each'));
const lastEach = Number((blocks.match(/each: +[\d.]+ → ([\d.]+) ms/) || [])[1]);
const lastWhile = Number((blocks.match(/while: [\d.]+ → ([\d.]+) ms/) || [])[1]);
const blocksSeconds = Number((blocks.match(/\d+ Runden, (\d+) s/) || [])[1]);
// equal within 20 % (Benoit Daloze's point) - or, where the 50 s ran out, on its way there
check(`each and while end up equally fast (eregon): each ${lastEach} ms, while ${lastWhile} ms after ${blocksSeconds} s`,
  /\d+ Runden, \d+ s/.test(blocks) && lastEach > 0 && lastWhile > 0 &&
  (Math.abs(lastEach - lastWhile) <= Math.max(lastEach, lastWhile) / 5 ||
   (blocksSeconds >= 50 && Math.max(lastEach, lastWhile) <= 2.5 * Math.min(lastEach, lastWhile))));
const deopt = await timed('deopt', await cellWith('def plus'));
check('deoptimization: still correct for strings, arrays, rationals', deopt.includes('"Chunky Bacon"') && deopt.includes('[1, 2, 3]') && deopt.includes('2.5'));

const threads = await timed('threads', await cellWith('thread_cpu = ->'));
const cpus = await page.evaluate(() => window.chunkyTruffleRuby.cpus);
const atOnce = Number((threads.match(/= ([\d.]+) Prozessoren gleichzeitig/) || [])[1]);
check(`threads: ${atOnce} processors at once on ${cpus} CPU(s) (isolated: ${await page.evaluate(() => self.crossOriginIsolated)})`,
  /[\d.]+ s Rechnen in [\d.]+ s/.test(threads) && (cpus === 1 ? atOnce <= 1.05 : atOnce >= 1.4));
check('...with a bar per job and per processor in the live card', await page.evaluate(n => {
  const rows = [...document.querySelectorAll('.tr-live .tr-row')].map(r => r.textContent);
  return rows.filter(t => /^fib #\d/.test(t)).length >= 4 && rows.filter(t => /^CPU \d/.test(t)).length === n;
}, cpus));

// ---------- Benoit's demo and a compute race: CRuby, CRuby + YJIT, TruffleRuby, live ----------
const escape = s => s.replace(/[.+]/g, '\\$&');
// "CRuby 4.0: 5.1 s, Kerne beschäftigt 1.0" - or, where its time ran out (a slow
// device), "TruffleRuby 40: nach 17 s gestoppt, 11 % fertig, Kerne beschäftigt 2.1";
// rate = the share of the work done per second (race compares by it)
const raceLine = (text, name) => {
  const m = text.match(new RegExp(`${escape(name)}: (?:([\\d.]+) s|nach (\\d+) s gestoppt, (\\d+) % fertig), Kerne beschäftigt ([\\d.]+)`));
  if (!m) return null;
  const stopped = m[1] === undefined, s = Number(stopped ? m[2] : m[1]), done = stopped ? Number(m[3]) / 100 : 1;
  return { s, cores: Number(m[4]), stopped, done, rate: done / Math.max(s, 0.001) };
};
const raceText = r => r ? (r.stopped ? `stopped after ${r.s} s at ${Math.round(100 * r.done)} %` : `${r.s} s`) : 'missing';
// the summary names the fastest against each of the others (n lines; per job
// kind - "CRuby 4.0 (ERB): …" - where a Ruby was stopped, so then more)
const summaryLines = text => (text.match(/× schneller als |etwa gleich schnell|in der Zeit nichts fertig/g) || []).length;
const summaryOk = (text, n) => /gestoppt/.test(text) ? summaryLines(text) >= n : summaryLines(text) === n;
const demoOut = await timed('demo', await cellWith('/tmp/demo.rb'));
const dc = raceLine(demoOut, 'CRuby 4.0'), dy = raceLine(demoOut, 'CRuby 4.0 + YJIT'), dt = raceLine(demoOut, 'TruffleRuby 40');
check(`Benoit's demo ran on all three: CRuby ${raceText(dc)} / ${dc && dc.cores} cores, +YJIT ${raceText(dy)}, TruffleRuby ${raceText(dt)} / ${dt && dt.cores} cores`,
  dc && dy && dt && dc.cores <= 1.3 && dy.cores <= 1.3 && (cpus === 1 || dt.cores >= 1.4) && summaryOk(demoOut, 2));
check('...with a card per Ruby', await page.evaluate(() => {
  const titles = [...document.querySelectorAll('.tr-live .tr-title')].map(t => t.textContent);
  return ['CRuby 4.0', 'CRuby 4.0 + YJIT', 'TruffleRuby 40'].every(n => titles.includes(n));
}));
const computeOut = await timed('compute', await cellWith('/tmp/compute.rb'));
const cc = raceLine(computeOut, 'CRuby 4.0'), cy = raceLine(computeOut, 'CRuby 4.0 + YJIT'), ct = raceLine(computeOut, 'TruffleRuby 40');
// both JITs beat the interpreter clearly; between them the lesson promises nothing
check(`computing: CRuby ${raceText(cc)}, +YJIT ${raceText(cy)}, TruffleRuby ${raceText(ct)} - both JITs beat plain CRuby (work per second)`,
  cc && cy && ct && cc.done > 0 && cy.rate > 1.5 * cc.rate && ct.rate > 1.5 * cc.rate && summaryOk(computeOut, 2));
// a slow device, played by a tiny budget: every Ruby is stopped and still gets its line
const demoIdx = await cellWith('/tmp/demo.rb');
const demoCode = await code(page, demoIdx);
const tiny = await run(page, demoIdx, demoCode.replace('of: 40,', 'of: 40, budget: 1,'));
await page.evaluate(([i, c]) => window.setCellCode(i, c), [demoIdx, demoCode]);
const stoppedLines = tiny.match(/: nach \d+ s gestoppt, \d+ % fertig, Kerne beschäftigt [\d.]+/g) || [];
check(`a Ruby out of time is stopped, with how far it got (${stoppedLines.length} stopped: ${stoppedLines.join(' | ')})`,
  demoCode.includes('of: 40,') && stoppedLines.length >= 1 &&
  ['CRuby 4.0', 'CRuby 4.0 + YJIT', 'TruffleRuby 40'].every(n => raceLine(tiny, n)) && summaryOk(tiny, 2) &&
  await page.evaluate(i => /gestoppt/.test(document.querySelector(`#cell-out-${i}`)?.textContent || ''), demoIdx));

// ---------- the exercise ----------
const ex = Number(await page.getAttribute('.cell.exercise .run-cell', 'data-idx'));
await run(page, ex);
check('the starter does not pass', !(await page.getAttribute('.cell.exercise', 'class')).includes('celebrate'));
const syntax = await run(page, ex, 'def collatz_steps(n)\n  [\nend');
check('a syntax error is explained (CRuby\'s Prism, before TruffleRuby)', syntax.includes('Zeile') || syntax.includes('3 |') || syntax.includes('SyntaxError'));
const runtime = await run(page, ex, 'x = 1\nx.no_such_method');
check('a runtime error comes from TruffleRuby', runtime.includes('no_such_method'));
check('...and marks its line', await page.evaluate(i => window.cellEditors[i].getAllMarks().some(m => m.find() && m.find().from.line === 1), ex));
const solution = `def collatz_steps(n)
  steps = 0
  until n == 1
    n = n.even? ? n / 2 : 3 * n + 1
    steps += 1
  end
  steps
end

def longest_collatz(limit)
  (1...limit).map { |start| [start, collatz_steps(start)] }.max_by { |_, steps| steps }
end

p collatz_steps(27)
ms { p longest_collatz(10_000) }
`;
const started = Date.now();
const solved = await run(page, ex, solution);
timings.exercise = Date.now() - started;
check('a solution passes the check', (await page.getAttribute('.cell.exercise', 'class')).includes('celebrate'));
check('...it printed 111 and [6171, 261]', solved.includes('111') && solved.includes('[6171, 261]'));
check('...the probe in TruffleRuby said [111, 0, [6171, 261]]', await page.evaluate(() => window.chunkyTruffleRuby.lastProbe) === '[111, 0, [6171, 261]]');

// ---------- a cell run first brings the cells above along ----------
await page.evaluate(() => { location.hash = '#hallo'; });
await page.waitForFunction(() => document.querySelector('#lessonNav a.active')?.dataset.id === 'hallo', null, { timeout: 10000 });
await page.evaluate(() => { location.hash = '#truffleruby'; });
await page.waitForFunction(() => document.querySelector('#lessonNav a.active')?.dataset.id === 'truffleruby', null, { timeout: 10000 });
const fresh = await run(page, await cellWith('fib(25)'), undefined, 120000);
check('after another lesson, fib(25) alone runs the cells above first (ms and fib defined)', /=> [\d.]+/.test(fresh));

// ---------- a fresh page, the threads cell first (the cells above run before it;
// the 60 s limit counts from the cell's own start - a phone needs that) ----------
await page.evaluate(() => { location.hash = '#hallo'; });
await page.waitForFunction(() => document.querySelector('#lessonNav a.active')?.dataset.id === 'hallo', null, { timeout: 10000 });
await page.evaluate(() => { location.hash = '#truffleruby'; });
await page.waitForFunction(() => document.querySelector('#lessonNav a.active')?.dataset.id === 'truffleruby', null, { timeout: 10000 });
const firstRun = await run(page, await cellWith('thread_cpu = ->'), undefined, 300000);
check('the threads cell run first, after the cells above: it finishes and compares', /Prozessoren gleichzeitig/.test(firstRun) && !/Angehalten/.test(firstRun));

// ---------- ■ Stop on an endless loop: Ctrl-C, the variables stay ----------
await run(page, ex, 'merk = 5');
await page.evaluate(([i, t]) => window.setCellCode(i, t), [ex, 'loop { merk += 1 }']);
await page.evaluate(() => { window.__ran = null; window.addEventListener('chunky:ran', e => { window.__ran = e.detail; }, { once: true }); });
await page.click(`.run-cell[data-idx="${ex}"]`);
await page.waitForSelector(`#cell-out-${ex} .truffleruby-stop`, { timeout: 10000 });
await page.waitForTimeout(2000);
check('the page stays responsive while TruffleRuby loops', await responsive(page));
await page.click(`#cell-out-${ex} .truffleruby-stop`);
await page.waitForFunction(() => window.__ran, null, { timeout: 15000 });
check('■ Stop ends the run and says it was interrupted', (await out(page, ex)).includes('Ctrl-C'));
const kept = await run(page, ex, 'merk > 5');
check('...and the variables are still there', kept.includes('=> true'));

// ---------- TruffleRuby itself ends: a new one, in the same Linux ----------
const killed = await run(page, ex, 'Process.kill(:KILL, Process.pid)');
check('a TruffleRuby that ends itself is reported, the variables gone', killed.includes('hat sich mitten in dieser Zelle beendet'));
check('...and the next run works on a new TruffleRuby', (await run(page, ex, 'defined?(merk).inspect + " " + (6 * 7).to_s')).includes('"nil 42"'));
check('...while the status line still says ready', await page.evaluate(() => document.querySelector('.truffleruby-status').dataset.state === 'ready'));

check('no page errors', errors.filter(e => !/favicon/.test(e)).length === 0);
console.log('timings (ms):', JSON.stringify(timings));
await browser.close();
console.log(failures ? `${failures} FAILED` : 'ALL PASSED');
process.exit(failures ? 1 : 0);
