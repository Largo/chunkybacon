// What a failed check says in the Rails and Active Record lessons that only a
// browser runs (check_harness.rb's BROWSER_ONLY, so its FEEDBACK_WRONG cannot
// hold them): every wrong answer below is answered by the feedback entry it
// names, every entry of an exercise is reached, and the solution passes after
// all of them - in English and German; ja, fr and it have en's conditions
// (lint_lessons.rb compares them).
//
//   BASE=http://127.0.0.1:8011/ node rails_feedback_test.mjs     (~2 min)
//   ... node rails_feedback_test.mjs rails-crud:de rails-mvc     (only those)
import { chromium } from './playwright.mjs';

const BASE = process.env.BASE || 'http://127.0.0.1:8011/';
const COURSE = new URL('learn', BASE).href;
const only = process.argv.slice(2);

// Each wrong answer is the solution with one thing changed: [entry, change].
// A class keeps what an earlier attempt declared in it, as it does for a
// learner: an answer without a validation or an action comes first.
const WRONG = {
  activerecord: (w) => [
    [0, (s) => s.replace('validates :name, presence: true', '# validates ...')],
    [1, (s) => s.replace(`${w.regulars}.map(&:name)`, `puts ${w.regulars}.map(&:name)`)],
    [1, (s) => s.replace(`${w.regulars}.map(&:name)`, w.regulars)],
    [2, (s) => s.replace(`where("${w.visits} >= ?", 2)`, `where(${w.visits}: 2)`)],
    [2, (s) => s.replace('>= ?', '<= ?')],
    [3, (s) => s.replace(`where("${w.visits} >= ?", 2)`, 'all')],
  ],
  'rails-mvc': (w) => [
    [0, (s) => s.replace(/ {2}def show\n.*\n {2}end/, '  # def show\n  # end')],
    [1, (s) => s.replace('params[:id]', '99')],
    [2, (s) => s.replace(`@${w.dish} = `, `${w.dish} = `)],
    [3, (s) => s.replace(`<h2><%= @${w.dish}.name`, `<h2><% @${w.dish}.name`)],
    [4, (s) => s.replace(`<%= @${w.dish}.name %>`, 'The name')],
    [4, (s) => s.replace(`<%= @${w.dish}.name %>`, `@${w.dish}.name`)],
  ],
  'rails-forms': (w) => [
    [0, (s) => s.replace(`${w.form}.number_field`, `${w.form}.numberfield`)],
    [1, (s) => s.replace(`<%= ${w.form}.number_field`, `<% ${w.form}.number_field`)],
    [2, (s) => s.replace(/ *<%= \w+\.number_field.*\n/, '')],
    [2, (s) => s.replace(/ *<%= \w+\.(?:number_field|label) :pr.*\n/g, '').replace(`[:name, :${w.price}]`, '[:name]')],
    [3, (s) => s.replace(`[:name, :${w.price}]`, '[:name]')],
  ],
  'rails-crud': (w) => [
    [0, (s) => s.replace(/( *<%= button_to.*\n)([^]*)( *<\/ul>)/, '$2$1$3')],
    [1, (s) => s.replace('<%= button_to', '<% button_to')],
    [2, (s) => s.replace('button_to', 'link_to')],
    [3, (s) => s.replace(`", ${w.dish}, method`, '", method')],
    [4, (s) => s.replace(', method: :delete', '')],
  ],
  'rails-associations': (w) => [
    [0, (s) => s.replace(`kaz.${w.specials}.map`, `puts kaz.${w.specials}.map`)],
    [1, (s) => s.replace(/.*"Fondue".*\n/, '')],
  ],
  'rails-through': (w) => [
    [0, (s) => s.replace('dependent: :destroy', 'dependent: :nullify')],
    [1, (s) => s.replace('dependent: :destroy', 'dependent: :restrict_with_error')],
    [2, (s) => s.replace(/\n\[[^\n]*\]\s*$/, `\n${w.delivery}.count`)],
  ],
};
const WORDS = {
  en: { regulars: 'regulars', visits: 'visits', dish: 'dish', form: 'form', price: 'price', specials: 'specials', delivery: 'Delivery' },
  de: { regulars: 'stammgaeste', visits: 'besuche', dish: 'gericht', form: 'formular', price: 'preis', specials: 'spezialitaeten', delivery: 'Lieferung' },
};

const chosen = (id, lang) => !only.length || only.some((o) => o === id || o === `${id}:${lang}`);
const unknown = only.filter((o) => !Object.keys(WRONG).some((id) => ['en', 'de'].some((g) => o === id || o === `${id}:${g}`)));
if (unknown.length) {
  console.error(`no such lesson here: ${unknown.join(', ')} (there are ${Object.keys(WRONG).join(', ')}, each also with :en or :de)`);
  process.exit(1);
}

const browser = await chromium.launch();
let failures = 0;
const check = (name, cond, detail = '') => {
  console.log(`${cond ? 'PASS' : 'FAIL'} ${name}${cond || !detail ? '' : ' - ' + String(detail).slice(0, 600)}`);
  if (!cond) failures++;
};

const run = async (id, lang) => {
  const page = await browser.newPage({ locale: lang === 'de' ? 'de-DE' : 'en-US' });
  page.on('pageerror', (e) => { console.log('[pageerror]', e.message); failures++; });
  await page.goto(`${COURSE}?lang=${lang}#${id}`, { waitUntil: 'domcontentloaded' });
  await page.waitForSelector('#app', { state: 'visible', timeout: 120000 });
  const { idx, solution, says } = await page.evaluate(([i, g]) => {
    const cells = window.LESSONS.lessons.find((l) => l.id === i)[g].cells;
    const at = cells.findIndex((c) => c.t === 'x');
    const plain = (html) => { const el = document.createElement('div'); el.innerHTML = html; return el.textContent; };
    return { idx: at, solution: cells[at].solution, says: cells[at].feedback.map((f) => plain(f.say)) };
  }, [id, lang]);
  // ▶ on the exercise runs the cells above it first; a run writes the output
  // anew, so what is said below it belongs to this run
  const answer = async (code) => {
    await page.evaluate(([i, c]) => {
      document.querySelector(`#cell-out-${i} .cell-said`)?.remove();
      document.getElementById('chunkyChat').classList.remove('pass');
      window.cellEditors[i].setValue(c);
    }, [idx, code]);
    await page.click(`.run-cell[data-idx="${idx}"]`);
    await page.waitForFunction((i) => document.querySelector(`#cell-out-${i} .cell-said`)
      || document.getElementById('chunkyChat').className.includes('pass'), idx, { timeout: 180000 }).catch(() => {});
    return page.evaluate((i) => ({
      pass: document.getElementById('chunkyChat').className.includes('pass'),
      said: document.querySelector(`#cell-out-${i} .cell-said .chunky-feedback`)?.textContent,
      out: document.getElementById(`cell-out-${i}`).innerText.slice(-500),
    }), idx);
  };

  const reached = new Set();
  let n = 0;
  for (const [entry, change] of WRONG[id](WORDS[lang])) {
    n++;
    const code = change(solution);
    if (code === solution) { check(`${lang}: ${id}: wrong answer ${n} differs from the solution`, false); continue; }
    const { pass, said, out } = await answer(code);
    const k = says.indexOf(said);
    reached.add(k);
    check(`${lang}: ${id}: wrong answer ${n} is answered by entry ${entry}`, !pass && k === entry, pass ? 'it passes' : `entry ${k}: ${said || out}`);
  }
  check(`${lang}: ${id}: every entry is reached`, says.every((_, k) => reached.has(k)), [...reached].join(' '));
  const last = await answer(solution);
  check(`${lang}: ${id}: the solution passes after all of them`, last.pass, last.said || last.out);
  await page.close();
};

// one page at a time per language: each boots Rails, which is one core's work
await Promise.all(['en', 'de'].map(async (lang) => {
  for (const id of Object.keys(WRONG)) {
    if (chosen(id, lang)) await run(id, lang);
  }
}));

await browser.close();
console.log(failures === 0 ? 'ALL RAILS FEEDBACK CHECKS OK' : `${failures} failures`);
process.exit(failures === 0 ? 0 : 1);
