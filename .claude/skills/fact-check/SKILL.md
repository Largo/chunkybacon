---
name: fact-check
description: Fact-check a Let's Ruby (chunkybacon) lesson, a page text, or one of the project's skills — extract every checkable claim, verify it against primary sources or a reproducible measurement, record verdicts in docs/facts/<id>.md, and propose fixes in all five languages. Use when asked "was behaupten wir über X?", "fact-check lesson X", "stimmt das?", before releasing a lesson with numbers or comparisons, or to audit a SKILL.md / CLAUDE.md for stale or unsupported statements.
---

# Fact-check

Applies the rules of the `fair-claims` skill. Read it first.

## 1. Collect the claims

Lessons live in `html/lessons.js`. Dump one lesson's German text (the
other languages must say the same — spot-check them, and every number).
Task cells carry text of their own (`hint`, `hints`, `bonus`) that
learners read too, and a cell can show more files in tabs (`tabs`: inline
`code`, or a `src` file under `html/`), so the dump prints those as well.
Only real tags are stripped from HTML (`<code>`, `</p>`), not a `<` in a
comparison; code is printed unchanged:

```sh
node -e '
const fs=require("fs");global.window={};eval(fs.readFileSync("html/lessons.js","utf8"));
const l=JSON.parse(window.LESSONS_JSON).lessons.find(x=>x.id===process.argv[1]);
const txt=s=>String(s).replace(/<\/?[a-zA-Z][^<>]*>/g," ").replace(/\s+/g," ");
l.de.cells.forEach((c,i)=>{console.log(`--- ${i} ${c.t}\n`+(c.html?txt(c.html):c.code||""));
  for(const k of ["hint","hints","bonus"]) if(c[k]) console.log(`  [${k}] `+[].concat(c[k]).map(txt).join(" | "));
  for(const t of c.tabs||[]) console.log(`  [tab ${t.name}]\n`+(t.code??fs.readFileSync("html/"+t.src,"utf8")))})' <lesson-id>
```

Also grep the subject across other lessons, `server/mcp.rb`, `README.md`,
`html/llms.txt`, `docs/HANDOVER.md` — the same claim often appears twice.

For a skill or CLAUDE.md: every path, command, flag, version, URL and
"X works / X is broken" statement is a claim.

A claim is anything a reader could check: a version, "since", a date, a
name, a number, a speed, a ranking, "faster/slower/more memory", "works
on", a quote, a cause ("because the GC stops all threads").

## 2. Classify and verify each claim

| Kind | Verify with |
|------|-------------|
| Feature / version / "since" | upstream CHANGELOG at the tag the lesson names (`gh api "repos/<o>/<r>/contents/CHANGELOG.md?ref=<tag>" -H "Accept: application/vnd.github.raw"`; without `ref` you get the default branch), release list (`gh release list -R <o>/<r>`) |
| Platform / install | upstream README, docs at the same version |
| Number from a person | the gist/tweet/slides themselves — read the exact words and caveats (`gh api gists/<id>`) |
| Our own number | re-run the script in `tools/bench/` (or write one there); record versions, CPU, date |
| Comparison | check every fairness rule in `fair-claims`: YJIT on? warm-up? same machine? edition named? |
| History | primary (project site, thesis, announcement) or, for context only, Wikipedia |
| Event / talk | the conference schedule, rubyevents.org, slides/video; else note "only our photo" |

Use `WebSearch` only to find the source; then read the source. Never
mark a claim as checked from a search-result summary.

Verdicts: **✅ belegt** (source/measurement agrees) · **⚠️ ungenau**
(true core, wrong detail, missing caveat, unfair setup) · **❌ falsch** ·
**❓ unbelegt** (no public source found — hold or remove).

## 3. Write the ledger

`docs/facts/<lesson-id>.md`, one row per claim:

```
| # | Claim (cell) | Verdict | Source / measurement | Fix |
```

Head it with the date checked, the versions involved and the machine for
measurements. Keep raw benchmark output below the table. Update rows in
place on a re-check; do not delete history silently — strike through
fixed claims with the PR that fixed them.

## 4. Fix

- Propose the corrected wording for every ⚠️/❌/❓ — in de, en, ja, fr,
  it — and ask before changing lesson text unless the user already asked
  for fixes.
- Edit `html/lessons.js` with a node script (byte-identical roundtrip:
  `head + "window.LESSONS_JSON = JSON.stringify(" + JSON.stringify(d,null,2) + ");\n"`),
  never by hand; then `ruby tools/lesson_slugs.rb --check`,
  `ruby test/lint_lessons.rb`, `ruby test/server_test.rb`.
- If a fix changes a number a test checks (e.g. `test/truffleruby_test.mjs`
  regexes), update the test in the same commit.

## 5. Report

Answer the user with the list of claims grouped by verdict, the source
link for each, and the fixes proposed. Say plainly what could not be
verified.
