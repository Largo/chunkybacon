// Headless test for CRuby's wasm in Cache Storage (html/ruby_wasm.js,
// docs/HANDOVER.md §6c2): the landing page puts it there once idle, the
// course then only asks whether it changed (a 304, no 10 MB), the kernel
// comes up from the copy, also when the network fails to answer for it,
// and a new version on the server replaces the copy. About 40 s.
//
//   BASE=http://127.0.0.1:8011/ node test/ruby_wasm_test.mjs   (the default: the dev server's port)
import { chromium } from './playwright.mjs';

const BASE = process.env.BASE || 'http://127.0.0.1:8011/';
const COURSE = new URL('learn', BASE).href;
const WASM = /ruby\+stdlib\.wasm$/;
const browser = await chromium.launch();
let failures = 0;
const check = (name, cond, seen) => {
  console.log(`${cond ? 'PASS' : 'FAIL'} ${name}${cond || seen === undefined ? '' : `\n     seen: ${JSON.stringify(seen)}`}`);
  if (!cond) failures++;
};
const kernelReady = p => p.waitForFunction(() => window.ChunkyBridge && window.ChunkyBridge.ready, null, { timeout: 120000 })
  .then(() => true, () => false);
// waitForFunction takes an async function's Promise for a truthy answer,
// so the copy is looked for from here
const until = async (test, ms) => {
  for (const end = Date.now() + ms; Date.now() < end; await new Promise(r => setTimeout(r, 500))) {
    if (await test()) return true;
  }
  return false;
};
const cachedEtag = p => p.evaluate(async () => {
  const copy = await (await caches.open('chunky-ruby-wasm-1')).match('ruby+stdlib.wasm');
  return copy ? copy.headers.get('ETag') || copy.headers.get('Last-Modified') : null;
});

const ctx = await browser.newContext();
const page = await ctx.newPage();
const seen = [];   // the wasm's answers: status and body size
page.on('response', async r => {
  if (!WASM.test(r.url())) return;
  const body = r.status() === 200 ? await r.body().then(b => b.length, () => -1) : 0;
  seen.push({ status: r.status(), body });
});

// the landing page fills the cache once idle
await page.goto(BASE);
await until(() => cachedEtag(page), 60000);
const etag = await cachedEtag(page);
check('the landing page puts Ruby into Cache Storage', Boolean(etag), seen);
check('…with one download', seen.filter(s => s.status === 200).length === 1, seen);

// the course: a 304, no second download, the kernel up
seen.length = 0;
await page.goto(COURSE + '#hallo');
check('the course comes up', await kernelReady(page));
check('…asking only whether Ruby changed (a 304)', seen.length === 1 && seen[0].status === 304, seen);
await page.click('.run-cell[data-idx="1"]');
await page.waitForFunction(() => /2/.test(document.querySelector('#cell-out-1')?.textContent || ''), null, { timeout: 30000 }).catch(() => {});
check('…and runs a cell', /2/.test(await page.textContent('#cell-out-1')));

// no answer for the wasm (the network gone): the copy
await ctx.route(WASM, route => route.abort());
await page.goto('about:blank');
await page.goto(COURSE + '#hallo');
check('without an answer for the wasm, the copy starts Ruby', await kernelReady(page));
await ctx.unroute(WASM);

// a server error for the check (a 500 mid-deploy): the copy too, kept
await ctx.route(WASM, route => route.fulfill({ status: 500, body: 'oops' }));
await page.goto('about:blank');
await page.goto(COURSE + '#hallo');
check('with a 500 for the wasm, the copy starts Ruby', await kernelReady(page));
check('…and stays', (await cachedEtag(page)) === etag, await cachedEtag(page));
await ctx.unroute(WASM);

// a new version on the server (another ETag): downloaded and kept
await ctx.route(WASM, async route => {
  const headers = { ...route.request().headers() };
  delete headers['if-none-match'];
  delete headers['if-modified-since'];
  const response = await route.fetch({ headers });
  await route.fulfill({ response, headers: { ...response.headers(), etag: '"a-new-ruby"' } });
});
seen.length = 0;
await page.goto('about:blank');
await page.goto(COURSE + '#hallo');
check('a new Ruby on the server starts the kernel', await kernelReady(page));
await until(async () => (await cachedEtag(page)) === '"a-new-ruby"', 30000);
check('…and replaces the copy', (await cachedEtag(page)) === '"a-new-ruby"', await cachedEtag(page));
await ctx.unroute(WASM);

await browser.close();
console.log(failures ? `${failures} FAILED` : 'all passed');
process.exit(failures ? 1 : 0);
