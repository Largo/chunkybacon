// Headless test for a newcomer's first minutes (docs/PEDAGOGY.md P12-P19):
// the landing page's way in, what the first exercise says to the usual
// first mistakes (a typo in puts, quotation marks a phone puts in, a
// forgotten quote, a decimal comma), what a failed check says and how
// little of the hints it gives away, the keyboard's way out of an editor,
// and saved code that follows a cell to a new place in its lesson.
//
//   BASE=http://127.0.0.1:8011/ node test/first_run_test.mjs   (the default: the dev server's port)
import { chromium } from './playwright.mjs';

const BASE = (process.env.BASE || 'http://127.0.0.1:8011/').replace(/\/$/, '') + '/';
const COURSE = new URL('learn', BASE).href;
const browser = await chromium.launch();

let failures = 0;
const check = (name, cond, seen) => {
  console.log(`${cond ? 'PASS' : 'FAIL'} ${name}${cond || seen === undefined ? '' : `\n     seen: ${String(seen).slice(0, 400)}`}`);
  if (!cond) failures++;
};
const kernelReady = p => p.waitForFunction(() => window.ChunkyBridge && window.ChunkyBridge.ready, null, { timeout: 120000 });

// "feedback" on lesson 1's exercise, as a lesson would carry it
// (html/exercise_feedback.rb): added to lessons.js on its way to the page,
// so the shell and the kernel both read it
const FEEDBACK = `
;(function () {
  var d = JSON.parse(window.LESSONS_JSON);
  var hallo = d.lessons.find(function (l) { return l.id === "hallo"; });
  Object.keys(d.ui).forEach(function (lang) {
    var x = hallo[lang].cells.find(function (c) { return c.t === "x"; });
    x.feedback = [
      { "if": 'output.include?("Hello") || result.to_s.include?("Hello")', "say": "TEST-NEARLY the cell shows %{shown}, the task asks for <code>Hello, World!</code>." },
      { "if": "result == 42", "say": "TEST-42 the value is %{result}, printed: %{output}." }
    ];
  });
  window.LESSONS_JSON = JSON.stringify(d);
})();
`;

async function open(ctx, hash, { feedback = false } = {}) {
  const page = await ctx.newPage();
  page.on('pageerror', e => console.log('[pageerror]', e.message));
  if (feedback) {
    await page.route('**/lessons.js*', async route => {
      const response = await route.fetch();
      await route.fulfill({ response, body: (await response.text()) + FEEDBACK });
    });
  }
  await page.goto(COURSE + hash, { waitUntil: 'domcontentloaded' });
  await page.waitForSelector('#app', { state: 'visible', timeout: 120000 });
  await kernelReady(page);
  return page;
}

const exerciseIdx = page => page.getAttribute('.cell.exercise .run-cell', 'data-idx');
// the exercise's cell with +code+ in it, run: what stands below it
async function attempt(page, code) {
  const idx = await exerciseIdx(page);
  if (code !== null) await page.evaluate(([i, c]) => window.cellEditors[i].setValue(c), [idx, code]);
  const runs = await page.evaluate(() => (window.__runs = window.__runs || 0));
  await page.evaluate(() => {
    if (!window.__counting) {
      window.__counting = true;
      window.addEventListener('chunky:ran', () => { window.__runs += 1; });
    }
  });
  await page.click('.cell.exercise .run-cell');
  await page.waitForFunction(n => window.__runs > n, runs, { timeout: 60000 });
  await page.waitForTimeout(100);
  return (await page.textContent(`#cell-out-${idx}`)) || '';
}
const bubble = page => page.innerText('#chunkyText');
const hintSteps = async page => page.$$eval(`#cell-hints-${await exerciseIdx(page)} .hint-step`, list => list.map(e => e.textContent));
const hintButton = async page => page.textContent(`.hint-cell[data-idx="${await exerciseIdx(page)}"]`);

// ---------- the landing page ----------
{
  const ctx = await browser.newContext({ locale: 'en-US', viewport: { width: 390, height: 844 } });
  const page = await ctx.newPage();
  await page.goto(BASE, { waitUntil: 'domcontentloaded' });
  const line = page.locator('#newcomer');
  check('landing: a line for someone who has never programmed', (await line.innerText()).trim() === 'Never programmed? Start with lesson 1.', await line.innerText());
  const box = await line.boundingBox();
  const start = await page.locator('#start').boundingBox();
  check('landing: it stands under "Begin with lesson 1", on the first screen of a phone',
        box && start && box.y >= start.y + start.height && box.y + box.height <= 844, JSON.stringify([box, start]));
  const sample = await page.locator('.hero .cell').innerText();
  check('landing: the sample is lesson 1\'s own first line', sample.includes('puts "Chunky Bacon!"') && sample.includes('=> 42') && !sample.includes('map'), sample);
  for (const [lang, words] of [['de', 'Noch nie programmiert?'], ['ja', 'プログラミングは初めてですか'], ['fr', 'Jamais programmé'], ['it', 'Mai programmato?']]) {
    const other = await (await browser.newContext({ locale: lang, viewport: { width: 390, height: 844 } })).newPage();
    await other.goto(BASE, { waitUntil: 'domcontentloaded' });
    const text = await other.locator('#newcomer').innerText();
    check(`landing (${lang}): the line in its language`, text.includes(words), text);
    await other.context().close();
  }
  // someone who has been here: "Continue" and how far, not the newcomer's line
  await page.evaluate(() => { localStorage.setItem('chunky_done', '["hallo"]'); localStorage.setItem('chunky_current', 'rechnen'); });
  await page.reload({ waitUntil: 'load' });
  check('landing: a returning learner gets "Continue" in its place',
        !(await line.isVisible()) && (await page.locator('#continue').isVisible()));

  // one who has opened lesson 1 and finished nothing is a newcomer still -
  // also where the table of contents does not arrive (welcome.js then has
  // no lesson names, and must not take this visitor for a returning one)
  await page.evaluate(() => { localStorage.removeItem('chunky_done'); localStorage.setItem('chunky_current', 'hallo'); });
  await page.reload({ waitUntil: 'load' });
  check('landing: lesson 1 opened, nothing finished: the newcomer\'s line stays',
        (await line.isVisible()) && !(await page.locator('#continue').isVisible()));
  await page.route('**/lesson-index.js*', route => route.abort());
  await page.reload({ waitUntil: 'load' });
  check('landing: the same without the table of contents',
        (await page.evaluate(() => !window.CHUNKY_INDEX)) && (await line.isVisible()) && !(await page.locator('#continue').isVisible()),
        JSON.stringify(await page.evaluate(() => [!window.CHUNKY_INDEX, document.getElementById('newcomer').hidden, document.getElementById('continue').hidden])));
  await page.evaluate(() => localStorage.setItem('chunky_current', 'rechnen'));
  await page.reload({ waitUntil: 'load' });
  check('landing: without the table of contents a returning learner still gets "Continue"',
        !(await line.isVisible()) && (await page.locator('#continue').isVisible()));
  await ctx.close();
}

// ---------- lesson 1's exercise: the first mistakes ----------
{
  const ctx = await browser.newContext({ locale: 'en-US' });
  const page = await open(ctx, '#hallo', { feedback: true });

  // a first click on ▶ with the starter still in the cell
  for (let i = 0; i < 3; i++) await attempt(page, null);
  let said = await bubble(page);
  check('untouched starter: Chunky says the cell has nothing of the learner\'s yet', said.includes('nothing of yours yet') && said.includes('#'), said);
  check('untouched starter: three runs reveal no hint', (await hintSteps(page)).length === 0 && (await hintButton(page)) === '💡 Hint');
  check('untouched starter: the hint panel stays away',
        await page.evaluate(i => document.getElementById('cell-hints-' + i).hidden, await exerciseIdx(page)));

  // a typo in puts: Ruby offers puts and putc
  let out = await attempt(page, '# Your code:\nput "Hello, World!"');
  check('put: "Did you mean puts?"', out.includes('Did you mean puts?') && !/Did you mean putc/.test(out) && !out.includes('putc exists'), out);
  out = await attempt(page, 'pust "Hello, World!"');
  check('pust: "Did you mean puts?"', out.includes('Did you mean puts?'), out);
  out = await attempt(page, 'Puts "Hello, World!"');
  check('Puts: it has puts', out.includes('puts') && !out.includes('putc'), out);

  // quotation marks and full-width characters
  out = await attempt(page, '# Your code:\nputs \u201CHello, World!\u201D');
  check('typographic quotes are named, with the straight one',
        out.includes('Line 2 has typographic quotation marks (\u201C \u201D)') && out.includes('Ruby reads only the straight one: "'), out);
  check('... and Ruby\'s own words are not the explanation', !out.includes('Often the real mistake is just before it'), out);
  out = await attempt(page, 'puts \u201EHallo, Welt!\u201C');
  check('German low quotes are named', out.includes('typographic quotation marks (\u201E \u201C)'), out);
  out = await attempt(page, 'puts \u201DHello, World!\u201D');
  check('right quotes on both sides are named', out.includes('typographic quotation marks (\u201D)'), out);
  out = await attempt(page, 'puts \u2018Hello, World!\u2019');
  check('typographic single quotes are named', out.includes('typographic quotation marks (\u2018 \u2019)'), out);
  out = await attempt(page, 'puts \u00ABHello, World!\u00BB');
  check('guillemets are named', out.includes('typographic quotation marks (\u00AB \u00BB)'), out);
  out = await attempt(page, 'puts\uFF08"Hello, World!"\uFF09');
  check('full-width brackets are named, with the half-width form', out.includes('full-width character (\uFF08)') && out.includes('half-width form: ('), out);
  out = await attempt(page, 'puts\u3000"Hello, World!"');
  check('a full-width space is named', out.includes('full-width space') && !out.includes('Did you mean'), out);
  out = await attempt(page, 'puts "She said \u201CHello, World!\u201D"');
  check('typographic quotes inside a string are text', out.includes('\u201CHello, World!\u201D') && !out.includes('typographic'), out);
  check('... and pass the check', (await page.getAttribute('#chunkyChat', 'class')).includes('pass'));

  // a forgotten quote
  out = await attempt(page, 'puts Hello, World!');
  check('a forgotten quote: the quotes come first, in words the lesson has',
        out.includes('Is Hello meant as text?') && out.includes('Then put it in quotes: "Hello"') && !out.includes('class or constant'), out);
  check('errors use up no hints', (await hintSteps(page)).length === 0 && (await hintButton(page)) === '💡 Hint');

  // a failed check: what the lesson says about the attempt, no hint used up
  out = await attempt(page, 'puts "Hello World"');
  said = await bubble(page);
  check('feedback: the bubble says what the cell showed and what the task asks',
        said.includes('TEST-NEARLY the cell shows Hello World, the task asks for Hello, World!.'), said);
  check('feedback: the attempt is quoted as code',
        await page.$eval('#chunkyText', e => [...e.querySelectorAll('code')].some(c => c.textContent === 'Hello World')));
  check('feedback: the bubble points at 💡, and no hint is used up',
        said.includes('The 💡 button on the cell has the next hint') && (await hintSteps(page)).length === 0 && (await hintButton(page)) === '💡 Hint', said);
  await attempt(page, '"Hello"');
  said = await bubble(page);
  check('feedback: a value is shown as => value', said.includes('the cell shows => "Hello"'), said);
  await attempt(page, 'puts "<b>six</b> & seven"\n42');
  said = await bubble(page);
  check('feedback: the second entry answers where the first does not hold, output and value filled in and escaped',
        said.includes('TEST-42 the value is 42, printed: <b>six</b> & seven.') && !(await page.$('#chunkyText b')), said);

  // a failed check the lesson has no words for: the nudge, once
  await attempt(page, 'puts "Hi"');
  said = await bubble(page);
  let steps = await hintSteps(page);
  check('no feedback: the first failed check shows the nudge', steps.length === 1 && said.includes(steps[0].replace('💡 ', '').slice(0, 30)), said);
  await attempt(page, 'puts "Ho"');
  await attempt(page, 'puts "Hum"');
  said = await bubble(page);
  steps = await hintSteps(page);
  check('no feedback: further failed checks reveal nothing more', steps.length === 1 && (await hintButton(page)) === '💡 Another hint', steps.join(' | '));
  check('... the bubble says where the next hint is', said.includes("not quite right yet") && said.includes('The 💡 button on the cell has the next hint'), said);
  await page.click('.cell.exercise .hint-cell');
  check('💡 gives the next step', (await hintSteps(page)).length === 2);

  out = await attempt(page, 'puts "Hello, World!"');
  check('the solution passes', (await page.getAttribute('#chunkyChat', 'class')).includes('pass') && !(await bubble(page)).includes('TEST-'), await bubble(page));
  await ctx.close();
}

// ---------- other languages: the same explanations, in theirs ----------
{
  const ctx = await browser.newContext({ locale: 'de-DE' });
  const page = await open(ctx, '#hallo');
  let out = await attempt(page, 'put "Hallo, Welt!"');
  check('de: put -> puts', out.includes('Meintest du puts?') && !out.includes('putc'), out);
  out = await attempt(page, 'puts \u201EHallo, Welt!\u201C');
  check('de: typographic quotes', out.includes('typografische Anführungszeichen (\u201E \u201C)'), out);
  await attempt(page, await page.evaluate(i => window.LESSONS.lessons[0].de.cells[i].code, Number(await exerciseIdx(page))));
  check('de: the untouched starter', (await bubble(page)).includes('noch nichts von dir'), await bubble(page));
  const sums = await open(ctx, '#rechnen');
  out = await attempt(sums, '3 * 17 / 4,0');
  check('de: a decimal comma', out.includes('Ruby schreibt Kommazahlen mit Punkt') && out.includes('4.0') && !out.includes('Rubys eigene Worte'), out);
  await ctx.close();

  const ja = await browser.newContext({ locale: 'ja-JP' });
  const jp = await open(ja, '#hallo');
  out = await attempt(jp, 'puts\uFF08"Hello, World!"\uFF09');
  check('ja: full-width brackets', out.includes('全角の文字（\uFF08）') && out.includes('半角'), out);
  out = await attempt(jp, 'puts\u3000"Hello, World!"');
  check('ja: a full-width space', out.includes('全角スペース'), out);
  out = await attempt(jp, 'puts \u201DHello, World!\u201D');
  check('ja: typographic quotes', out.includes('引用符（\u201D）'), out);
  await ja.close();
}

// ---------- the first six lessons' own feedback (lessons.js "feedback") ----------
// what a learner is told about the likely wrong attempts: the text speaks
// to the attempt, no hint is used up, and the starter still gets its own words
{
  const ctx = await browser.newContext({ locale: 'en-US' });
  const tries = {
    hallo: [['puts "Hello World"', ['the cell shows Hello World', 'exactly Hello, World!', 'comma']],
            ['puts "Bacon"', ['Not yet: the cell shows Bacon', 'Hello, World!']]],
    rechnen: [['3 * 17 / 4', ['The cell shows => 12', '7 / 2', 'decimal point']],
              ['12.75', ['12.75 is right', 'division with /']],
              ['puts 3 * 17', ['51 is the whole bill']]],
    variablen: [['name = "Kaz"\nage = "7"', ['age is in quotes', 'without quotes']],
                ['name = "Kaz"', ['One of the two variables is still missing']]],
    strings: [['favorite_food = "Chunky Bacon"\nputs "On the menu: " + favorite_food.upcase + "!"', ['The sentence is right', 'with #{}', 'join pieces with +']],
              ['favorite_food = "Chunky Bacon"\nputs \'On the menu: #{favorite_food.upcase}!\'', ['was not replaced', 'only inside double quotes']],
              ['favorite_food = "CHUNKY BACON"\nputs "On the menu: #{favorite_food}!"', ['the capitals were typed in', 'upcase']],
              ['favorite_food = "Chunky Bacon"\nputs "On the menu: #{favorite_food}!"', ['wants the food in capitals']]],
    wenn: [['number = 7\nif number > 10\n  "big"\n# elsif number > 5\n  "medium"\nelse\n  "small"\nend', ['still starts with #', 'Take the # away']],
           ['number = 7\nif number > 10\n  "big"\nelseif number > 5\n  "medium"\nelse\n  "small"\nend', ["Ruby's word is elsif", 'no e after the s']],
           ['number = 7\nif number > 10\n  "big"\nelsif number > 100\n  "huge"\nelse\n  "medium"\nend', ['One of the three answers is gone']],
           ['number = 7\nif number > 10\n  "big"\nelsif number > 8\n  "medium"\nelse\n  "small"\nend', ['The elsif is there', 'the cell shows => "small"', 'greater than 5']]],
    schleifen: [[Array(5).fill('puts "Chunky Bacon!"').join('\n'), ['Five times', 'let a loop do the repeating']],
                ['3.times do\n  puts "Chunky Bacon!"\nend', ['not five times']],
                ['5.times do\n  puts "Chunky Bacon"\nend', ['exactly Chunky Bacon!', 'exclamation mark']],
                ['5.times do\n  "Chunky Bacon!"\nend', ['Nothing was printed', 'needs a puts']]],
  };
  for (const [id, list] of Object.entries(tries)) {
    const page = await open(ctx, '#' + id);
    const lesson = await page.evaluate(i => window.LESSONS.lessons.find(l => l.id === i).en.cells.find(c => c.t === 'x' && !c.bonus), id);
    await attempt(page, null);
    let said = await bubble(page);
    check(`${id}: the untouched starter gets the starter's words, not feedback`, /nothing of yours yet|still as it was/.test(said), said);
    for (const [code, words] of list) {
      await attempt(page, code);
      said = await bubble(page);
      check(`${id}: ${JSON.stringify(code.split('\n').slice(-3).join(' ⏎ ').slice(0, 60))} is answered in words about it`,
            words.every(w => said.includes(w)) && !said.includes('not quite right yet'), said);
      // Chunky's bubble is at the end of the lesson, below the bonus: the words are at the cell too
      const at = await page.$eval(`#cell-out-${await exerciseIdx(page)}`, out => (out.querySelector('.cell-said') || { innerText: '' }).innerText);
      check(`${id}: ... and the words stand below the cell's output`, words.every(w => at.includes(w)), at);
    }
    {
      const idx = await exerciseIdx(page);
      await page.locator(`#cell-out-${idx} .cell-said`).scrollIntoViewIfNeeded();
      const seen = await page.evaluate(i => {
        const r = document.querySelector(`#cell-out-${i} .cell-said`).getBoundingClientRect();
        const run = document.querySelector(`.run-cell[data-idx="${i}"]`).getBoundingClientRect();
        return { gap: Math.round(r.top - run.bottom), wide: document.documentElement.scrollWidth - document.documentElement.clientWidth };
      }, idx);
      check(`${id}: the note is part of the cell (under ▶ and the output), and nothing is wider than the page`,
            seen.gap >= 0 && seen.gap < 400 && seen.wide <= 0, JSON.stringify(seen));
    }
    check(`${id}: feedback used up no hint`, (await hintSteps(page)).length === 0 && (await hintButton(page)) === '💡 Hint', (await hintSteps(page)).join(' | '));
    check(`${id}: the bubble says where the hints are`, said.includes('The 💡 button on the cell has the next hint'), said);
    await attempt(page, lesson.solution);
    check(`${id}: the lesson's solution passes`, (await page.getAttribute('#chunkyChat', 'class')).includes('pass'), await bubble(page));
    await page.close();
  }
  await ctx.close();

  // the other languages have the same entries, in their words
  for (const [locale, id, code, words] of [
    ['de-DE', 'hallo', 'puts "Hallo Welt"', ['Die Zelle zeigt Hallo Welt', 'genau Hallo, Welt!']],
    ['de-DE', 'wenn', 'zahl = 7\nif zahl > 10\n  "gross"\n# elsif zahl > 5\n  "mittel"\nelse\n  "klein"\nend', ['beginnt noch mit #']],
    ['ja-JP', 'rechnen', '3 * 17 / 4', ['=> 12', '整数のまま']],
    ['fr-FR', 'strings', 'favorite_food = "Chunky Bacon"\nputs "On the menu: " + favorite_food.upcase + "!"', ['La phrase est juste', 'avec #{}']],
    ['it-IT', 'schleifen', Array(5).fill('puts "Chunky Bacon!"').join('\n'), ['Cinque volte', 'un ciclo']]]) {
    const other = await browser.newContext({ locale });
    const page = await open(other, '#' + id);
    await attempt(page, code);
    const said = await bubble(page);
    check(`${locale} ${id}: feedback in its language`, words.every(w => said.includes(w)), said);
    await other.close();
  }
}

// ---------- the keyboard's way out of an editor is told ----------
{
  const ctx = await browser.newContext({ locale: 'en-US' });
  const page = await open(ctx, '#hallo');
  const state = () => page.evaluate(() => {
    const wrap = window.cellEditors[1].getWrapperElement();
    const note = wrap.querySelector('.cell-key-hint');
    const r = note.getBoundingClientRect();
    const w = wrap.getBoundingClientRect();
    const cell = wrap.closest('.cell').getBoundingClientRect();
    return { visible: getComputedStyle(note).visibility === 'visible', text: note.textContent,
             inside: r.left >= w.left && r.right <= w.right && r.top >= w.top && r.bottom <= w.bottom && r.width > 0,
             cell: [cell.top, cell.height, document.documentElement.scrollHeight].join('/'),
             described: window.cellEditors[1].getInputField().getAttribute('aria-describedby') === note.id };
  });
  const before = await state();
  check('keyboard line: hidden at first, and the input\'s description', !before.visible && before.described &&
        before.text === 'Shift+Enter runs the code. Escape, then Tab, leaves the editor.', JSON.stringify(before));
  // a mouse click into the editor: no line
  await page.click('.cell .CodeMirror');
  check('keyboard line: a click into the editor does not show it', !(await state()).visible);
  // Tab indents: now it says how to leave
  await page.keyboard.press('Tab');
  let now = await state();
  check('keyboard line: Tab in the editor shows it, inside the editor', now.visible && now.inside, JSON.stringify(now));
  check('keyboard line: nothing moves', now.cell === before.cell, `${before.cell} -> ${now.cell}`);
  await page.keyboard.type('x');
  check('keyboard line: typing puts it away', !(await state()).visible);
  await page.keyboard.press('Escape');
  await page.keyboard.press('Tab');
  now = await state();
  check('keyboard line: Escape, then Tab leaves the editor, as it says',
        !now.visible && !(await page.evaluate(() => !!document.activeElement.closest('.CodeMirror'))));
  // back with the keyboard: shown on arrival
  await page.keyboard.press('Shift+Tab');
  now = await state();
  check('keyboard line: shown when the keyboard brings the focus into the editor',
        now.visible && (await page.evaluate(() => !!document.activeElement.closest('.CodeMirror'))), JSON.stringify(now));
  await ctx.close();
}

// ---------- saved code follows a cell that moved inside its lesson ----------
{
  const ctx = await browser.newContext({ locale: 'en-US' });
  const page = await open(ctx, '#hallo');
  const idx = Number(await exerciseIdx(page));
  const keys = await page.evaluate(i => {
    // Store.fingerprint (html/shell/store.rb)
    const fingerprint = code => {
      let hash = 0;
      for (const byte of new TextEncoder().encode(code)) hash = (hash * 31 + byte) % 2147483647;
      return hash.toString(36);
    };
    const starter = window.LESSONS.lessons[0].en.cells[i].code;
    const key = at => `chunky_cell_en_hallo_${at}@${fingerprint(starter)}`;
    Object.keys(localStorage).filter(k => k.startsWith('chunky_cell_')).forEach(k => localStorage.removeItem(k));
    // as saved when the exercise sat two cells further up
    localStorage.setItem(key(i - 2), 'puts "saved before the lesson changed"');
    return { old: key(i - 2), now: key(i) };
  }, idx);
  await page.reload({ waitUntil: 'domcontentloaded' });
  await page.waitForSelector('#app', { state: 'visible', timeout: 120000 });
  await page.waitForFunction(i => window.cellEditors && window.cellEditors[i], idx);
  const seen = await page.evaluate(([i, k]) => ({ code: window.cellEditors[i].getValue(), old: localStorage.getItem(k.old), now: localStorage.getItem(k.now) }), [idx, keys]);
  check('moved cell: the exercise opens with the saved code', seen.code === 'puts "saved before the lesson changed"', JSON.stringify(seen));
  check('moved cell: the code is filed under the cell\'s key now, the old key is gone',
        seen.now === 'puts "saved before the lesson changed"' && seen.old === null, JSON.stringify(seen));
  await ctx.close();
}

await browser.close();
console.log(failures ? `\n${failures} FAILED` : '\nALL PASSED');
process.exit(failures ? 1 : 0);
