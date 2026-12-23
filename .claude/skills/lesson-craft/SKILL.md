---
name: lesson-craft
description: Write a new Let's Ruby (chunkybacon) lesson or improve an existing one in html/lessons.js so that it teaches well — one idea per step, example before explanation, an exercise with graduated 💡 hints, prose that reads well in all five languages (de/en/ja/fr/it), and extra care for the beginner's first lessons (hallo to schleifen). Use when asked to add, rewrite, shorten, simplify or review a lesson, a task, a hint, a check or a starter; for "die Lektion ist zu schwer / zu lang / liest sich holprig", "make lesson X easier for beginners", "improve the first lessons", "write a lesson about Y"; and before finishing any edit to lesson prose, to run its checklist.
---

# Lesson craft

How a lesson of this course teaches, and how to change one without
breaking it. The format and its rules are in `docs/HANDOVER.md` §3 (cells,
languages), §3a (cheat sheet, docs boxes), §6p (▶ runs the cells above),
§6v (💡) and §8 (tests); this skill is the teaching half and the workflow.
Facts, numbers, versions and comparisons in a lesson follow the
`fair-claims` skill; check them with `fact-check`. Not repeated here.
Why the teaching rules are what they are, with the evidence and its
limits, is in `docs/PEDAGOGY.md` (principle numbers below, "P4", point
there). A rule changed here is changed there too.

Two files beside this one: `show.js` (prints lessons, sizes and words to
avoid; never Read `html/lessons.js` whole, it is 7 MB) and `prose.md`
(writing rules with before/after examples, and the five languages).

## 1. What a lesson is

`node .claude/skills/lesson-craft/show.js schleifen` shows the pattern
every Basics lesson follows:

- `h` prose and `c` runnable demo cells in turn; the first `h` starts with
  the lesson's `<h2>`.
- the last `h` before the exercise holds one `<div class='docs'>` ("Look
  it up", official docs) and one `<div class='task'>`.
- one `x` cell, the exercise: `code` (the starter), `check`, `hints` (one
  nudge), `hint`, `solution`.
- usually a `<div class='task bonus'>` and a second `x` with
  `"bonus": true`: harder, optional; the lesson's tick does not need it.

All cells of a lesson share one binding: a demo may use what the cells
above made, and ▶ runs those first (§6p). `{{nr:id}}` stands where another
lesson's number goes ("lesson {{nr:fehler}}"); never write a number, and
none in a title. `"raises": "NameError"` marks a demo that fails on purpose.

Five languages, one structure: the same cells in the same order. `de` has
its own code (German names). **`ja`, `fr` and `it` run the English code**:
the same code with translated comments, `check` byte-identical to `en`,
solutions equal to `en`'s. A change to a lesson is a change to five.

## 2. Teaching rules

Each rule says what to do in a cell.

1. **One new idea per step.** A step is a prose cell and the demo below
   it. Count what is new: a word, a symbol, a method, a rule. More than
   one: split the step or move the extra to a later lesson. A list of six
   operators is six ideas. Count constructs, not bold terms (`wenn` has
   one bold term and a dozen new symbols); a task should need about four
   new items, and what neither the task nor the next lesson needs moves
   out (P1).
2. **The example first.** The learner runs a cell, sees a result, then
   reads what happened. Prose above a demo sets it up in a sentence ("Run
   the cell:"); the explanation stands *below* it.
3. **Concrete before abstract.** `3.7.round`, then "what stands after the
   dot is a method". A term names something the learner already watched.
4. **Predict, then run.** Once per lesson at least, and wherever a result
   surprises (`7 / 2`), ask before the cell: "What do you expect?" The
   prose below answers. No spoiler above the cell or in its comments.
   Where a known misconception has an answer of its own, offer the
   choices ("7, or 12?") (P5, P7).
5. **Worked example → changed example → own exercise.** After a demo ask
   for one change to it ("Set `hunger` to 3 and run it again"). The task
   asks for the same move on other names, the bonus for a combination.
   Starters fade too (P4): in lessons 1 to 6 the starter holds everything
   but the lines that practise the new idea (a commented scaffold,
   `# name = ...`, or a complete program with a gap); later one comment.
   Writing from an empty cell is the bonus's step, not the main task's.
6. **Keep the load small.** A demo shows one thing in few lines (§4's
   budgets; the linter warns above 100 columns). A prose cell is one short
   paragraph, two at most. Every symbol in a demo is known or explained
   directly below it. What comes later gets a `{{nr:id}}` pointer and no
   explanation here, or is left out.
7. **Reuse earlier lessons.** Demos use what lessons before them taught,
   without comment; once per lesson name the link ("you've been calling
   methods since lesson {{nr:hallo}}"). Tasks and bonuses mix one earlier
   skill in (`schleifen`'s bonus needs `%` from `rechnen` and `elsif` from
   `wenn`). Nothing needs a lesson that comes after it. From lesson 2 on,
   the first prose cell may ask one thing from memory about the lesson
   before, to try in the first demo cell (P10).
8. **A result in the first minute.** The first demo follows the first
   paragraph and shows something. History and overviews come after the
   learner has run something, if at all.
9. **Errors are information.** When a demo fails on purpose, read the
   message with the learner: kind, description, line. Never blame ("Ruby
   says …", not "you forgot …"); a trap "trips up almost everyone once".
   Invite experiments: nothing can break. Each of the first lessons has
   one error made on purpose ("take the closing quote away and run it"); try it in
   the browser first and read what the friendly message says (P13).
10. **The course's voice, lightly - and fit for an office.** The two foxes
    from why's guide say "Chunky Bacon!"; examples are bacon strips, foxes,
    pizza for four, a menu board, a greeting by name. Nothing shouts: no
    method or module named for shouting or loudness, no "make it loud" -
    capitals are for a menu board, a badge or a headline. One
    playful touch per lesson, never at the cost of a clear sentence. The
    foxes have no names (HANDOVER §10b).
11. **Leave nobody out.** No "simply", "just", "easy", "obviously". No
    maths beyond the four operations without showing it ("17 divided by 5
    is 3, remainder 2"). No example that needs one country's school,
    sport, holidays or humour; names from many places. Meaning never rests
    on colour or an emoji alone; an image gets `alt:`.
12. **Say what Ruby does, and meet the known misconceptions** (P6, P7).
    One sentence where a rule first matters: lines run top to bottom; the
    right side of `=` is worked out first; a name has one value at a time,
    the old one is gone; a copy does not follow the original; a `while`
    finishes its round. Show each with a predict-then-run demo, and point
    to ⏯ Step through where a variable first changes (a `"stepper"`
    lesson has it). A demo over about four lines may label its parts with
    comments in general words ("# start value", "# repeat"); the evidence
    for such labels is mixed (P9).

13. **Let them turn it.** Where one value decides what a demo shows, give the
    cell a knob (`"knobs"`, HANDOVER §6b2) and ask a question the knob
    answers: "Where does the sentence flip?" A `"playground"` runs by itself
    when it comes into view, so ask only what its first picture does not
    show, and answer it in the prose cell below. The line behind a knob
    has no comment that names its value.

## 3. The exercise, its check and its hints

- **One goal**, stated as a result the learner can see: what the cell
  shows or which variable holds what, the exact text in `<code>`. It
  practises the lesson's main idea, and all it needs ran in a demo above.
  One way to reach it in the first lessons: do not offer two in the task.
- **Names differ from the demos'** (demo `greeting`, task `square`): the
  cells share a binding, so a demo must not satisfy the check. The bonus
  must not need the main exercise's solution.
- **The starter fails the check** and reads as an invitation: a comment
  or commented scaffold, plus the data the task gives (`zahl = 7`).
- **The check accepts every reasonable solution.** Its locals are
  `output`, `result`, `code` (more in HANDOVER §3). Accept the printed
  *or* the returned value (`output.include?("…") || result == "…"`);
  never require `puts`. Test the result, not the wording; use
  `code.include?` only for the task's one point ("with a loop") and then
  allow every construct that makes it (`times`, `each`, `while`, `upto`,
  `for`). A helper is a lambda parameter, never a local: a check's locals
  stay in the learner's binding.
- **Write down the likely wrong attempts** before the hints (P14): the
  untouched starter, the known trap (`3 * 17 / 4`), the right output made
  another way than the check asks (`+` where it wants `#{}`). Try each in
  the browser. The untouched starter needs no entry: the shell answers a
  run of it by itself, before `feedback` is asked ("nothing of yours
  yet" - or, for a starter with code in it, "still as it was"), and no
  hint is used up - see only that the starter fails the check and that
  those words fit it. Each of the others gets an entry in the exercise's
  `feedback` (HANDOVER
  §3, §6v): `{ "if": a Ruby condition over output, result, code, "say":
  text }`, the first that holds is said in place of a hint and uses none
  up. `%{shown}` quotes what the cell showed. Conditions are the same in
  en, ja, fr and it; test on `code` where a variable of an earlier attempt
  could mislead (the cells share a binding). Every entry needs a wrong
  answer in `FEEDBACK_WRONG` (test/check_harness.rb), written `[code, k]`
  to name the entry that must answer it. The task still names what the
  check insists on. A check that fails a right-looking output without the
  learner being told why is a bug.
- **Hints go nudge → hint → solution** (§6v), one per 💡 click or failed
  check:
  - `hints[0]`, the nudge: where to start and with which tool, in words.
    It names a method or points at a demo; it has no line to paste.
    "Numbers can count for you: call `times` on 5 and put a single `puts`
    inside the block."
  - `hint`: the shape of the answer; for a known trap, what went wrong
    ("`3 * 17 / 4` gives `12` – the remainder is dropped").
  - `solution`: the plainest accepted one, in the style the lesson
    taught; byte-equal to an entry of `SOLUTIONS[id]` in
    `test/check_harness.rb` (`"id#bonus"` for a bonus).

  Every language has the same number of hints with the same `<code>`
  spans (the linter compares). A hint is kind and never says "wrong".

## 4. The first lessons (`hallo` to `schleifen`)

The reader of lesson 1 has never programmed. They can type, read their own
language, add and multiply. They do not know what running a program means,
what a cell or "output" is, any English keyword, why quotes matter, what
an error message is for, or that mistakes are normal here. In their first
ten minutes they decide whether programming is for them.

- **Before the first scroll** (lesson `hallo`, a laptop screen): the
  heading, at most three sentences, the first runnable cell and its ▶.
  The sentences say what to press and that nothing can break. Who made
  Ruby, and why, waits until after the first result.
- **The first minute**: run a cell, see `=> 2`, change a number, run it
  again. Then a cell prints words. Success comes before the first term.
- **Terms arrive after the learner has seen the thing**, one at a time,
  bold once, with a plain gloss. *cell*, *run*: lesson 1, first paragraph
  (they are on the screen). *value*: after `=>` has appeared. *string*:
  after `puts "…"` has run ("the text between the quotes"). *nil*: only
  where its absence would puzzle (no `=>` after `puts`), in one clause,
  "nothing", no theory. *comment*, whole and decimal numbers (`Integer`,
  `Float`): `rechnen`. *variable*: `variablen`. *method*: where the first
  dot call runs. *object*, *class*, *block parameter*: not before the
  lesson whose task needs the word.
- **Budgets** for `en` (`de`/`fr`/`it` up to 15 % more; `ja` about 2.5
  characters per word); `show.js --stats <id>` measures them:

  | | lesson 1 | lessons 2–6 | later Basics |
  |---|---|---|---|
  | prose in all (docs box and tasks aside) | 250 words | 300 | 400 |
  | longest prose cell | 60 words | 70 | 90 |
  | longest demo cell | 3 lines | 8 | 12 |
  | new bold terms | 4 | 5 | 6 |
  | main task, lines to write | 1 | ≤ 4 | ≤ 8 |
  | new constructs (count by hand) | 4 | 5 | 6 |

  Some first lessons are over these (2026-12-17: `schleifen` has 338
  English words and four constructs in one demo, cell 7; `strings` shows
  six methods in cell 9; `wenn` still introduces more than ten constructs
  after its cut). Shrink when you touch one, and add nothing without
  taking something out: move it to the lesson that uses it, to the bonus,
  or delete it.
- **No forward load**: at most one `{{nr:id}}` pointer per prose cell,
  none in a lesson's first cell.
- **One way first.** A second way (`+=`, `{ }` for `do … end`, `unless`)
  comes after the first was used in a cell; never three shorthands at once.
- **The interface is new too**: ▶ and Shift+Enter in lesson 1, ⚡ Live and
  the 📋 cheat sheet after the first success, ⏯ where a loop first runs.
  One interface element per prose cell.
- **The first tasks**: one line, shaped like a demo two cells up, with a
  nudge that says where to type. Lesson 1's check accepts `puts "…"` and
  the bare string.
- Tests pin lesson 1's title, cell 7 and solution text
  (`grep -n "hallo\|Hallo, Welt" test/browser_test.mjs`): run the browser
  test after changing them.

## 5. Prose

Read `prose.md` before writing or rewriting prose. In one breath: talk to
the learner (de du, fr vous, it tu, ja です・ます with casual hints); short
sentences, active voice; say what the code does, then name it; one term
per concept, bold once; no filler, no minimisers; each language written
natively from the idea, not word by word from the English.

## 6. Workflow

**Improve a lesson**

1. Read it in `en` and `de` and measure it (`show.js <id>`, `<id> de`,
   `--stats <id>`, `--words <id>`). Read the lesson before it: what may
   this one assume?
2. Go through §2 cell by cell and §3 for the exercise; note each breach
   with its cell number. Decide what moves out before what comes in.
3. Edit **all five languages in one pass**, cell by cell (`show.js <id>
   all <cell>`): targeted Edit replacements in `html/lessons.js` (its
   strings are JSON: `\"`, `\n`; HTML attributes in single quotes).
4. Adding, removing or moving a cell shifts every code cell below it
   (HANDOVER §3). A learner's saved code is filed under the cell's index
   and its starter's fingerprint, and it follows a moved cell when that
   fingerprint matches exactly one code cell of the lesson
   (`Store.migrate_moved_cells`, html/shell/store.rb). It is set aside -
   the cell opens with its starter again - when the starter's text
   changed, or when two cells of the lesson have the same starter and the
   match is ambiguous. `Store::LEGACY_MOVES` maps only keys from before
   fingerprints (`node tools/legacy_cell_moves.js` reprints it). So
   leave a starter alone for cosmetic fixes, keep starters within a
   lesson distinct, and prefer rewording inside existing cells.
   Structure is changed by a script, not by hand:

   ```js
   // from the repository root; keep the script itself out of the repo
   const fs = require("fs"); global.window = {}; require("./html/lessons.js");
   const src = fs.readFileSync("html/lessons.js", "utf8");
   const head = src.slice(0, src.indexOf("window.LESSONS_JSON"));  // the comments
   const data = JSON.parse(window.LESSONS_JSON);
   // ... change data.lessons: the same cell in every language ...
   fs.writeFileSync("html/lessons.js",
     head + "window.LESSONS_JSON = JSON.stringify(" + JSON.stringify(data, null, 2) + ");\n");
   ```

   Unchanged data round-trips byte-identically: `git diff` shows your
   change alone.
5. Task, starter, check or solution changed: update `SOLUTIONS["<id>"]`
   (`"<id>#bonus"`) in `test/check_harness.rb` for `de` and `en` with
   every solution the check should accept (with and without `puts`, other
   constructs). `ja`/`fr`/`it` are checked with `en`'s.
6. What a cheat-sheet row says changed: edit `cheatsheet` in `lessons.js`
   (sections with `lessons: [ids]`, rows `{c, de, en, ja, fr, it}`; §3a).
7. Run §7, then the checklist in §8.

**Add a lesson**

1. Before any prose, write down: the one thing the learner can do
   afterwards; the lessons it assumes; the task; the demos that lead to
   the task, one idea each. A task that needs something no demo shows
   means the plan is not done.
2. Pick a stable `id` (it is the German URL) and the place in `lessons`
   (a lesson's number is its place); a `section` only for the start of a
   real course (§3).
3. Write `en` and `de`, then `ja`, `fr`, `it` (§5): docs box and task in
   the last prose cell, hints and solution on the exercise. Name classes
   anew (a class lives as long as the page, §3).
4. Insert it with a script as above; `ruby tools/lesson_slugs.rb` then
   gives it its permalink words (a slug once given never changes).
5. Add the `SOLUTIONS` entries and the lesson's id (or rows) in a
   cheat-sheet section; a plain-Ruby Basics lesson may take
   `"stepper": true` (§3; then `ruby step_recorder_test.rb`).
6. Factual claims: `fair-claims`, and a ledger in `docs/facts/<id>.md`
   via `fact-check`. Then §7 and §8.

## 7. Commands

```sh
cd test
ruby lint_lessons.rb                    # ~10 s; must end with "0 errors"
ruby lint_lessons.rb --only=structure,parity,refs,ja,ruby   # while editing
HARNESS_ONLY=hallo,rechnen ruby check_harness.rb   # those lessons: starter fails, solutions pass, five languages
ruby check_harness.rb                   # all lessons, before you finish
ruby ../tools/lesson_slugs.rb --check   # a new lesson has its slugs
LC_ALL=C.UTF-8 ruby shell/run.rb        # the shell's tests read early lessons' titles and cells
ruby step_recorder_test.rb              # after touching a "stepper" lesson's code cells
```

`check_harness.rb` rebuilds `test/lessons.json` when `lessons.js` is
newer. A new linter warning is yours to fix; an accepted one goes into
`test/lint_allow.txt` with its reason. After changing a title, a
slug, a section or the order, run `ruby tools/build_lesson_index.rb`: it
writes `html/lesson-index.js`, the start page's table of contents
(`server_test.rb` fails while that file is stale).

In a browser (Playwright, HANDOVER §8), with the dev server running
(`PORT=8011 ruby tools/dev_server.rb` from the repository root):

```sh
BASE=http://127.0.0.1:8011/ node browser_test.mjs   # ~5 min: lesson 1's exercise, 💡 hints, the cheat sheet
```

Then look at the lesson in each language you changed:
`http://127.0.0.1:8011/learn?lang=en#<id>`. Run every cell top to bottom,
the starter, each 💡 step, the solution. For lesson 1 check what is
visible before scrolling at 1280×800 and at a phone's width (390 px).

## 8. Checklist before you finish

- [ ] One idea per step; no unexplained symbol in a demo; each demo runs
      before its explanation; the first sits under the first paragraph.
- [ ] One prediction question and one "now change it"; earlier lessons
      reused, later ones not needed; pointers are `{{nr:id}}`.
- [ ] New constructs counted; the ones the task and the next lesson do
      not need are out. The likely wrong attempts were tried in the
      browser, and none fails without the learner learning why.
- [ ] The task has one goal, needs only what the demos showed, and uses
      names no demo defines. The starter fails; every reasonable solution
      passes and is in `SOLUTIONS`.
- [ ] The nudge has no line to paste; hint and solution follow.
- [ ] `show.js --stats <id>` within §4's budgets or smaller than before;
      each `show.js --words <id>` hit looked at.
- [ ] Prose read aloud once per language: learner addressed directly,
      short active sentences, no filler, nothing that blames or assumes
      school maths, a country or a culture; each term bold once, the same
      word ever after.
- [ ] Five languages, the same cells in the same order; de du and `ss`,
      fr vous, it tu, ja です・ます with casual hints; ja/fr/it code equals
      en's but for the comments.
- [ ] `ruby lint_lessons.rb`: 0 errors, no new warning.
      `HARNESS_ONLY=<ids> ruby check_harness.rb`: ALL CHECKS OK five times.
- [ ] Seen in the browser; the browser test run, or said plainly that it
      was not.
- [ ] Facts and numbers: `fair-claims` applied, ledger updated.
