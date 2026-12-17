// Headless test for things a phone and a screen reader meet:
//   1. the landing page of a returning learner on a phone: "Continue
//      learning" names the lesson, and a long name takes two lines there.
//      Nothing may move when the deferred scripts arrive (welcome.html
//      reads the table of contents before the buttons for this learner);
//   2. the course on a phone, scrolled: the fixed button for the lessons
//      lies on the masthead (sticky there), not on the lesson's text - and
//      on a wide window with the index put away the text keeps clear of it;
//   3. the landing page's landmarks (the two <nav>, the language buttons)
//      are named in the page's language (pages.js, data-aria-<lang>).
//   4. a lesson's paragraphs are as wide before the web fonts arrive as
//      after (no width in ch).
//   5. a lesson on a phone with the web fonts a second late: nothing moves
//      (the shell waits for them, shell/loader.js) - and the phone's button
//      for the lessons has its name in the page's language.
//   6. a wide window: the masthead is as tall while Ruby loads as after
//      (the status stands where the subtitle is).
//   BASE=http://127.0.0.1:8011/ node test/phone_a11y_test.mjs
import { chromium } from './playwright.mjs';

const BASE = (process.env.BASE || 'http://127.0.0.1:8011/').replace(/\/$/, '') + '/';
const PHONE = { viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true };
const browser = await chromium.launch();
let failures = 0;
const check = (name, cond, detail = '') => {
  console.log(`${cond ? 'PASS' : 'FAIL'} ${name}${cond || detail === '' ? '' : ` (${detail})`}`);
  if (!cond) failures++;
};

// ---------- 1. "Continue learning" with a long title: no layout shift ----------
// The longest title of each language, from the table of contents itself.
const index = await (async () => {
  const context = await browser.newContext();
  const tab = await context.newPage();
  await tab.goto(BASE, { waitUntil: 'load' });
  await tab.waitForFunction(() => !!window.CHUNKY_INDEX, null, { timeout: 15000 });
  const found = await tab.evaluate(() => {
    const index = window.CHUNKY_INDEX, longest = {};
    for (const lang of index.langs || Object.keys(index.titles)) {
      let at = 0;
      index.titles[lang].forEach((title, k) => { if (title.length > index.titles[lang][at].length) at = k; });
      longest[lang] = { id: index.ids[at], title: (at + 1) + '. ' + index.titles[lang][at] };
    }
    return longest;
  });
  await context.close();
  return found;
})();

// a returning learner's first paint; the deferred scripts +late+ ms late
async function returning(lang, late, width = PHONE.viewport.width) {
  const context = await browser.newContext({ locale: lang, ...PHONE, viewport: { width, height: PHONE.viewport.height } });
  await context.addInitScript((current) => {
    localStorage.setItem('chunky_done', JSON.stringify(['hallo', 'rechnen', 'variablen']));
    localStorage.setItem('chunky_current', current);
    window.__cls = 0;
    window.__moved = [];
    new PerformanceObserver(list => {
      for (const entry of list.getEntries()) {
        if (entry.hadRecentInput) continue;
        window.__cls += entry.value;
        for (const source of entry.sources || []) {
          const el = source.node && (source.node.nodeType === 1 ? source.node : source.node.parentElement);
          if (el) window.__moved.push(el.id ? '#' + el.id : el.tagName.toLowerCase() + (el.className ? '.' + el.className : ''));
        }
      }
    }).observe({ type: 'layout-shift', buffered: true });
  }, index[lang].id);
  const tab = await context.newPage();
  const errors = [];
  tab.on('pageerror', e => errors.push(e.message));
  if (late) {
    await tab.route(/\/(pages|welcome|lesson-index)\.js/, async route => {
      await new Promise(done => setTimeout(done, late));
      route.continue().catch(() => {});
    });
  }
  await tab.goto(BASE + '?lang=' + lang, { waitUntil: 'load' });
  await tab.waitForSelector('#finderList details', { state: 'attached', timeout: 15000 });
  await tab.waitForTimeout(late + 600);
  const seen = await tab.evaluate(() => {
    const title = document.getElementById('continueTitle');
    return { cls: window.__cls, moved: window.__moved.slice(0, 5), title: title.textContent,
      lines: Math.round(title.getBoundingClientRect().height / parseFloat(getComputedStyle(title).lineHeight)),
      shown: !document.getElementById('continue').hidden && !document.getElementById('soFar').hidden,
      href: document.getElementById('continue').getAttribute('href'),
      wide: document.documentElement.scrollWidth > window.innerWidth };
  });
  await context.close();
  return { ...seen, errors };
}

for (const lang of ['de', 'en', 'ja', 'fr', 'it']) {
  // 900 ms: long enough that the page is painted before the scripts are
  // there (with 400 ms the old page, which did shift, passed here)
  for (const late of [0, 900]) {
    const seen = await returning(lang, late);
    check(`${lang}, 390px, scripts ${late ? late + ' ms late' : 'at once'}: "Continue" with the longest title does not shift the page (CLS ${seen.cls.toFixed(4)})`,
      seen.cls < 0.005 && seen.title === index[lang].title && seen.shown && !seen.wide && seen.errors.length === 0 &&
      seen.href.includes(lang) && seen.href !== 'learn',
      JSON.stringify(seen));
  }
}
// the case must be the hard one: a title of two lines somewhere, or the
// test proves nothing about wrapping
{
  const lines = [];
  for (const lang of ['de', 'en', 'ja', 'fr', 'it']) lines.push((await returning(lang, 0)).lines);
  check('... and the longest titles do take two lines on this phone', lines.some(n => n >= 2), lines.join(','));
  const narrow = await returning('fr', 900, 320);
  check(`... 320px wide, French: no shift either (CLS ${narrow.cls.toFixed(4)}, ${narrow.lines} lines)`, narrow.cls < 0.005 && !narrow.wide, JSON.stringify(narrow));
}

// ---------- 3. the landmarks' names, in the page's language ----------
const NAMES = {
  de: ['Seite', 'Rechtliches', 'Sprache'], en: ['Site', 'Legal', 'Language'], ja: ['サイト', '法的情報', '言語'],
  fr: ['Site', 'Informations légales', 'Langue'], it: ['Sito', 'Informazioni legali', 'Lingua'],
};
const named = tab => tab.evaluate(() => [document.querySelector('nav.topnav'), document.querySelector('footer nav'), document.querySelector('.langs')]
  .map(el => el.getAttribute('aria-label')));
for (const lang of Object.keys(NAMES)) {
  const context = await browser.newContext({ locale: lang, ...PHONE });
  const tab = await context.newPage();
  await tab.goto(BASE, { waitUntil: 'load' });          // no ?lang=: the browser's language
  await tab.waitForSelector('#finderList details', { state: 'attached', timeout: 15000 });
  const names = await named(tab);
  check(`a ${lang} browser hears the navigation named in its language`, names.join('|') === NAMES[lang].join('|') &&
    (await tab.getAttribute('html', 'lang')) === lang, names.join('|'));
  await context.close();
}
{
  const context = await browser.newContext({ locale: 'de', ...PHONE });
  const tab = await context.newPage();
  await tab.goto(BASE + '?lang=de', { waitUntil: 'load' });
  await tab.waitForSelector('#finderList details', { state: 'attached', timeout: 15000 });
  for (const lang of ['fr', 'ja', 'it', 'en', 'de']) {
    await tab.click(`.langs [data-set="${lang}"]`);
    const names = await named(tab);
    check(`... and after a click on ${lang}`, names.join('|') === NAMES[lang].join('|'), names.join('|'));
  }
  // every landmark of its kind has a name of its own
  const navs = await tab.evaluate(() => [...document.querySelectorAll('nav')].map(nav => nav.getAttribute('aria-label')));
  check('each <nav> has a name of its own', navs.every(Boolean) && new Set(navs).size === navs.length, navs.join('|'));
  await context.close();
}

// ---------- 2. the course on a phone: the lessons' button covers no text ----------
// what of the lesson's column the button lies over: text whose box meets
// the button's and that is not itself under the masthead
const covered = tab => tab.evaluate(() => {
  const button = document.getElementById('sidebarToggle');
  const box = button.getBoundingClientRect();
  const header = document.querySelector('.column header').getBoundingClientRect();
  const under = [];
  const walker = document.createTreeWalker(document.querySelector('.column'), NodeFilter.SHOW_TEXT);
  const range = document.createRange();
  let node;
  while ((node = walker.nextNode())) {
    if (!node.textContent.trim() || node.parentElement.closest('header')) continue;
    range.selectNodeContents(node);
    for (const rect of range.getClientRects()) {
      if (!rect.width || !rect.height) continue;
      const left = Math.max(rect.left, box.left), right = Math.min(rect.right, box.right);
      const top = Math.max(rect.top, box.top), bottom = Math.min(rect.bottom, box.bottom);
      if (right - left < 1 || bottom - top < 1) continue;
      // the middle of what they share: what is painted there, the button aside?
      const stack = document.elementsFromPoint((left + right) / 2, (top + bottom) / 2).filter(el => !button.contains(el));
      if (!stack[0] || !stack[0].closest('header')) { under.push(node.textContent.trim().slice(0, 40)); break; }
    }
  }
  return { under, scrolled: window.scrollY,
    button: [box.left, box.top, box.right, box.bottom].map(Math.round), header: [header.top, header.bottom].map(Math.round),
    onHeader: header.top <= box.top + 1 && header.bottom >= box.bottom - 1 && header.left <= box.left + 4,
    wide: document.documentElement.scrollWidth > window.innerWidth };
});
async function course(lang, device, id = 'strings') {
  const context = await browser.newContext({ locale: lang, ...device });
  const tab = await context.newPage();
  const errors = [];
  tab.on('pageerror', e => errors.push(e.message));
  await tab.goto(BASE + 'learn?lang=' + lang + '#' + id, { waitUntil: 'load' });
  await tab.waitForSelector('#lessonNav a.active', { state: 'attached', timeout: 120000 });
  await tab.waitForSelector('#lessonBody h2', { timeout: 30000 });
  return { context, tab, errors };
}

for (const lang of ['en', 'ja']) {
  const { context, tab, errors } = await course(lang, PHONE);
  let seen = await covered(tab);
  check(`${lang}, phone, at the top: the button lies on the masthead`, seen.onHeader && seen.under.length === 0 && !seen.wide, JSON.stringify(seen));
  for (const y of [90, 300, 1200]) {
    await tab.evaluate(y => window.scrollTo(0, y), y);
    await tab.waitForTimeout(150);
    seen = await covered(tab);
    check(`${lang}, phone, scrolled ${y}px: the button still lies on the masthead and covers no text`,
      seen.scrolled > 0 && seen.onHeader && seen.under.length === 0, JSON.stringify(seen));
  }
  if (lang === 'en') {
    // the masthead that stays must not swallow the drawer, nor a heading
    // the page scrolls to
    await tab.tap('#sidebarToggle');
    await tab.waitForFunction(() => document.body.classList.contains('sidebar-open'), null, { timeout: 5000 });
    await tab.waitForTimeout(400);
    const drawer = await tab.evaluate(() => {
      const at = document.elementFromPoint(150, 30);
      return { over: !!(at && at.closest('#sidebar')), button: document.elementFromPoint(20, 25).closest('#sidebarToggle') !== null };
    });
    check('the drawer comes out over the masthead, its button stays on top', drawer.over && drawer.button, JSON.stringify(drawer));
    await tab.tap('#sidebarToggle');
    await tab.waitForFunction(() => !document.body.classList.contains('sidebar-open'), null, { timeout: 5000 });
    await tab.waitForTimeout(400);
    const heading = await tab.evaluate(() => {
      // a paragraph further down than where the page is now, with room
      // below it to come to the top of the window
      const target = [...document.querySelectorAll('#lessonBody p')].find(el => {
        const top = el.getBoundingClientRect().top;
        return top > window.innerHeight * 0.5 && top + window.scrollY < document.documentElement.scrollHeight - window.innerHeight * 1.2;
      });
      if (!target) return null;
      const before = window.scrollY;
      target.scrollIntoView();
      if (window.scrollY <= before) return null;
      const header = document.querySelector('.column header').getBoundingClientRect();
      return { top: Math.round(target.getBoundingClientRect().top), below: Math.round(header.bottom) };
    });
    check('what the page scrolls to stops below the masthead', heading === null ? false : heading.top >= heading.below, JSON.stringify(heading));
  }
  check(`${lang}: no errors on the phone`, errors.length === 0, errors.join(' | '));
  await context.close();
}

// a wide window with the index put away: the button is fixed on the paper
for (const width of [900, 1000, 1400]) {
  const { context, tab } = await course('en', { viewport: { width, height: 700 } });
  if (await tab.evaluate(() => !document.body.classList.contains('sidebar-closed'))) await tab.click('#sidebarToggle');
  await tab.waitForFunction(() => document.body.classList.contains('sidebar-closed'), null, { timeout: 5000 });
  const places = [];
  for (const y of [0, 200, 700, 1500]) {
    await tab.evaluate(y => window.scrollTo(0, y), y);
    await tab.waitForTimeout(120);
    const seen = await covered(tab);
    if (seen.under.length) places.push(y + ': ' + seen.under.join(' / '));
  }
  check(`${width}px wide, the index put away: the lesson's text keeps clear of the button`, places.length === 0, places.join(' | '));
  await context.close();
}

// ---------- 4. the lesson's measure does not hang on which font is there ----------
// Until a web font arrives the text is set in a fallback (fonts.css); a
// width in ch would be that font's "0" and change when the web font comes.
{
  const widths = [];
  for (const fonts of [false, true]) {
    const context = await browser.newContext({ locale: 'en', viewport: { width: 1280, height: 800 } });
    const tab = await context.newPage();
    if (!fonts) await tab.route('**/*.woff*', route => route.abort());
    await tab.goto(BASE + 'learn?lang=en#strings', { waitUntil: 'load' });
    await tab.waitForSelector('#lessonBody .lessonText p', { timeout: 120000 });
    if (fonts) await tab.evaluate(() => document.fonts.ready);
    await tab.waitForTimeout(500);
    widths.push(await tab.evaluate(() => [...document.querySelectorAll('#lessonBody .lessonText p')].slice(0, 6).map(p => Math.round(p.getBoundingClientRect().width)).join(',')));
    await context.close();
  }
  check('the paragraphs of a lesson are as wide without the web fonts as with them', widths[0] === widths[1] && widths[0] !== '', widths.join(' | '));
}

// ---------- 5. a lesson with late web fonts: nothing moves ----------
// The fonts of the first screen come a second after they were asked for;
// the lesson is drawn when they are there (shell/loader.js waits up to
// 1.5 s), so no line breaks anew. The English "hallo" at 390 px moved by
// 0.17 before (one paragraph, six lines to five). What may still move is
// the loading screen's own line, 0.001.
// And a window of 1000 px, English: there the italic face alone, which the
// loader did not wait for at first, broke a paragraph anew (0.012; lesson 1
// names its buttons in italics).
const TOGGLE = { de: 'Lektionen', en: 'lessons', ja: 'レッスン', fr: 'leçons', it: 'lezioni' };
const WIDE = { viewport: { width: 1000, height: 800 } };
for (const [lang, device, where] of [['de', PHONE, 'on a phone'], ['en', PHONE, 'on a phone'], ['ja', PHONE, 'on a phone'],
  ['fr', PHONE, 'on a phone'], ['it', PHONE, 'on a phone'], ['en', WIDE, 'in a window of 1000 px']]) {
  const context = await browser.newContext({ locale: lang, ...device });
  await context.addInitScript(() => {
    window.__cls = 0;
    window.__moved = [];
    new PerformanceObserver(list => {
      for (const entry of list.getEntries()) {
        window.__cls += entry.value;
        for (const source of entry.sources || []) {
          const el = source.node && (source.node.nodeType === 1 ? source.node : source.node.parentElement);
          if (el) window.__moved.push((el.id ? '#' + el.id : el.tagName.toLowerCase()) + ' ' + entry.value.toFixed(4));
        }
      }
    }).observe({ type: 'layout-shift', buffered: true });
  });
  const tab = await context.newPage();
  let late = 0;
  await tab.route(/\.woff2?(\?|$)/, async route => {
    late++;
    await new Promise(done => setTimeout(done, 1000));
    route.continue().catch(() => {});
  });
  await tab.goto(BASE + 'learn?lang=' + lang + '#hallo', { waitUntil: 'load' });
  await tab.waitForSelector('#lessonBody .lessonText p', { timeout: 120000 });
  await tab.evaluate(() => document.fonts.ready);
  await tab.waitForTimeout(1500);
  const seen = await tab.evaluate(() => ({ cls: window.__cls, moved: window.__moved.slice(0, 5),
    name: document.getElementById('sidebarToggle').getAttribute('aria-label') || '' }));
  check(`${lang}: the first lesson ${where}, fonts 1 s late: nothing moves`, late > 0 && seen.cls < 0.01,
    `CLS ${seen.cls.toFixed(4)}, ${late} fonts held back: ${seen.moved.join(' | ')}`);
  if (device === PHONE) check(`${lang}: the phone's button for the lessons is named in the page's language`, seen.name.includes(TOGGLE[lang]), seen.name);
  await context.close();
}

// ---------- 6. a wide window: the masthead keeps its height when Ruby is up ----------
// "Loading Ruby ..." was a third line of the masthead and took 20-25 px
// with it when it went (CLS 0.012 at 1280 px, 0.023 at 820 px). At 880 px
// (the lessons open beside it) and 560 px the masthead is too narrow for a
// subtitle; there the status is one line, cut short, not two or three.
for (const width of [1280, 880, 820, 560]) {
  const context = await browser.newContext({ locale: 'en', viewport: { width, height: 800 } });
  const tab = await context.newPage();
  let release;
  const held = new Promise(resolve => { release = resolve; });
  await tab.route(/ruby\+stdlib\.wasm/, async route => { await held; route.continue().catch(() => {}); });
  await tab.goto(BASE + 'learn?lang=en#hallo', { waitUntil: 'domcontentloaded' });
  await tab.waitForSelector('#lessonBody .lessonText p', { timeout: 120000 });
  const masthead = () => tab.evaluate(() => {
    const status = document.getElementById('kernelStatus');
    return { height: document.querySelector('.column header').getBoundingClientRect().height,
      main: document.querySelector('main').getBoundingClientRect().top + window.scrollY,
      status: !status.hidden && status.getBoundingClientRect().height > 0 };
  });
  const loading = await masthead();
  release();
  await tab.waitForFunction(() => document.getElementById('kernelStatus').hidden, null, { timeout: 120000 });
  const ready = await masthead();
  check(`${width}px wide: the masthead is as tall while Ruby loads as after`,
    loading.status && !ready.status && loading.height === ready.height && loading.main === ready.main,
    JSON.stringify({ loading, ready }));
  await context.close();
}

await browser.close();
console.log(failures === 0 ? 'ALL PHONE AND A11Y TESTS OK' : `${failures} FAILURES`);
process.exit(failures === 0 ? 0 : 1);
