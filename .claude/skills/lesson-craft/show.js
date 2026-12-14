#!/usr/bin/env node
// Reads html/lessons.js (7 MB: never open it whole) and prints what a lesson
// author needs. Read-only. Run from anywhere:
//
//   node .claude/skills/lesson-craft/show.js                  the course: number, id, section
//   node .claude/skills/lesson-craft/show.js variablen        lesson `variablen` in English
//   node .claude/skills/lesson-craft/show.js variablen de     ... in German (de en ja fr it)
//   node .claude/skills/lesson-craft/show.js variablen all 9  cell 9 in every language, side by side
//   node .claude/skills/lesson-craft/show.js --stats hallo rechnen variablen
//                                                             size per lesson and language
//   node .claude/skills/lesson-craft/show.js --words          wording the skill asks to avoid
const path = require("path");
global.window = {};
require(path.join(__dirname, "..", "..", "..", "html", "lessons.js"));
const data = JSON.parse(window.LESSONS_JSON);
const langs = Object.keys(data.ui);
const args = process.argv.slice(2);

const text = (html) => html.replace(/<code>.*?<\/code>/gs, " x ").replace(/<[^>]+>/g, " ")
  .replace(/&\w+;/g, "x").trim();
const find = (id) => {
  const at = data.lessons.findIndex((l) => l.id === id);
  if (at < 0) { console.error(`no lesson "${id}" - run without arguments for the ids`); process.exit(1); }
  return [data.lessons[at], at + 1];
};
const printCell = (cell, n) => {
  const flags = [cell.bonus && "bonus", cell.raises && `raises ${cell.raises}`].filter(Boolean).join(" ");
  console.log(`--- ${n} ${cell.t}${flags ? " " + flags : ""}`);
  if (cell.html) console.log(cell.html);
  if (cell.code !== undefined) console.log(cell.code);
  (cell.hints || []).forEach((h, k) => console.log(`  [hints ${k}] ${h}`));
  for (const key of ["hint", "solution", "check"]) {
    if (cell[key]) console.log(`  [${key}] ${cell[key]}`);
  }
};

if (args.length === 0) {
  data.lessons.forEach((l, i) => console.log(`${i + 1}\t${l.id}${l.section ? "\t[" + l.section.en + "]" : ""}`));
} else if (args[0] === "--stats") {
  // prose: words of all prose cells, the docs box and the tasks left out
  // (Japanese: characters); longest block: the longest prose cell, same
  // unit; bold terms: <strong> in that prose
  for (const id of args.slice(1)) {
    const [lesson, nr] = find(id);
    console.log(`${nr} ${id}`);
    for (const lang of langs) {
      const cells = lesson[lang].cells;
      const prose = cells.filter((c) => c.t === "h").map((c) => text(c.html.replace(/<div class='(docs|task)[^']*'>.*?<\/div>/gs, "")));
      const count = (s) => (lang === "ja" ? s.replace(/\s/g, "").length : s.split(/\s+/).filter(Boolean).length);
      const demos = cells.filter((c) => c.t === "c");
      const terms = cells.filter((c) => c.t === "h")
        .reduce((n, c) => n + (c.html.replace(/<div class='(docs|task)[^']*'>.*?<\/div>/gs, "").match(/<strong>/g) || []).length, 0);
      console.log(`  ${lang}  cells ${cells.length}  demos ${demos.length}  longest demo ${Math.max(0, ...demos.map((c) => c.code.trimEnd().split("\n").length))} lines` +
        `  prose ${prose.reduce((n, s) => n + count(s), 0)} ${lang === "ja" ? "chars" : "words"}  longest block ${Math.max(0, ...prose.map(count))}  bold terms ${terms}`);
    }
  }
} else if (args[0] === "--words") {
  // minimising words, per language; a hit is a place to look at, not an error
  const avoid = {
    en: /\b(simply|just|obviously|of course|easy|easily|trivial|as you know)\b/gi,
    de: /\b(einfach|natürlich|offensichtlich|bekanntlich|trivial|kinderleicht|simpel)\b/gi,
    fr: /\b(simplement|évidemment|bien sûr|facile|facilement|trivial)\b/gi,
    it: /\b(semplicemente|ovviamente|naturalmente|facile|facilmente|banale)\b/gi,
    ja: /(簡単|単に|当然|もちろん|明らか)/g,
  };
  const only = args.slice(1);
  for (const lesson of data.lessons) {
    if (only.length && !only.includes(lesson.id)) continue;
    for (const lang of langs) {
      if (!avoid[lang]) continue;
      lesson[lang].cells.forEach((cell, n) => {
        for (const field of [cell.html, cell.hint, ...(cell.hints || [])]) {
          if (!field) continue;
          const plain = text(field);
          for (const m of plain.matchAll(avoid[lang])) {
            console.log(`${lesson.id}[${lang}] cell ${n}: …${plain.slice(Math.max(0, m.index - 40), m.index + m[0].length + 30).replace(/\s+/g, " ")}…`);
          }
        }
      });
    }
  }
} else {
  const [lesson, nr] = find(args[0]);
  const lang = args[1] || "en";
  const which = lang === "all" ? langs : [lang];
  for (const g of which) {
    if (!lesson[g]) { console.error(`no language "${g}" (${langs.join(" ")})`); process.exit(1); }
    console.log(`# ${nr} ${lesson.id} [${g}] ${lesson[g].title}` +
      (lang === "all" ? "" : `   (${Object.keys(lesson).filter((k) => !langs.includes(k) && k !== "id").join(", ") || "no flags"})`));
    lesson[g].cells.forEach((cell, n) => { if (args[2] === undefined || String(n) === args[2]) printCell(cell, n); });
  }
}
