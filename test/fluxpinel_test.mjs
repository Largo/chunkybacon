// The lesson `fluxpinel` in a browser: every cell runs on Fluxpinel, the
// interpreter on Spinel's runtime, as WebAssembly (html/assets/spinel/<stamp>/
// fluxpinel.wasm, built with Spinel by ruby tools/build_spinel.rb), in a run
// worker of html/spinel/; the widget is the shell's (html/shell/spinel.rb).
//
//   BASE=http://127.0.0.1:8011/ LANGS=en,de node test/fluxpinel_test.mjs   (~1 min)
import { chromium } from './playwright.mjs';

const BASE = process.env.BASE || 'http://127.0.0.1:8011/';
// BASE is the site, whose "/" is the landing page (HANDOVER §7c); the course:
const COURSE = new URL('learn', BASE).href;
const LANGS = (process.env.LANGS || 'en').split(',');
const manifest = await fetch(new URL('assets/spinel/manifest.json', BASE)).then((r) => (r.ok ? r.json() : null), () => null);
if (!manifest || !manifest.sizes || !manifest.sizes['fluxpinel.wasm']) {
  console.log('SKIP html/assets/spinel/ has no fluxpinel.wasm there: ruby tools/build_spinel.rb');
  process.exit(0);
}

const browser = await chromium.launch();
let failures = 0;
const check = (name, cond, detail = '') => {
  console.log(`${cond ? 'PASS' : 'FAIL'} ${name}${detail && !cond ? ' - ' + detail : ''}`);
  if (!cond) failures++;
};
const errors = [];

// what each cell prints on Fluxpinel (the same in every language)
const EXPECT = [
  { name: 'engine', fluxpinel: /spinel\n4\.0\.\d+\n1267650600228229401496703205376/, cruby: 'differs' },
  { name: 'method_missing', fluxpinel: /localhost:8080\ntrue\nrescued NoMethodError: undefined method 'colour' for an instance of Settings/, cruby: 'same' },
  { name: 'define_method', fluxpinel: /\[false, true, true\]\n\[:blue\?, :green\?, :red\?, :to_blue, :to_green, :to_red\]/, cruby: 'same' },
  { name: 'eval', fluxpinel: /42\n1 \+ 2 => 3\n\(1\.\.10\)\.sum => 55\n%w\[b c a\]\.sort => \["a", "b", "c"\]\ntwice\(x\) => 20/, cruby: 'same' },
  { name: 'plugins', fluxpinel: /Upcase +CHUNKY BACON\nReverse +nocab yknuhc\nCount +chunky bacon \(12 letters\)/, cruby: 'same' },
  { name: 'logq', fluxpinel: /5xx: 2 rows\nPOST by path: \{"\/api\/users" => 2, "\/login" => 1\}\nAPI errors: 3\n\[:count_by_path, :method_missing, :size, :where_path, :where_status, :where_verb\]/, cruby: 'same' }
];
const SAME = { en: /CRuby prints exactly the same/, de: /CRuby gibt genau dasselbe aus/, ja: /CRubyもまったく同じものを出力します/,
               fr: /CRuby affiche exactement la même chose/, it: /CRuby stampa esattamente lo stesso/ };
const DIFFERS = { en: /CRuby prints something else/, de: /CRuby gibt etwas anderes aus/, ja: /CRubyは違うものを出力します/,
                  fr: /CRuby affiche autre chose/, it: /CRuby stampa qualcos'altro/ };

for (const lang of LANGS) {
  const page = await browser.newPage({ locale: lang === 'en' ? 'en-US' : `${lang}-${lang.toUpperCase()}` });
  // a 404 is judged by its address below: these are not in git (the
  // operator's legal pages, the toolchain of the 📦 Program button)
  page.on('console', (m) => {
    if (m.type() === 'error' && !m.text().startsWith('Failed to load resource')) { errors.push(m.text()); console.log('[console.error]', m.text()); }
  });
  page.on('response', (r) => {
    if (r.status() >= 400 && !/\/(impressum|datenschutz)\.html$|\/compile\/toolchain\//.test(r.url())) {
      errors.push(`${r.status()} ${r.url()}`);
      console.log('[http]', r.status(), r.url());
    }
  });
  page.on('pageerror', (e) => { errors.push(e.message); console.log('[pageerror]', e.message); });
  const out = (idx) => page.evaluate((i) => document.getElementById(`cell-out-${i}`).innerText, idx);
  const until = (fn, arg, timeout = 60000) => page.waitForFunction(fn, arg, { timeout }).then(() => true, () => false);
  // a run anew: the old output goes first, so that waiting sees the new one
  const rerun = async (i, code) => {
    await page.evaluate(([n, c]) => { window.cellEditors[n].setValue(c); document.getElementById(`cell-out-${n}`).innerHTML = ''; }, [i, code]);
    await page.click(`.run-cell[data-idx="${i}"]`);
  };
  const settled = (i) => {
    const box = document.querySelector(`#cell-out-${i} .flux-box`);
    return box && box.querySelector('.spinel-compare, .spinel-problem');
  };

  await page.goto(`${COURSE}?lang=${lang}#fluxpinel`, { waitUntil: 'domcontentloaded' });
  await page.waitForSelector('#app', { state: 'visible', timeout: 120000 });
  check(`${lang}: the lesson opens`, (await page.textContent('#lessonBody h2')).includes('Fluxpinel'));
  const cells = await page.$$eval('.cell:not(.exercise) .run-cell', (b) => b.map((x) => x.getAttribute('data-idx')));
  check(`${lang}: ${EXPECT.length} demo cells`, cells.length === EXPECT.length, String(cells.length));

  // which Ruby a block shows: the label above every cell, and what Spinel
  // prints for the two cells it refuses
  const labels = await page.$$eval('.cell .cell-ruby', (p) => p.map((x) => x.textContent));
  check(`${lang}: every cell names its Rubies`, labels.length === EXPECT.length + 1 && labels.every((l) => l === 'Fluxpinel + CRuby'), labels.join(' | '));
  const says = await page.$$eval('.lessonText figure.says', (f) => f.map((x) => x.innerText));
  check(`${lang}: what Spinel prints for define_method and eval`, says.length === 2 && says.every((s) => /^Spinel\s/i.test(s)) &&
    /main\.rb:4: Module#define_method with a non-literal name is not supported/.test(says[0]) &&
    /main\.rb:3: unsupported eval of a runtime string/.test(says[1]), says.join(' | '));

  for (let n = 0; n < EXPECT.length && n < cells.length; n++) {
    const e = EXPECT[n];
    const idx = cells[n];
    const started = Date.now();
    await page.click(`.run-cell[data-idx="${idx}"]`);
    const ok = await until(settled, idx);
    const text = await out(idx);
    check(`${lang} ${e.name}: Fluxpinel ran it (${Date.now() - started} ms)`, ok && /Fluxpinel/.test(text), text);
    const fluxOut = await page.evaluate((i) => (document.querySelector(`#cell-out-${i} .flux-box .spinel-out`) || {}).textContent || '', idx);
    check(`${lang} ${e.name}: its output`, e.fluxpinel.test(fluxOut), fluxOut);
    check(`${lang} ${e.name}: CRuby ${e.cruby}`, (e.cruby === 'same' ? SAME : DIFFERS)[lang].test(text), text);
    check(`${lang} ${e.name}: no => line for the Program`, !text.includes('#<Fluxpinel::Program'), text);
    if (n === 0) {
      const steps = await page.$$eval(`#cell-out-${idx} .spinel-step`, (li) => li.map((x) => x.innerText.replace(/\s+/g, ' ')));
      console.log(`      steps: ${steps.join(' | ')}`);
      check(`${lang}: two steps with times`, steps.length === 2 && steps.every((s) => /\d+ ms|\d[.,]\d+ s/.test(s)), steps.join(' | '));
      check(`${lang}: the version`, /2026-12-08 \(ed262c0\)/.test(text), text);
    }
  }

  // an exception: Fluxpinel's message on stderr, exit 1, CRuby's error beside it
  const first = cells[0];
  await rerun(first, 'def greet(name) = "hi #{name}"\nputs greet("a")\ngreet');
  await until(settled, first);
  let text = await out(first);
  check(`${lang}: an exception ends the run with its message`, /main\.rb:1:in 'Object#greet': wrong number of arguments \(given 0, expected 1\) \(ArgumentError\)/.test(text), text);
  check(`${lang}: what ran before it is shown`, /hi a/.test(text), text);
  // an endless loop: stopped after 10 s (CRuby's run would not end: the code raises in CRuby after a while instead)
  await rerun(first, 'n = 0\nn += 1 while RUBY_ENGINE == "spinel"\nputs n');
  check(`${lang}: an endless loop is stopped`, await until(settled, first, 30000) && /10 s|10秒/.test(await out(first)), await out(first));
  // a library with C: a clear message
  await rerun(first, 'require "optparse"\nputs OptionParser.name\nrequire "json"');
  await until(settled, first);
  text = await out(first);
  check(`${lang}: pure Ruby libraries load, C ones say why not`, /OptionParser/.test(text) && /unsupported native_lib in a build with no FFI/.test(text), text);

  // the exercise: the check reads CRuby's run, the widget shows Fluxpinel's
  const exercise = await page.getAttribute('.cell.exercise .run-cell', 'data-idx');
  await page.evaluate(([i, c]) => window.cellEditors[i].setValue(c), [exercise, `class Robot
  attr_reader :path

  def initialize = @path = []

  def method_missing(name, *args)
    if name.start_with?("move_")
      direction = name.to_s.delete_prefix("move_").to_sym
      self.class.define_method(name) { @path << direction }
      send(name)
    else
      super
    end
  end
end

robot = Robot.new
robot.move_north
robot.move_east
robot.move_north
p robot.path
p Robot.instance_methods(false).sort`]);
  await page.click(`.run-cell[data-idx="${exercise}"]`);
  check(`${lang}: exercise passes`, await until((i) => document.querySelector(`.run-cell[data-idx="${i}"]`).closest('.cell').classList.contains('celebrate'),
                                                 exercise, 60000));
  check(`${lang}: and Fluxpinel agrees`, await until((i) => /\[:north, :east, :north\]/.test(document.getElementById(`cell-out-${i}`).innerText) &&
                                                   document.querySelector(`#cell-out-${i} .spinel-compare.is-same`), exercise),
        await out(exercise));
  await page.close();
}

// a page of its own (a context of its own: nothing cached from the runs above)
async function fresh(route) {
  const ctx = await browser.newContext({ locale: 'en-US' });
  if (route) await ctx.route(...route);
  const page = await ctx.newPage();
  page.on('pageerror', (e) => { errors.push(e.message); console.log('[pageerror]', e.message); });
  await page.goto(`${COURSE}?lang=en#fluxpinel`, { waitUntil: 'domcontentloaded' });
  await page.waitForSelector('#app', { state: 'visible', timeout: 120000 });
  await page.waitForFunction(() => window.ChunkyBridge && window.ChunkyBridge.ready, null, { timeout: 120000 });
  const first = await page.getAttribute('.cell:not(.exercise) .run-cell', 'data-idx');
  return { ctx, page, first };
}
// the page answers within 3 s (a frozen main thread never does)
const responsive = (page) => Promise.race([page.evaluate(() => 1 + 1).then(() => true), new Promise((r) => setTimeout(() => r(false), 3000))]);

// a slow download: fluxpinel.wasm comes after 12 s, more than the 10 s a
// program may run - the run's time starts once Fluxpinel is loaded
{
  const { ctx, page, first } = await fresh(['**/fluxpinel.wasm', async (route) => {
    await new Promise((r) => setTimeout(r, 12000));
    await route.continue();
  }]);
  const started = Date.now();
  await page.click(`.run-cell[data-idx="${first}"]`);
  const ok = await page.waitForFunction((i) => {
    const box = document.querySelector(`#cell-out-${i} .flux-box`);
    return box && box.querySelector('.spinel-compare, .spinel-problem');
  }, first, { timeout: 90000 }).then(() => true, () => false);
  const ms = Date.now() - started;
  const fluxOut = await page.evaluate((i) => (document.querySelector(`#cell-out-${i} .flux-box .spinel-out`) || {}).textContent || '', first);
  check(`a download slower than 10 s: the program still runs (${ms} ms)`, ok && ms > 12000 && EXPECT[0].fluxpinel.test(fluxOut),
        `${ms} ms: ${await page.evaluate((i) => document.getElementById(`cell-out-${i}`).innerText, first)}`);
  await ctx.close();
}

// a live run of an endless loop: CRuby runs the cell's program first (the
// oracle, as the file "(fluxpinel)"), and the live run's second stops it there
{
  const { ctx, page, first } = await fresh();
  await page.evaluate(([i, text]) => {
    const cm = window.cellEditors[i];
    cm.replaceRange(text, { line: 0, ch: 0 }, { line: cm.lineCount(), ch: 0 }, '+input');
  }, [first, 'loop { }']);
  const stopped = await page.waitForFunction((i) => /Stopped after a second/.test(document.getElementById(`cell-out-${i}`).textContent || ''),
                                             first, { timeout: 15000 }).then(() => true, () => false);
  check('a live run of loop { } is stopped', stopped);
  check('... and the page stays responsive', await responsive(page));
  // the same loop in an eval inside the program ("(eval at (fluxpinel):1)"),
  // in the next cell (a cell stopped once runs live no more until ▶)
  const second = await page.$$eval('.cell:not(.exercise) .run-cell', (b) => b[1].getAttribute('data-idx'));
  await page.evaluate(([i, text]) => {
    document.getElementById(`cell-out-${i}`).innerHTML = '';   // so that waiting sees the new run
    const cm = window.cellEditors[i];
    cm.replaceRange(text, { line: 0, ch: 0 }, { line: cm.lineCount(), ch: 0 }, '+input');
  }, [second, 'puts 1\neval("loop { }")']);
  const stopped2 = await page.waitForFunction((i) => /Stopped after a second/.test(document.getElementById(`cell-out-${i}`).textContent || ''),
                                              second, { timeout: 15000 }).then(() => true, () => false);
  check('a live run of eval("loop { }") is stopped', stopped2);
  check('... and the page stays responsive', await responsive(page));
  await ctx.close();
}

check('no console errors', errors.length === 0, errors.join(' | '));
await browser.close();
console.log(failures ? `${failures} FAILED` : 'all passed');
process.exit(failures ? 1 : 0);
