// Where Playwright is, for every test/*.mjs: it is installed in a different
// place on every machine, and a test that imports an absolute path runs on
// one of them only. The first of these that is there:
//
//   PLAYWRIGHT_PATH   the module's entry file, .../node_modules/playwright/index.mjs
//                     (or index.js); set and not there is an error, not a fallback
//   PLAYWRIGHT_DIR    the package's folder, .../node_modules/playwright
//                     (what the experiments' scripts read)
//   /usr/local/lib/node_modules/playwright/index.mjs   a global `npm i -g playwright`
//   "playwright"      the package, where Node finds one from test/ (a node_modules
//                     folder above it; an import does not read NODE_PATH)
//
//   import { chromium, devices } from './playwright.mjs';
//   PLAYWRIGHT_PATH=/opt/node-tools/node_modules/playwright/index.js node test/jump_test.mjs
import { pathToFileURL, fileURLToPath } from 'node:url';
import { existsSync } from 'node:fs';
import { join, resolve } from 'node:path';

const GLOBAL = '/usr/local/lib/node_modules/playwright/index.mjs';
// an absolute path as an import specifier: a file: URL (on Windows, "C:\..." is none)
const specifier = (path) => pathToFileURL(resolve(path)).href;
const notFound = (error) => error && (error.code === 'ERR_MODULE_NOT_FOUND' || error.code === 'MODULE_NOT_FOUND');
// is this candidate there at all? A file by its path; the package by
// resolving its name, without loading it
async function present(place) {
  if (place === 'playwright') {
    try { import.meta.resolve(place); return true; } catch (error) { if (notFound(error)) return false; throw error; }
  }
  // GLOBAL may be redirected by a resolve hook: only a failed import can tell
  if (place === GLOBAL && !existsSync(GLOBAL)) {
    try { await import(place); return true; } catch (error) { if (notFound(error)) return false; throw error; }
  }
  return existsSync(place.startsWith('file:') ? fileURLToPath(place) : place);
}

async function find() {
  const { PLAYWRIGHT_PATH, PLAYWRIGHT_DIR } = process.env;
  if (PLAYWRIGHT_PATH) return import(specifier(PLAYWRIGHT_PATH));   // as asked, or its error
  const tried = [];
  // the global path as written, not as a file: URL: a resolve hook that
  // redirects it (node --import ./tmp/playwright_redirect.mjs) still sees it
  const places = [PLAYWRIGHT_DIR && specifier(join(PLAYWRIGHT_DIR, 'index.mjs')), GLOBAL, 'playwright'].filter(Boolean);
  for (const place of places) {
    // absent is one thing, broken another: a candidate that is there is
    // loaded, and what its loading raises (a missing dependency) is shown
    if (!(await present(place))) { tried.push(place); continue; }
    return import(place);
  }
  throw new Error(`Playwright not found (tried ${tried.join(', ')}).\n` +
    'Set PLAYWRIGHT_PATH to its entry file, e.g. PLAYWRIGHT_PATH=/path/to/node_modules/playwright/index.mjs');
}

const found = await find();
// index.js (CommonJS) arrives as { default: {...} }, index.mjs with its names
const playwright = found.chromium ? found : found.default;

export const { chromium, firefox, webkit, devices, selectors, errors, request } = playwright;
export default playwright;
