// Headless test for the ways into a lesson: the landing page's "Begin with
// lesson 1" and "Continue: <lesson>" (html/welcome.js), its lesson finder
// (every lesson by part of the course, the search), and in the course the
// pager below a lesson, "All lessons" and the "/" key (shell/app.rb).
//   BASE=http://127.0.0.1:8011/ node jump_test.mjs
// Against the optional server (server/app.rb) the same clicks must land on
// permalinks:
//   BASE=http://127.0.0.1:8012/ PERMALINKS=1 node jump_test.mjs
import { chromium, devices } from '/usr/local/lib/node_modules/playwright/index.mjs';

const BASE = (process.env.BASE || 'http://127.0.0.1:8011/').replace(/\/$/, '') + '/';
const PERMALINKS = !!process.env.PERMALINKS;
const browser = await chromium.launch();
let failures = 0;
const check = (name, cond, detail = '') => {
  console.log(`${cond ? 'PASS' : 'FAIL'} ${name}${cond || detail === '' ? '' : ` (${detail})`}`);
  if (!cond) failures++;
};

// a fresh browser on the landing page; +progress+: [finished ids, the lesson last opened]
async function landing(lang, progress = null, device = {}) {
  const ctx = await browser.newContext({ locale: lang, ...device });
  if (progress) {
    await ctx.addInitScript(([done, current]) => {
      if (localStorage.getItem('chunky_test_seeded')) return;
      localStorage.setItem('chunky_test_seeded', '1');   // not "chunky_": no progress
      localStorage.setItem('chunky_done', JSON.stringify(done));
      if (current) localStorage.setItem('chunky_current', current);
    }, progress);
  }
  const page = await ctx.newPage();
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  page.on('console', m => { if (m.type() === 'error' && !/404|Failed to load resource/.test(m.text())) errors.push(m.text()); });
  await page.goto(BASE + '?lang=' + lang, { waitUntil: 'load' });
  await page.waitForSelector('#finderList details', { state: 'attached', timeout: 15000 });
  return { ctx, page, errors };
}
// the lesson the course shows, once it is up
async function lessonShown(page) {
  await page.waitForSelector('#lessonNav a.active', { state: 'attached', timeout: 120000 });
  return page.getAttribute('#lessonNav a.active', 'data-id');
}
// where a link into the course must point: the lesson's id, in +lang+
const pointsAt = (href, lang, id, slug) => PERMALINKS
  ? new URL(href).pathname === '/' + lang + '/' + encodeURIComponent(slug)
  : href.includes('lang=' + lang) && href.endsWith('#' + id);

// ---------- a first visit ----------
let { ctx, page, errors } = await landing('en');
check('a first visit has no "Continue"', await page.isHidden('#continue') && await page.isHidden('#soFar'));
check('"Begin with lesson 1" is the primary action',
  (await page.getAttribute('#start', 'class')) === 'btn primary' &&
  (await page.textContent('#start')).includes('Begin with lesson 1'));
check('it points at lesson 1 in English', pointsAt(await page.evaluate(() => document.getElementById('start').href), 'en', 'hallo', 'hello-world'));
await page.click('#start');
check('one click from the landing page opens lesson 1', (await lessonShown(page)) === 'hallo' &&
  (await page.getAttribute('html', 'lang')) === 'en');
await ctx.close();

// someone who only looked at lesson 1 has nothing to continue either
({ ctx, page, errors } = await landing('en', [[], 'hallo']));
check('lesson 1 opened, nothing done: still "Begin with lesson 1"', await page.isHidden('#continue'));
await ctx.close();

// ---------- a returning learner ----------
({ ctx, page, errors } = await landing('en', [['hallo', 'rechnen', 'variablen'], 'variablen']));
check('"Continue" names the next lesson that is not done',
  await page.isVisible('#continue') && (await page.textContent('#continueTitle')) === '4. Strings – working with text',
  await page.textContent('#continueTitle'));
check('it says how far the course is', /^3 of \d+ done$/.test(await page.textContent('#soFarText')), await page.textContent('#soFarText'));
check('"Begin with lesson 1" steps back', (await page.getAttribute('#start', 'class')) === 'btn ghost');
check('finished lessons are ticked in the finder', (await page.locator('#finderList a.done').count()) === 3 &&
  (await page.textContent('#finderList details >> nth=0 >> .finder-count')).startsWith('3/'));
await page.click('.langs [data-set="ja"]');
check('in Japanese it names the lesson in Japanese', (await page.textContent('#continueTitle')).startsWith('4. 文字列'),
  await page.textContent('#continueTitle'));
check('... and the finder is Japanese', (await page.textContent('#finderList summary >> nth=0')).includes('基礎コース'));
await page.click('.langs [data-set="en"]');
check('the link is the lesson\'s', pointsAt(await page.evaluate(() => document.getElementById('continue').href), 'en', 'strings', 'strings'),
  await page.evaluate(() => document.getElementById('continue').href));
await page.click('#continue');
check('"Continue" opens that lesson', (await lessonShown(page)) === 'strings');
await ctx.close();

// the lesson last opened, if it is not done yet
({ ctx, page, errors } = await landing('de', [['hallo'], 'arrays']));
check('an open lesson that is not done is where to go on', (await page.textContent('#continueTitle')).includes('Arrays') &&
  (await page.textContent('#continue')).includes('Weiterlernen'), await page.textContent('#continueTitle'));
await ctx.close();

// ---------- the finder ----------
({ ctx, page, errors } = await landing('en'));
const total = await page.evaluate(() => window.CHUNKY_INDEX.ids.length);
check('the finder lists every lesson, folded by part of the course',
  (await page.locator('#finderList details').count()) === 6 && (await page.locator('#finderList a').count()) === total &&
  (await page.locator('#finderList details[open]').count()) === 0);
await page.focus('#finderList summary >> nth=2');
await page.keyboard.press('Enter');
check('a part opens with the keyboard', await page.isVisible('#finderList a[data-href="learn#pico-blink"]'));
await page.fill('#finderSearch', 'hashes');
check('the search finds "hashes"', (await page.locator('#finderList a').count()) === 1 &&
  (await page.textContent('#finderList a .name')) === 'Hashes' &&
  (await page.textContent('#finderStatus')) === 'Lessons found: 1', await page.textContent('#finderStatus'));
await page.fill('#finderSearch', 'RAILS');
const rails = await page.locator('#finderList a .name').allTextContents();
check('... "Rails", whatever the case', rails.length >= 4 && rails.every(name => /rails/i.test(name)), rails.join(' | '));
await page.fill('#finderSearch', 'pico');
check('... and a part of the course by its name: all of "Ruby on a Pico"',
  await page.locator('#finderList a[data-href="learn#pico-blink"]').count() === 1 && (await page.locator('#finderList a').count()) >= 9);
await page.fill('#finderSearch', 'zzzz');
check('nothing found says so', (await page.textContent('#finderStatus')) === 'No lesson matches.' &&
  (await page.locator('#finderList a').count()) === 0);
await page.keyboard.press('Escape');
check('Escape brings the parts back, the open one still open',
  (await page.inputValue('#finderSearch')) === '' && (await page.locator('#finderList details[open]').count()) === 1);
await page.click('.langs [data-set="ja"]');
await page.fill('#finderSearch', 'ハッシュ');
check('in Japanese the search reads Japanese titles', (await page.textContent('#finderList a .name')) === 'ハッシュ' &&
  (await page.getAttribute('#finderSearch', 'placeholder')) === 'レッスンを探す');
check('a found lesson links to it in Japanese', pointsAt(await page.evaluate(() => document.querySelector('#finderList a').href), 'ja', 'hashes',
  await page.evaluate(() => { const i = window.CHUNKY_INDEX; return i.slugs.ja[i.ids.indexOf('hashes')] || 'hashes'; })),
  await page.evaluate(() => document.querySelector('#finderList a').href));
await page.keyboard.press('Enter');
check('Enter opens the first lesson found', (await lessonShown(page)) === 'hashes' && (await page.getAttribute('html', 'lang')) === 'ja');
check('no errors on the landing page', errors.length === 0, errors.join(' | '));

// ---------- in the course: the pager, "/" ----------
check('below the lesson: the one before and the one after, by name',
  /^← .+\d+\. /.test((await page.textContent('#lessonPager a.prev')).trim()) &&
  (await page.getAttribute('#lessonPager a.next', 'data-id')) === 'mengen', await page.textContent('#lessonPager'));
await page.click('#lessonPager a.next');
check('"Next" opens the next lesson, at its top', (await lessonShown(page)) === 'mengen' &&
  await page.waitForFunction(() => document.querySelector('#lessonNav a.active').getAttribute('data-id') === 'mengen' && window.scrollY === 0,
    null, { timeout: 5000 }).then(() => true, () => false));
check('its address is the lesson\'s', PERMALINKS
  ? decodeURIComponent(new URL(page.url()).pathname).startsWith('/ja/')
  : page.url().endsWith('#mengen'), page.url());
await page.click('#lessonPager a.prev');
check('"Previous" goes back', await page.waitForFunction(
  () => document.querySelector('#lessonNav a.active').getAttribute('data-id') === 'hashes', null, { timeout: 5000 }).then(() => true, () => false));
await page.locator('#lessonBody h2').first().click();
await page.keyboard.press('/');
check('"/" puts the keyboard in the search of the index', await page.evaluate(() => document.activeElement.id === 'navSearch'));
await page.keyboard.type('pdf');
check('... and typing filters it', (await page.locator('#lessonNav a.lesson').count()) >= 1 &&
  (await page.inputValue('#navSearch')) === 'pdf');
await page.keyboard.press('Escape');
await page.click('.cell .CodeMirror');
await page.keyboard.type('1 / 2');
check('a "/" typed into a cell stays in the cell', await page.evaluate(() => document.activeElement.id !== 'navSearch'));
await ctx.close();

// "Find a lesson" in the hero: this page's own anchor, not an old link to
// a lesson (welcome.html sends those on to the course); and back from a
// lesson shows the search again
({ ctx, page, errors } = await landing('ja'));
await page.focus('.hero a[href="#lektionen"]');
await page.keyboard.press('Enter');
await page.waitForTimeout(500);
check('"Find a lesson" stays on the landing page, at the finder',
  new URL(page.url()).pathname === new URL(BASE).pathname && await page.evaluate(() => location.hash === '#lektionen' && window.scrollY > 300),
  page.url());
await page.keyboard.press('Tab');
check('... and the next Tab is its search field', await page.evaluate(() => document.activeElement.id === 'finderSearch'));
await page.keyboard.type('Ｒａｉｌｓ');
const wide = await page.locator('#finderList a .name').allTextContents();
check('full-width letters find the same lessons', wide.length >= 4 && wide.every(name => /rails/i.test(name)), wide.join(' | '));
await page.click('#finderList a >> nth=1');
check('a found lesson opens', (await lessonShown(page)) === 'rails-mvc');
await page.goBack();
await page.waitForSelector('#finderList ol.found', { state: 'attached', timeout: 15000 }).catch(() => {});
check('back shows the search and what it found', (await page.inputValue('#finderSearch')) === 'Ｒａｉｌｓ' &&
  (await page.locator('#finderList a').count()) === wide.length, await page.inputValue('#finderSearch').catch(() => 'no field'));
check('no errors on the way', errors.length === 0, errors.join(' | '));
await ctx.close();

// a phone: "All lessons" pulls the drawer out, the keyboard in its search
({ ctx, page, errors } = await landing('en', null, devices['iPhone 13']));
check('the phone\'s primary action is "Begin with lesson 1"', await page.isVisible('#start'));
await page.tap('#start');
check('a tap opens lesson 1', (await lessonShown(page)) === 'hallo');
check('the index is a drawer, put away', !(await page.evaluate(() => document.body.classList.contains('sidebar-open'))));
await page.tap('#lessonPager .pager-all');
check('"All lessons" pulls it out and stays out',
  await page.waitForFunction(() => document.body.classList.contains('sidebar-open') && document.activeElement.id === 'navSearch',
    null, { timeout: 5000 }).then(() => true, () => false));
await page.waitForTimeout(400);
check('... still out after the tap', await page.evaluate(() => document.body.classList.contains('sidebar-open')));
check('no errors on the phone', errors.length === 0, errors.join(' | '));
await ctx.close();

await browser.close();
console.log(failures === 0 ? 'ALL JUMP TESTS OK' : `${failures} FAILURES`);
process.exit(failures === 0 ? 0 : 1);
