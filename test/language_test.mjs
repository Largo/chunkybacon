// Headless test for the language the page opens in (shell/bridge.js):
// ?lang= in the address, then the last choice, then the browser's preferred
// languages, then English.
//
//   BASE=http://127.0.0.1:8011/ node test/language_test.mjs   (the default: the dev server's port)
import { chromium } from './playwright.mjs';

const BASE = process.env.BASE || 'http://127.0.0.1:8011/';
// BASE is the site, whose "/" is the landing page (HANDOVER §7c); the course:
const COURSE = new URL('learn', BASE).href;
const browser = await chromium.launch();
let failures = 0;
const check = (name, cond) => { console.log(`${cond ? 'PASS' : 'FAIL'} ${name}`); if (!cond) failures++; };

// a fresh browser with these preferred languages, at this address
async function visit(languages, path = '#hallo') {
  const ctx = await browser.newContext({ locale: languages[0] });
  await ctx.addInitScript(list => {
    Object.defineProperty(navigator, 'languages', { get: () => list });
  }, languages);
  const page = await ctx.newPage();
  page.on('pageerror', e => console.log('[pageerror]', e.message));
  await page.goto(COURSE + path, { waitUntil: 'domcontentloaded' });
  await page.waitForSelector('#app', { state: 'visible', timeout: 120000 });
  return page;
}
const lang = page => page.getAttribute('html', 'lang');
const reload = async page => {
  await page.reload({ waitUntil: 'domcontentloaded' });
  await page.waitForSelector('#app', { state: 'visible', timeout: 120000 });
};

let page = await visit(['en-US', 'en']);
check('an English browser gets English', (await lang(page)) === 'en' &&
  (await page.textContent('#siteSubtitle')).includes('A Ruby notebook'));
await page.context().close();

page = await visit(['ja-JP']);
check('a Japanese browser gets Japanese', (await lang(page)) === 'ja');
await page.context().close();

page = await visit(['de-CH', 'en']);
check('a Swiss German browser gets German', (await lang(page)) === 'de' &&
  (await page.textContent('#siteSubtitle')).includes('Ruby-Notizbuch'));
await page.context().close();

page = await visit(['fr-CH', 'de-CH', 'en']);
check('a Swiss French browser gets French', (await lang(page)) === 'fr');
await page.context().close();

page = await visit(['it-CH', 'de-CH']);
check('a Swiss Italian browser gets Italian', (await lang(page)) === 'it');
await page.context().close();

page = await visit(['fr-FR']);
check('a French browser gets French', (await lang(page)) === 'fr');
await page.context().close();

page = await visit(['it-IT', 'en']);
check('an Italian browser gets Italian', (await lang(page)) === 'it');
await page.context().close();

page = await visit(['es-ES', 'de-DE', 'en']);
check('the first preferred language the course has wins', (await lang(page)) === 'de');
await page.context().close();

page = await visit(['es-ES', 'pt']);
check('a language the course lacks falls back to English', (await lang(page)) === 'en');
await page.context().close();

for (const code of ['fr', 'it']) {
  page = await visit(['en-US'], `?lang=${code}#hallo`);
  check(`?lang=${code} picks ${code}`, (await lang(page)) === code &&
    (await page.$eval('#langSelect', s => s.value)) === code);
  await page.context().close();
}

page = await visit(['en-US'], '?v=1&lang=ja#irb');
check('?lang= picks the language', (await lang(page)) === 'ja');
check('?lang= leaves the address, the rest stays', page.url().endsWith('/learn?v=1#irb'));
check('?lang= is kept as the choice', (await page.evaluate(() => localStorage.getItem('chunky_lang'))) === 'ja');
await page.goto(COURSE + '#hallo', { waitUntil: 'domcontentloaded' });
await page.waitForSelector('#app', { state: 'visible', timeout: 120000 });
check('the next visit without ?lang= stays Japanese', (await lang(page)) === 'ja');
await page.context().close();

page = await visit(['en-US'], '?lang=xx#hallo');
check('an unknown ?lang= is ignored', (await lang(page)) === 'en' && !page.url().includes('lang='));
await page.context().close();

page = await visit(['en-US']);
await page.selectOption('#langSelect', 'de');
await page.waitForTimeout(300);
await reload(page);
check('the last choice beats the browser', (await lang(page)) === 'de');
await page.context().close();

await browser.close();
console.log(failures === 0 ? 'ALL LANGUAGE TESTS OK' : `${failures} FAILURES`);
process.exit(failures === 0 ? 0 : 1);
