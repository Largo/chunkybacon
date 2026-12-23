// Knobs and playgrounds (html/knobs.js, docs/HANDOVER.md §6b2) in a browser:
// a slider changes the code and the output, the code moves the slider, a
// playground runs by itself and lays out beside or below its code. ~30 s.
//   PORT=8011 ruby tools/dev_server.rb &   BASE=http://127.0.0.1:8011/ node test/knobs_test.mjs
import { chromium } from './playwright.mjs';

const BASE = process.env.BASE || 'http://127.0.0.1:8011/';
let failed = 0;
const check = (name, ok, more = '') => {
  if (!ok) failed += 1;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${ok || more === '' ? '' : ` - ${more}`}`);
};

const browser = await chromium.launch();
const page = await browser.newPage({ locale: 'de-DE', viewport: { width: 1440, height: 950 } });
const errors = [];
page.on('pageerror', (e) => errors.push(e.message));
const open = async (id, lang = 'de') => {
  await page.goto('about:blank');
  await page.goto(`${BASE}learn?lang=${lang}#${id}`);
  await page.waitForFunction(() => window.ChunkyBridge && window.ChunkyBridge.ready, null, { timeout: 90000 });
};
const code = (idx) => page.evaluate((i) => window.cellEditors[i].getValue(), String(idx));
const outHas = (idx, text) => page.waitForFunction(([i, t]) => document.getElementById(`cell-out-${i}`).innerText.includes(t), [idx, text], { timeout: 8000 })
  .then(() => true, () => false);

// ---- a slider on a demo ----
await open('wenn');
const hunger = page.locator('#cell-knobs-1 input');
check('a demo with a knob waits for the learner', !(await page.locator('#cell-out-1').isVisible()));
await hunger.focus();
await page.keyboard.press('ArrowLeft');
await page.keyboard.press('ArrowLeft');
check('the arrow keys change the number in the code', (await code(1)).startsWith('hunger = 7\n'), await code(1));
check('and Ruby answers', await outHas(1, 'Alles gut.'));
check('a screen reader hears the result', await page.waitForFunction(() => document.getElementById('runStatus').textContent.includes('Alles gut.'), null, { timeout: 5000 }).then(() => true, () => false));
check('the value stays marked in the code after a run', await page.locator('.cell:has(#cell-knobs-1) .knob-mark').count() > 0);
await page.evaluate(() => window.cellEditors['1'].replaceRange('4', { line: 0, ch: 9 }, { line: 0, ch: 10 }, '+input'));
check('typing in the code moves the slider', await hunger.inputValue() === '4', await hunger.inputValue());
await page.evaluate(() => window.cellEditors['1'].replaceRange('2 + 2', { line: 0, ch: 9 }, { line: 0, ch: 10 }, '+input'));
check('a line without a plain value switches the knob off', await hunger.isDisabled());
await page.evaluate(() => window.cellEditors['1'].undo());
check('and undo switches it on again', !(await hunger.isDisabled()));

// ---- a knob turned while SQLite (or Python) loads ----
await page.evaluate(() => { window.chunkySqlite.loading = new Promise((done) => { window.loadOver = () => { window.chunkySqlite.loading = null; done(true); }; }); });
await hunger.fill('9');
await page.waitForTimeout(700);
const meanwhile = await page.locator('#cell-out-1').innerText();
await page.evaluate(() => window.loadOver());
check('a knob turned while SQLite loads runs once it is there', await page.waitForFunction((was) => document.getElementById('cell-out-1').innerText !== was, meanwhile, { timeout: 5000 }).then(() => true, () => false), meanwhile);

// ---- a decimal step ----
await open('bereiche');
const water = page.locator('#cell-knobs-7 input');
await water.fill('38');
check('a slider with a decimal step writes a Float', (await code(7)).startsWith('wasser = 38.0\n'), await code(7));

// ---- a text field ----
await open('strings', 'en');
await page.locator('#cell-knobs-1 input').fill('ot"ter#{1}');
check('a text field keeps the string whole', (await code(1)).startsWith('animal = "otter{1}"\n'), await code(1));
check('its text shows in the output', await outHas(1, 'The otter{1} orders bacon.'));

// ---- ▶ on a playground before it ran by itself: ▶'s animated picture stays ----
await open('turtle');
await page.locator('.playground .run-cell').first().click();
await page.waitForSelector('.playground .cell-out img');
await page.waitForTimeout(2000);
check('its own run does not replace the picture ▶ drew', await page.locator('.playground .cell-out img').first()
  .evaluate((img) => atob(img.src.split(',')[1]).includes('animateMotion')));

// ---- a Turtle the learner changed stays under the live run's time limit ----
await open('turtle');
await page.evaluate(() => { const e = window.cellEditors['1']; e.setValue('class Mine < Turtle\n  def to_data_url\n    loop { 1 + 1 }\n  end\nend\nshow_image Mine.new'); window.chunkyTurned(1, 'done'); });
check('an endless to_data_url is stopped', await outHas(1, 'angehalten'));
await page.evaluate(() => { const e = window.cellEditors['1']; e.setValue('1'); window.chunkyTurned(1, 'done'); });
await outHas(1, '=> 1');
await page.evaluate(() => { const e = window.cellEditors['1']; e.setValue('class Slow\n  def to_f\n    loop { 1 + 1 }\n  end\nend\nshow_image Turtle.new(duration: Slow.new)'); window.chunkyTurned(1, 'done'); });
check('... and an endless to_f of its duration', await outHas(1, 'angehalten'));
await page.evaluate(() => { Object.keys(localStorage).filter((k) => k.startsWith('chunky_cell_de_turtle')).forEach((k) => localStorage.removeItem(k)); });

// ---- a playground ----
await open('turtle');
const play = page.locator('.playground').first();
const idx = Number(await play.locator('.run-cell').getAttribute('data-idx'));
check('a playground waits until it comes into view', await play.locator('.cell-image').count() === 0);
await play.scrollIntoViewIfNeeded();
await play.locator('.cell-image').waitFor({ timeout: 8000 });
check('then it runs by itself', true);
check('and saves nothing of the untouched starter', await page.evaluate(() => Object.keys(localStorage).filter((k) => k.startsWith('chunky_cell_de_turtle')).length) === 0);
const picture = () => play.locator('.cell-image').getAttribute('src');
const before = await picture();
const slider = play.locator('input[type=range]').first();
const top = async () => (await slider.boundingBox()).y;
await play.evaluate((e) => e.scrollIntoView({ block: 'start' }));
const y = await top();
const box = await slider.boundingBox();
await page.mouse.move(box.x + box.width * 0.33, box.y + box.height / 2);
await page.mouse.down();
let steady = true;
for (let i = 1; i <= 15; i += 1) {
  await page.mouse.move(box.x + box.width * (0.33 + i * 0.03), box.y + box.height / 2);
  await page.waitForTimeout(40);
  if (Math.abs((await top()) - y) > 1) steady = false;
}
await page.mouse.up();
await page.waitForTimeout(500);
check('dragging draws anew', before !== await picture());
check('the slider holds still while the output changes', steady);
const angle = await slider.inputValue();
check('the code has the value the slider stopped at', (await code(idx)).startsWith(`winkel = ${angle}\n`));
await play.locator('input[type=color]').fill('#2a6fb0');
check('a colour goes into the code', (await code(idx)).includes('farbe = "#2a6fb0"'));
await page.waitForTimeout(500);
check('and into the drawing', Buffer.from((await picture()).split(',')[1], 'base64').toString().includes('#2a6fb0'));
const beside = async () => {
  const c = await play.locator('.play-code').boundingBox();
  const o = await play.locator('.cell-out').boundingBox();
  return Math.abs(c.y - o.y) < 2 && o.x > c.x;
};
check('code and output stand side by side on a wide page', await beside());
await page.setViewportSize({ width: 390, height: 844 });
await page.waitForTimeout(300);
check('one below the other on a phone', !(await beside()));
check('and the page is no wider than the phone', await page.evaluate(() => document.documentElement.scrollWidth) <= 390);
page.once('dialog', (d) => d.accept());
await play.locator('.reset-cell').click();
await page.waitForTimeout(1000);
check('↺ brings the starter back, with its picture', (await code(idx)).startsWith('winkel = 59\n') && await picture() === before);

check('no errors on the page', errors.length === 0, errors.join(' | '));
await browser.close();
console.log(failed ? `${failed} FAILED` : 'ALL OK');
process.exit(failed ? 1 : 0);
