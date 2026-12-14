// Headless test for the ways into a lesson: the landing page's "Begin with
// lesson 1" and "Continue: <lesson>" (html/welcome.js), its lesson finder
// (every lesson by part of the course, the search), and in the course the
// pager below a lesson, "All lessons" and the "/" key (shell/app.rb).
//   BASE=http://127.0.0.1:8011/ node jump_test.mjs
// Against the optional server (server/app.rb) the same clicks must land on
// permalinks:
//   BASE=http://127.0.0.1:8012/ PERMALINKS=1 node jump_test.mjs
import { chromium, devices } from './playwright.mjs';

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
// the tick is CSS: a screen reader hears "(done)" after the name, and only there
check('... and say "done" to a screen reader', (await page.locator('#finderList .sr-only').count()) === 3 &&
  (await page.textContent('#finderList a[data-href="learn#hallo"]')) === '1Hello, World! (done)' &&
  await page.evaluate(() => { const r = document.querySelector('#finderList .sr-only').getBoundingClientRect(); return r.width <= 1 && r.height <= 1; }),
  await page.textContent('#finderList a[data-href="learn#hallo"]'));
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

// ---------- the reader's language, before the first paint ----------
// welcome.html's head script sets <html lang> itself; pages.js (deferred,
// kept away here) only confirms it. Without it the page is painted in
// German first and everything below the headline moves when the text is
// swapped.
async function firstPaint(locale, query = '', stored = null, late = 0) {
  const context = await browser.newContext({ locale, viewport: { width: 1280, height: 800 } });
  await context.addInitScript((stored) => {
    if (stored) localStorage.setItem('chunky_lang', stored);
    window.__cls = 0;
    new PerformanceObserver(list => { for (const entry of list.getEntries()) window.__cls += entry.value; })
      .observe({ type: 'layout-shift', buffered: true });
  }, stored);
  const tab = await context.newPage();
  if (late) {
    await tab.route(/\/(pages|welcome|lesson-index)\.js/, async route => { await new Promise(done => setTimeout(done, late)); route.continue().catch(() => {}); });
  } else {
    await tab.route(/\/(pages|welcome)\.js/, route => route.abort());
  }
  await tab.goto(BASE + query, { waitUntil: 'load' });
  if (late) await tab.waitForTimeout(late + 900);
  const seen = await tab.evaluate(() => ({ lang: document.documentElement.lang, cls: window.__cls,
    h1: document.querySelector('h1').innerText.split('\n')[0],
    shown: [...document.querySelectorAll('h1 [data-l]')].filter(e => e.offsetParent).length }));
  await context.close();
  return seen;
}
for (const [locale, h1] of [['de-CH', 'Ruby lernen.'], ['en-GB', 'Learn Ruby.'], ['ja-JP', 'Rubyを学ぼう。'], ['fr-CH', 'Apprenez Ruby.'], ['it-CH', 'Imparare Ruby.']]) {
  const seen = await firstPaint(locale);
  check(`a ${locale} browser reads its language without pages.js`, seen.lang === locale.slice(0, 2) && seen.h1 === h1 && seen.shown === 1, JSON.stringify(seen));
}
let seen = await firstPaint('en-GB', '', 'ja');
check('... the course\'s stored language comes before the browser\'s', seen.lang === 'ja', JSON.stringify(seen));
seen = await firstPaint('en-GB', '?lang=fr', 'ja');
check('... ?lang= before both', seen.lang === 'fr', JSON.stringify(seen));
seen = await firstPaint('en-GB', '?lang=xx');
check('... an unknown one is German, as pages.js has it', seen.lang === 'de', JSON.stringify(seen));
seen = await firstPaint('nl-NL');
check('... and so is a browser with none of the five', seen.lang === 'de', JSON.stringify(seen));
// with the deferred scripts 300 ms late, as on a network: nothing moves
// when they arrive (before the head script: 0.03-0.04 for fr and it)
for (const locale of ['fr-FR', 'it-IT', 'ja-JP']) {
  seen = await firstPaint(locale, '', null, 300);
  check(`${locale}: the page does not shift when pages.js arrives (CLS ${seen.cls.toFixed(4)})`, seen.lang === locale.slice(0, 2) && seen.cls < 0.01, JSON.stringify(seen));
}

// ---------- the finder ----------
({ ctx, page, errors } = await landing('en'));
const total = await page.evaluate(() => window.CHUNKY_INDEX.ids.length);
// the curriculum's cards above it are the same six parts, in the course's order
check('the curriculum cards are the parts of the course, in its order', await page.evaluate(() => {
  const cards = [...document.querySelectorAll('#lehrplan .grid a.card')].map(a => (a.getAttribute('data-href') || a.getAttribute('href')).split('#')[1]);
  const parts = window.CHUNKY_INDEX.groups.map(g => window.CHUNKY_INDEX.ids[g.at]);
  return cards.join() === parts.join() && cards.join() === [...document.querySelectorAll('#finderList details')].map(d => d.getAttribute('data-group')).join();
}));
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
// the index's search as the finder's: full-width letters (a Japanese
// keyboard) are plain ones, in what is typed and in the titles
const navFound = async (text) => { await page.fill('#navSearch', text); return (await page.locator('#lessonNav a.lesson').evaluateAll(list => list.map(a => a.getAttribute('data-id')))).join(); };
const plainRails = await navFound('rails');
check('the index finds "Ｒａｉｌｓ" as it finds "rails"', plainRails.split(',').length >= 4 && (await navFound('Ｒａｉｌｓ')) === plainRails, await navFound('Ｒａｉｌｓ'));
check('... and a Japanese title by its full-width or its plain colon', (await navFound('文字列：')).includes('strings') && (await navFound('文字列:')).includes('strings'));
await page.fill('#navSearch', 'Ｒａｉｌｓ');
await page.keyboard.press('Enter');
check('Enter opens the first lesson found', await page.waitForFunction(first => document.querySelector('#lessonNav a.active').getAttribute('data-id') === first,
  plainRails.split(',')[0], { timeout: 5000 }).then(() => true, () => false));
check('... and the index is whole again, the field empty', (await page.inputValue('#navSearch')) === '' &&
  (await page.locator('#lessonNav a.lesson').count()) === total);
await page.click('.cell .CodeMirror');
await page.keyboard.type('1 / 2');
check('a "/" typed into a cell stays in the cell', await page.evaluate(() => document.activeElement.id !== 'navSearch'));
await ctx.close();

// a finished lesson in the course's index: the tick is CSS, a screen reader hears "(done)"
({ ctx, page, errors } = await landing('fr', [['hallo', 'rechnen'], 'variablen']));
await page.click('#continue');
await lessonShown(page);
check('the index says "terminée" after a finished lesson, and only there',
  (await page.locator('#lessonNav .sr-only').count()) === 2 &&
  (await page.textContent('#lessonNav a[data-id="hallo"]')).endsWith(' (terminée)') &&
  await page.evaluate(() => { const r = document.querySelector('#lessonNav .sr-only').getBoundingClientRect(); return r.width <= 1 && r.height <= 1; }),
  await page.textContent('#lessonNav a[data-id="hallo"]'));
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
// the button that pulls it out: a name for a screen reader, a word for the eye
const toggleSeen = () => page.evaluate(() => {
  const button = document.getElementById('sidebarToggle'), label = document.getElementById('sidebarToggleLabel');
  const box = button.getBoundingClientRect(), next = document.querySelector('header h1').getBoundingClientRect();
  return { name: button.getAttribute('aria-label'), word: label.offsetParent ? label.innerText : '', cut: label.scrollWidth > label.clientWidth,
    clear: box.right <= next.left && box.left >= 0, wide: document.documentElement.scrollWidth > window.innerWidth };
});
let toggle = await toggleSeen();
check('the drawer\'s button is named and says "Lessons"', toggle.name === 'Show or hide the lessons' && toggle.word === 'Lessons' &&
  !toggle.cut && toggle.clear && !toggle.wide, JSON.stringify(toggle));
// the narrowest phone, the longest word
await page.setViewportSize({ width: 320, height: 640 });
for (const [code, name, word] of [['de', 'Lektionen ein- und ausblenden', 'Lektionen'], ['ja', 'レッスン一覧を開く・閉じる', 'レッスン'],
  ['fr', 'Afficher ou masquer les leçons', 'Leçons'], ['it', 'Mostra o nascondi le lezioni', 'Lezioni'], ['en', 'Show or hide the lessons', 'Lessons']]) {
  await page.selectOption('#langSelect', code);
  await page.waitForFunction(code => document.documentElement.lang === code, code, { timeout: 5000 }).catch(() => {});
  toggle = await toggleSeen();
  check(`at 320px in ${code}: "${word}" fits beside the title`, toggle.name === name && toggle.word === word && !toggle.cut && toggle.clear && !toggle.wide, JSON.stringify(toggle));
}
await page.setViewportSize(devices['iPhone 13'].viewport);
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
