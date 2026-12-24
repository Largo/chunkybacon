// Headless test: code that never ends cannot take the page down. A ▶ run,
// a cell above it and an exercise's check all stop after the run limit
// (html/autorun.rb RUN_LIMIT), and a loop that no limit could stop is not
// started; afterwards the page answers and runs the next cell.
//
//   BASE=http://127.0.0.1:8011/ node test/endless_loop_test.mjs   (the default: the dev server's port)
import { chromium } from './playwright.mjs';

const BASE = (process.env.BASE || 'http://127.0.0.1:8011/').replace(/\/$/, '') + '/';
const COURSE = new URL('learn', BASE).href;
const LIMIT = 10;   // html/autorun.rb RUN_LIMIT
const browser = await chromium.launch();

let failures = 0;
const check = (name, cond, seen) => {
  console.log(`${cond ? 'PASS' : 'FAIL'} ${name}${cond || seen === undefined ? '' : `\n     seen: ${String(seen).slice(0, 400)}`}`);
  if (!cond) failures++;
};

async function open(ctx, hash) {
  const page = await ctx.newPage();
  page.on('pageerror', e => console.log('[pageerror]', e.message));
  await page.goto(COURSE + hash, { waitUntil: 'domcontentloaded' });
  await page.waitForSelector('#app', { state: 'visible', timeout: 120000 });
  await page.waitForFunction(() => window.ChunkyBridge && window.ChunkyBridge.ready, null, { timeout: 120000 });
  await page.evaluate(() => {
    window.__runs = 0;
    window.addEventListener('chunky:ran', () => { window.__runs += 1; });
  });
  return page;
}

// cell idx with +code+ in it, run with ▶: what stands below it, and the seconds it took
async function run(page, idx, code) {
  await page.evaluate(([i, c]) => window.cellEditors[i].setValue(c), [String(idx), code]);
  const before = await page.evaluate(() => window.__runs);
  const started = Date.now();
  await page.click(`.run-cell[data-idx="${idx}"]`);
  await page.waitForFunction(n => window.__runs > n, before, { timeout: (LIMIT + 50) * 1000, polling: 200 });
  await page.waitForTimeout(150);
  return { out: (await page.textContent(`#cell-out-${idx}`)) || '', seconds: (Date.now() - started) / 1000 };
}

const codeCells = page => page.$$eval('.run-cell', list => list.map(b => b.getAttribute('data-idx')));

{
  const ctx = await browser.newContext({ locale: 'en-US' });
  const page = await open(ctx, '#schleifen');
  const [first, second] = (await codeCells(page)).map(Number);

  let r = await run(page, second, 'x = 0\nloop do\n  x += 1\nend');
  check('▶: an endless loop stops after the limit', /Stopped after 10 seconds/.test(r.out) && r.seconds < LIMIT + 20, `${r.seconds}s ${r.out}`);
  r = await run(page, second, 'puts "still here"');
  check('the page runs the next cell afterwards', r.out.includes('still here'), r.out);

  r = await run(page, second, 'loop { }');
  check('▶: an empty endless block stops too', /Stopped after/.test(r.out), `${r.seconds}s ${r.out}`);
  r = await run(page, second, 'puts "still here"');
  check('the page runs the next cell afterwards', r.out.includes('still here'), r.out);

  r = await run(page, second, 'i = 0\ni += 1 while i >= 0');
  check('▶: a one-line loop (no line events) stops too', /Stopped after/.test(r.out), `${r.seconds}s ${r.out}`);

  r = await run(page, second, 'while true do 1.then end');
  check("▶: a loop calling only Ruby's own methods stops too", /Stopped after/.test(r.out), `${r.seconds}s ${r.out}`);

  r = await run(page, second, 'x = 0\nwhile true do x = 1 end');
  check('▶: a loop nothing could stop is not started', /Not run/.test(r.out) && r.seconds < 10, `${r.seconds}s ${r.out}`);

  r = await run(page, first, 'def spin(n)\n  n += 1 while n > 0\nend');
  r = await run(page, second, 'spin(1)');
  check("▶: a method from a cell above that never ends stops", /Stopped after/.test(r.out), `${r.seconds}s ${r.out}`);

  // a cell above that never ends: ▶ below runs it first, and it stops
  await page.evaluate(([i]) => window.cellEditors[i].setValue('loop do\n  1 + 1\nend'), [String(first)]);
  r = await run(page, second, 'puts "below"');
  check('▶ below a cell that never ends: it stops, this one runs', r.out.includes('below') && r.seconds < 2 * LIMIT + 20, `${r.seconds}s ${r.out}`);
  await page.evaluate(([i]) => window.cellEditors[i].setValue('puts 1'), [String(first)]);

  // a silent loop an eval compiles while the cell runs is not started either
  r = await run(page, second, 'x = 0\neval("while true do x = 1 end")');
  check('▶: a silent loop inside an eval is not started', /Not run/.test(r.out) && r.seconds < 10, `${r.seconds}s ${r.out}`);

  // a sketch's setup runs inside the limit too
  r = await run(page, second, 'require "processing"\nusing Processing\nsetup do\n  size 100, 100\n  n = 0\n  while n >= 0\n    n += 1\n  end\nend\ndraw do\nend');
  check("▶: a sketch's setup that never ends stops", /Stopped after/.test(r.out), `${r.seconds}s ${r.out}`);
  r = await run(page, second, 'puts "still here"');
  check('the page runs the next cell afterwards', r.out.includes('still here'), r.out);

  // a fast cell stays fast: the limit watches, it does not slow down much
  r = await run(page, second, 's = 0\n200_000.times { |i| s += i }\ns');
  check('a quick loop still runs through', r.out.includes('19999900000'), `${r.seconds}s ${r.out}`);
  await ctx.close();
}

// an exercise's check calls the learner's method: it stops, and says why
{
  const ctx = await browser.newContext({ locale: 'en-US' });
  const page = await open(ctx, '#knobeln');
  const idx = await page.getAttribute('.cell.exercise .run-cell', 'data-idx');
  const r = await run(page, idx, 'def perfect?(n)\n  d = 1\n  d += 0 while d < n\n  true\nend\nputs "defined"');
  check('a check that runs forever stops and says so', /check stopped your code after 10 seconds/.test(r.out + await page.innerText('#chunkyText')),
        `${r.seconds}s ${r.out} | ${await page.innerText('#chunkyText')}`);
  await ctx.close();
}

// Spinel's check runs the program again on CRuby (html/spinel.rb's oracle),
// compiled under a file name of its own: the limit watches that one too
{
  const ctx = await browser.newContext({ locale: 'en-US' });
  const page = await open(ctx, '#spinel');
  const idx = await page.getAttribute('.cell.exercise .run-cell', 'data-idx');
  const r = await run(page, idx, 'def collatz(n)\n  return 111 if n == 27\n\n  steps = 0\n  while n != 0\n    steps += 1\n  end\n  steps\nend\n\nputs collatz(27)');
  const said = r.out + await page.innerText('#chunkyText');
  check("a check's second run of a Spinel program stops too", /check stopped your code after 10 seconds/.test(said), `${r.seconds}s ${said}`);
  await ctx.close();
}

// a check that plays a game stops after the game's shorter limit
// (html/main.rb GAME_TICK_LIMIT * 2) and says so
{
  const ctx = await browser.newContext({ locale: 'en-US' });
  const page = await open(ctx, '#snake');
  const idx = await page.getAttribute('.cell.exercise .run-cell', 'data-idx');
  const r = await run(page, idx, 'show_game(width: 16, height: 12) do |g|\n  g.every(0.15) do\n    n = 1\n    n += 1 while n > 0\n  end\nend');
  const said = r.out + await page.innerText('#chunkyText');
  check("a game's check that runs forever stops and says so", /check stopped your code after 2 seconds/.test(said), `${r.seconds}s ${said}`);
  await ctx.close();
}

await browser.close();
console.log(failures ? `${failures} FAILED` : 'ALL PASSED');
process.exit(failures ? 1 : 0);
