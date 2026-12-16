# Open work

What is unfinished, what state it is in, and where the context for it lives.
`docs/HANDOVER.md` explains how everything works; this file lists what is in
flight. Keep it short and current: tick items off, delete finished sections.

Last updated 2026-12-16.

## Where the context is defined

| What | Where |
|---|---|
| What the site is, its features | `README.md` |
| How it works, where the traps are | `docs/HANDOVER.md` - §2 layout, §3 lessons (format, numbers by place, the Japanese rules), §4 gems and the pure stand-ins, §6a workshop and storage, §6b live runs, §6c offline mode, §6d Python (and matplotlib), §6e Rumale, §6f SQLite and Sequel (databases in files too), §6g TTY and terminal colours, §6h Processing, §6i Faker, §6j ERB and Herb, §6l ruby2d, §6r the Pico bench, §6v Rails and Active Record, §8 tests, §11 older open ends |
| The page shell on PicoRuby, its portability rules | `docs/PICORUBY_SHELL.md`, `test/shell/portability_test.rb` |
| Every bundled component and its licence | `THIRD_PARTY_NOTICES.md` |
| All lesson text, code, checks and UI strings | `html/lessons.js` - the source of truth |
| Lesson generators (scratch, **not in git**) | the Pico lessons: `tmp/pico-lessons/gen_group{1,2,3}.rb` write `tmp/pico-lessons/pico-*.json`, `tmp/insert_pico.js` and `tmp/insert_solutions.rb` put them and their SOLUTIONS in (re-runnable); `tmp/*_lesson.rb` (pycall_lesson_v2, sympy, numpy, matplotlib, sklearn, sequel) write `tmp/<id>_lesson.json`; `tmp/insert_lesson.js` inserts (`tmp/insert_lesson_into.js`: the same for a worktree's `LESSONS_JS`; `tmp/matplotlib_lesson_edits.js`: the edits around the matplotlib lesson), `tmp/replace_lesson.js` swaps one lesson. Since lessons are numbered by their place (HANDOVER §3), inserting renumbers nothing; a generator that still writes numbered titles or "Lektion 23" needs `ruby tools/lesson_numbers_to_ids.rb` afterwards. A hand edit to `lessons.js` is lost if a generator runs again - edit the generator too, or only `lessons.js` |
| Local Playwright helper (scratch, **not in git**) | `tmp/playwright_redirect.mjs` + `tmp/playwright_resolve_hook.mjs` (see "Working on this machine") |
| Experiments (prototypes, not on the site) | `experiments/NN-<idea>/NOTES.md` - what was tried, measurements, integration steps |
| Hosting details | `docs/HOSTING.local.md` - local only, excluded from git |

## State of the repository

- Lesson `spinel`, Spinel (HANDOVER §6n), is the first part of the site that is
  built on deploy rather than committed. The hosts' deploy hooks (outside
  this repository, `docs/HOSTING.local.md`) run `sh tools/after_deploy.sh`
  after moving the checkout - on the main host since 2026-10-06; the small
  mirror must never build it (the build needs ~4 GB) and gets the result
  copied over instead. Until a build has run once, lesson `spinel` says
  Spinel could not be loaded. The first build takes a few minutes; it keeps
  about 175 MB in `.cache/spinel/` and about 115 MB per build in
  `html/assets/spinel/` (the current one and the one before).
- The Pico lessons `pico-blink` to `pico-deploy` (branch `picoruby-hardware`,
  merged into `main` 2026-10-17) with the simulator, the bench, tabs and
  the BLE laptop cell (HANDOVER §6r). Still open there:
  - the bench exists only after a board cell's first ▶, so a slider or
    picture cannot be set before the first run (a bench mounted at page
    load under the first board cell would fix it);
  - nothing has been tried on a real Pico 2 W (drivers, timing, the PicoGo
    on a Pico 2) - say "tested in the simulator" until someone has;
  - an e-paper and the LED/button in one cell: their wires cross (no
    lesson does it yet);
  - the design's nice-to-haves (LCD, WS2812, IRQ, a webcam for the camera,
    a board switch, Web Serial to a real Pico): `tmp/pico-research/DESIGN.md` §7.
- The Rails lessons `rails` to `rails-associations` (2026-10-25,
  HANDOVER §6v): Rails 8.1 boots in the page from the gem cache - routes
  file, controller, views, the mini browser's new log pane - Active Record
  runs on the sqlite3 stand-in (§6f), then `resources`, forms, all seven
  REST actions (the mini browser submits forms, keeps cookies, follows
  redirects, §6) and associations. Since then lesson `rails-through` (has_many :through,
  `dependent: :destroy`, layouts). Open there: the companion gem
  has no `mock_post` (checks only use it); the Japanese runs of
  `test/rails_test.mjs` cover two of the seven lessons.
- `main` deploys again: since 2026-10-06 the host polls GitHub every two
  minutes and resets its checkout to `origin/main` (it refuses while the
  checkout is dirty - commit or stash before leaving it). `main` holds the
  basics as reworked 2026-10-16 (iterators, error messages, inheritance,
  docs; time and objects in the timelog track), the SciRuby lessons `daru`
  to `networkx` (2026-10-08) after `ruby2d`, the other Rubies (`rubies`,
  `picoruby`, `ironruby`, `jruby`, `ruboto`) and Spinel (`spinel`).
- Merged 2026-10-05: PR #2 Sequel (HANDOVER §6f), PR #3 TTY, Processing,
  Faker, ERB + Herb (§6g-§6j), the experiments' early fixes #15-#17, PR #19
  matplotlib (§6d), and the experiments #5-#13 as `experiments/NN-<idea>/`.
- The experiments are on the page since the integration PR (2026-10-06),
  one commit each; their `NOTES.md` start with an "Integrated" paragraph
  (what went where, what was left out), the rest of each is the record of
  the prototype:
  - 07 the lesson linter: `test/lint_lessons.rb` (CI runs it: `.github/workflows/test.yml`).
  - 10 accessibility: results read out (`#runStatus`), focus kept after a
    run and a lesson change, skip link, modal phone drawer, contrast,
    names for widgets and run buttons.
  - 04 friendly errors: a failing cell explains itself in de/en/ja
    (`html/friendly_errors*.rb`, loaded on the first error).
  - 03 `show_objects` (`html/object_graph.rb`), demo cells in lessons `arrays`,
    `hashes` and `klassen`; saved cell code is keyed by the cell's starter since then,
    with a migration of the old keys (HANDOVER §6a).
  - 06 turtle graphics, lesson `turtle` (`html/turtle.rb`).
  - 05 `show_audio` and "Ruby macht Musik", lesson `musik`; lessons can turn
    live runs off (`"live": false`, §6b).
  - 08 `show_game` and "Chunkys Snake", lesson `snake` (`html/game.rb`,
    `game.js`).
  - 02 the ⏯ step-through player on lessons `variablen` to `module` (`"stepper": true`,
    `html/step_recorder.rb`, `stepper.js`).
  - 09 one runnable cell for idogawa.com (`html/embed*`, README
    "Embedding a cell", HANDOVER §6k); the bridges (`/rubygems/`,
    `/proxy/ruby-lang/`) answer only the course's own pages: the Referer's
    host must be the host asked (nginx `map`, the same in
    `tools/dev_server.rb` and `server/app.rb`, HANDOVER §7). The nginx
    config was never run through `nginx -t` (no nginx on the dev machine)
    - check it on the host with the deploy.
- Other sessions work in git worktrees under `.claude/worktrees/`
  (2026-10-05: `improve-lessons`, `tty-processing-faker-erb-lessons` -
  behind `main`, its PR is merged - `ocran-lesson`, `rumale-lesson`,
  `pyodide-llm-rubyllm-988ed8`, `ideas`). Branches that insert lessons
  conflict with `main` in `html/lessons.js`, the count tests, README and
  HANDOVER: rebase onto `main`; a branch from before lessons were numbered
  by place (2026-10-16) first runs `ruby tools/lesson_numbers_to_ids.rb` on
  its own lessons.js, then its new lesson is one entry in the array.
  Then `ruby test/lint_lessons.rb`. (`git` also warns that it
  cannot delete `.git/worktrees/agent-a88082be1e674fa38`, a stale entry -
  harmless.)

- Lesson `ironruby` (HANDOVER §6s): upstream IronRuby items found on the
  way are listed at the end of §6s.

## Done 2026-10-25, and what it opens up

- **Hints in steps** (HANDOVER §6v): 💡 beside ▶ on every exercise - a
  nudge (`hints`), the detailed `hint`, then a verified `solution` that
  one click puts into the cell; a failed check reveals the next hint, an
  error points at 💡. All 84 exercises have a nudge and a solution in
  de/en/ja. Follow-ups worth doing:
  - a second, lighter nudge for the long exercises of the timelog track
    and the Pico lessons (`hints` is an array - the shell shows any number);
  - remember which hints a learner saw (today nothing is persisted: a
    reload starts over - fine for a notebook, but the progress file
    (§6a) could carry it);
  - the solution is one answer; where the check accepts several shapes
    (the dice exercise, `Array.new` vs `times.map`) a second solution
    could be offered as "another way" - `check_harness.rb` already holds
    two per lesson.
- **New Basics lessons**: `regex` (regular expressions, after
  `iteratoren`), `zufall` (chance and dice, after `arrays`), `formatieren`
  (ljust/format/heredocs/strip, after `regex`), `dateien` (File.write/read,
  lines, CSV by hand, after `doku`). Since 2026-11-02 also `sortieren`
  (sort, sort_by with an array key, max_by/min_by, `<=>`, bsearch; after
  `iteratoren`), `zeit` (Time, strftime, Date arithmetic, wday, date
  ranges, leap years; after `formatieren`) and `rekursion` (base case,
  factorial, nested arrays, Fibonacci with a memo hash, the Towers of
  Hanoi; after `fehler`), all with ⏯, a bonus, and links from the cheat
  sheet. Then `muster` (patterns from loops: staircases, a tree with
  `center`, a chessboard from two loops; after `schleifen`),
  `geheimschrift` (ord/chr, Caesar with `%` wrapping, ROT13 with `tr`,
  cracking by trying all keys; after `methoden`) and `knobeln` (sentence
  palindromes, anagrams, primes, Collatz; task perfect numbers, bonus
  Goldbach; after `rekursion`). And the two gaps that were left:
  `symbole` (nil, truthiness, `||`/`||=`, `&.`, symbols vs strings,
  `transform_keys`; after `iteratoren`) and `struct` (Struct with
  methods, Data and `with`; before `klassen`).
- **Twenty more Basics lessons** (2026-11-05), each with ⏯, a task, a
  bonus, hints, verified solutions and cheat sheet rows: `bereiche`
  (ranges, after `arrays`), `mengen` (Set, after `hashes`), `reduce` and
  `listen` (reduce/each_with_object; zip, each_slice, each_cons, partition,
  chunk_while; after `iteratoren`), `unicode` (bytes, code points, grapheme
  clusters, normalization; after `formatieren`), `bloecke` (yield,
  block_given?; after `methoden`), `gitter`, `zahlensysteme` and `brueche`
  (grids, binary/hex/bits, divmod/gcd/Rational; after `geheimschrift`),
  `ausnahmen` (rescue/ensure/retry; after `fehler`), `enumeratoren`
  (Enumerator, lazy; after `knobeln`), a run of algorithm lessons after
  `turtle` (`sortierverfahren`, `kombinatorik`, `backtracking`, `stapel`,
  `labyrinth`, `aehnlich`, `lebensspiel`, `markov`) and `operatoren`
  (operators, eql?/hash, Comparable; after `module`). `fehler` now points
  at `ausnahmen`, `geheimschrift` at `unicode`. Worth a look later:
  - `tl-blocks` and `tl-errors` (timelog track) open with what `bloecke`
    and `ausnahmen` now teach - they could start one step further;
  - `listen` and `sortieren` both show `max_by(2)`, `listen` and `brueche`
    both introduce multiple assignment (`a, b = ...`);
  - `sortierverfahren`'s last demo counts the comparisons of Ruby's own
    `sort` on shuffled cards, so its numbers change from run to run (the
    prose says "about");
  - ⏯ stops at 600 steps in the recursive demos of `aehnlich` and in
    `backtracking`'s solution counter - fine, but the slider ends mid-run;
  - the checks test values (several inputs where the task is a method);
    where the task is variables to fill (before `methoden`), a hard-coded
    answer with the method's name in a comment would still pass, as in the
    older Basics lessons.
- **Bonus exercises** (2026-10-26, HANDOVER §3 `bonus`): a second `x`
  cell with `"bonus": true` at the end of a lesson, checked and praised
  with its own 💡, not needed for the tick; `SOLUTIONS["<id>#bonus"]` in
  the harness, the linter allows it after the main exercise. The Basics
  lessons have one (`turtle` and `fehler` since 2026-11-02; not `hallo`,
  `irb`, `doku`); the side trips and the timelog track do not yet - a
  bonus per timelog lesson would make a second pass through the project.

## Smaller open ends found on the way

- browser_test's "a re-run stops the old game" (Snake) is flaky: it reads
  the old game's call count while the game still runs, so a timer tick
  before the re-run fails it (1 run in 2 on 2026-10-08; it passed on the
  next). Pause the game first, or compare after the re-run settles.

- Layout shifts, after 2026-12-16 (HANDOVER §7c): the course preloads its
  first fonts and the shell waits for them (at most 1.5 s), and the "Loading
  Ruby" line no longer changes the masthead's height - the English `hallo`
  at 390 px with fonts 1.5 s late 0.17 -> 0.0009, a wide window 0.012-0.023
  -> 0 (`test/phone_a11y_test.mjs`); a review the same day added the
  italic face to both and the one-line status where the masthead has no
  subtitle (521-670 px, 822-934 px with the index open). Left:
  - a font more than 1.5 s later than the shell still swaps in and can
    break a paragraph anew (about 1.3% of them with the Arial fallback; the
    `size-adjust` cannot do better, tried at 98.2 / 98.5 / 98.8%);
  - the fallback on Roboto for Android has numbers from the Roboto font
    files in Chromium on Linux, **not from a device**: try it on a real
    Android phone (does `local("Roboto Bold")` match there? what does the
    first paint look like?), and measure Android's monospace font for the
    code fallback, which has none;
  - no real phone was tried at all (iOS has Arial, so the first fallback
    should hold there);
  - the landing page's fonts are preloaded but not waited for.
- `tools/build_spinel.rb --check` (and the `--check` of `vendor_ironruby`,
  `vendor_jruby`, `vendor_jruby_swing`, `vendor_truffleruby`) fails in every
  fresh checkout: `html/assets/spinel/` is built on deploy and gitignored
  (HANDOVER §6n), so there is nothing to compare with - checked 2026-12-16
  in a clean worktree of `main`, which said the same. Not a stale pin. The
  spinel check now says `MISSING` for that case and `STALE` (with both
  stamps) only when a build is there and the pins or the tools moved on.
  To get it current locally: `ruby tools/build_spinel.rb` (network, a few
  minutes, about 4 GB of memory) - not done here.
- A re-run of a cell with `DB = Sequel.sqlite` reassigns a constant; the
  cell shows only its result (`=> [:eintraege]`), no warning (checked
  2026-10-05). The file step uses a local variable.
- A code cell that moves within its lesson (cells inserted before it) or
  gets a new starter opens with its starter: the learner's saved version
  stays in storage under the old index or fingerprint, unused (HANDOVER
  §6a, §3). It could follow its cell: when a lesson renders, a cell with
  nothing saved could take a key of the same lesson with its fingerprint
  whose own index now holds another cell.
- CI (`.github/workflows/test.yml`, since 2026-12-14) runs the checks that
  need no browser on every pull request and push to `main`: the linter,
  the `--check` of the generated files, the server's tests, the shell's,
  the Ruby unit tests (HANDOVER §8 has the list). Written and run command
  by command on Ruby 3.3 (in a fresh clone, with only the gems a new
  Ruby 3.3 has plus the two the workflow installs, prism 1.9.0 and
  webrick); **the workflow itself has not run on GitHub yet** - look at
  its first run (`bundler-cache` with the lock's Bundler 4, the action
  versions). Still open:
  - the linter's findings depend on the prism it runs on (6 warnings on
    prism 0.19, 11 on 1.9.0) and it does not say which it has; it could
    refuse a prism older than the one its tests expect;
  - no browser test runs in CI (looked at again 2026-12-16: the workflow
    has no Node packages and no browser). `jump_test`, `phone_a11y_test`,
    `progress_test` and `language_test` need only what is in git (ruby.wasm
    and PicoRuby are), so a job for them would take: a pinned Playwright
    (there is no `package.json`; `npm install --no-save playwright@<the
    version the tests were run with, 1.63.0 on 2026-12-16>` in the
    checkout's root, which `test/playwright.mjs` finds as the package
    `playwright`), `npx playwright install --with-deps chromium` (a 150 MB
    download per run unless `~/.cache/ms-playwright` is cached by version),
    `ruby tools/dev_server.rb &` with a wait for port 8011, then the four
    tests - 2.5 minutes here on 4 cores (jump 21 s, phone_a11y 66 s,
    progress 36 s, language 14 s), unknown on a GitHub runner. Not added:
    nobody has run them there, the two CLS checks and the waits of
    `phone_a11y_test` are timing-dependent (they hold requests back for
    1 s and read layout shifts), and `browser_test`'s Snake check is
    known to be flaky. A first step would be a `workflow_dispatch` job
    that is allowed to fail, to see how stable they are on a runner;
    `browser_test` (5 min) and the lessons on runtimes the deploy host
    builds stay out;
  - the harnesses (`check_harness.rb`, `gems_harness.rb`, `pico_harness.rb`,
    `friendly_errors_*.rb`) are not in it: not tried for CI yet;
  - CI is on Ruby 3.3, the host on 4.0 (`docker-compose.yml`): a second
    Ruby in the matrix once someone has run the list on it.
- Found by the experiments, in today's code (details in their `NOTES.md`):
  the live-run tracer makes code about 36x slower in ruby.wasm, so a cell
  looping over ~100k elements hits the 1 s limit (a lesson can now say
  `"live": false`, HANDOVER §6b - the music lesson does; a cheaper tracer,
  `experiments/05-ruby-music/NOTES.md` option 3, would help every cell);
  once any time-limit tracer has been on, plain runs stay
  about 40% slower for the rest of the visit (#11); every cell is evaluated
  as `chunky.rb`, so an error in a method from an earlier cell reports that
  cell's line numbers (#7, #5). The friendly error explanations (#4,
  `html/friendly_errors.rb`) work around it by checking that the line in
  the current cell looks right before quoting it; evaluating each cell as
  `chunky-<idx>.rb` would fix it for both (touches `error_line`,
  `AutoRun`'s paths, `EVAL_FILE`, the explanations' `file:`).
- Friendly errors, after integrating #4: the corpus was written alongside
  the rules, so replaying real failing cells (live-run rehearsals produce
  plenty) would show what they miss; the heuristics are line-based
  (multi-line expressions, heredocs, `%w[]` fall through to the generic
  syntax message); per-lesson hints (`tl-pattern`: name the missing
  `in` branch) and a "Chunky says" line from the headline are ideas in
  `experiments/04-friendly-errors/NOTES.md`.
- Accessibility, after integrating the audit (`experiments/10-accessibility`,
  "Integrated"): the letter (Rumale) is pointer-only - a typed-digits
  fallback would make it keyboard-usable; Run buttons still turn
  `disabled` while running (`aria-disabled` would keep the focus and read
  "running …", but needs the tests' `.disabled` checks changed); no real screen
  reader (NVDA, VoiceOver) has been tried. `keyboard.mjs` still reports
  four FAILs that are its own assumptions (Tab indenting, no Enter on the
  skip link, a live `.cell-out`, the first Tab opening the drawer) -
  worth updating if the audit is rerun.
- Turtle graphics (lesson `turtle`, `html/turtle.rb`): `forward 100` outside
  `turtle { }` is explained since 2026-10-25 (rule `turtle_outside`, the
  movement and pen commands on main; `color`, `hide`, `show` are left to
  the generic rule, other lessons call such names too). Defining the
  commands on main was rejected: it would shadow a learner's own `def
  right`. More exercises the check helpers
  already grade are listed in `experiments/06-turtle-graphics/NOTES.md`
  (a house without lifting the pen, a 7-point star, a spiral); `fill`
  and `write "text"` are not there yet.
- Music (lesson `musik`, `show_audio`): the `wavefile` gem the "on your
  machine" box names is in the gem cache since 2026-10-25 (so it installs
  offline too). The lesson has no exercise on `audios` yet (a check can
  read what was played without a file), and `music.rb`'s `C4*2` durations
  and sharps were left out.
- Games (lesson `snake`, `show_game`, `html/game.rb`/`game.js`): `:chunky` is
  the 🦊 emoji, and emoji look different on every system (headless
  Chromium draws 🥓 as a small red glyph) - a head-only Chunky sprite and
  a sprite sheet in `assets/` (`"img:url"` looks work already) would make
  the grid the same everywhere. Not tried: the workshop (same path, the
  guard watches `Workshop.paths`) and a real screen reader on the game
  (its name, description and live region are checked in browser_test).
  Two arrow keys within one round can still turn Chunky straight back
  (the classic Snake bug; a queue of turns would fix it). `on_click` has
  no lesson cell yet.
- ruby2d (lesson `ruby2d`, `html/ruby2d.rb` over the gem's own Ruby, HANDOVER
  §6l): the lesson's programs were never run with the real gem - its SDL3
  build needs SDL3_mixer, which Debian 13 does not package (`ruby2d setup`
  would build it; or a Mac). They run on the gem's own Ruby, so names and
  keyword arguments are the gem's, but a look at them in a real window is
  owed. Not here: `Image`/`Sprite`/`Tileset` (a PNG or JPEG the cell wrote
  or a course asset could be a data URL drawn on the canvas - the sizes
  would have to come from the file's header, as `Ext.image_create` must
  answer synchronously), `Audio` (could go through `show_audio`'s player),
  the pixel `Canvas`, `BitmapText`, `Button`, gamepads. Text is drawn in
  the page's sans serif, not Outfit, so `Text#width` differs a little from
  the real window's. Per-corner colours are approximated (8 × 8 pieces); a
  polygon's are averaged. `close` ends the window here, while the gem's own
  web build ignores it. Not tried: the workshop, the embedded cell, a real
  screen reader on the canvas.
- Stepping through a cell (⏯, lessons `variablen` to `operatoren`, `html/step_recorder.rb`,
  `html/stepper.js`): schleifen's prose points at ⏯ since 2026-10-25 (the
  block-parameter paragraph); the other stepper lessons do not.
  Past ~200 steps the slider moves in slivers; the experiment's tick
  strip, grouped by passes, was left out. Steps are lines, not
  expressions (a one-line block shares its line; `_1`/`it` show no
  variables); the "assigned" detection is a regex (Prism would be exact).
  Not in the workshop (each `require_relative`'d file would need its own
  `:script_compiled` match). No real screen reader tried on the slider
  and its live region.
- The embedded cell (`html/embed.html`, HANDOVER §6k): three.js, Python,
  SQLite, exercise checks and live runs are not wired up (copies of
  `index.html`'s `ensure*`); gems outside the cache and `Net::HTTP` do not
  work in it, as a sandboxed page sends no Referer and the bridges refuse
  it - opening them to `Origin: null` would open them to every sandboxed
  frame. Tested in Chromium only (Firefox and WebKit: the sandbox, the
  missing Referer, `frame-ancestors`). Once chunkybacon.idogawa.com is
  live: check that the host's reverse proxy passes `Host` on (else every
  bridge request is 403), pin the bridge map to the domain (HANDOVER §7),
  and try an embed from a real idogawa.com page. An "Open in the
  workshop" link would need the course to import code from a fragment.
- The offline dialog's sizes (`offlineExplain`, `offlinePython`, README,
  HANDOVER §6c, `test/shell/workspace_test.rb`) are measured by hand: the
  files of `offline-files.txt` in MiB, a text file without a `.gz` counted
  gzipped (`tmp/offline_size.rb`). Re-measure after adding big files.
  Last measured with matplotlib: 100.8 MB stored, ~67.8 MB to download,
  Pyodide 51.7 / 44.9 MB of it.
- sql.js binds an integer beyond 32 bits as text (`BigInt` -> string);
  column affinity makes it an integer in an INTEGER column, not in a bare
  expression.
- Declared result types come from `PRAGMA table_info` of the tables after
  FROM/JOIN (a regex): subqueries, CTEs and computed columns get none.
- Sequel's `setup_regexp_function` cannot work (`create_function` raises).
- The limits of file databases (temp tables and `last_insert_rowid` reset
  after a run, two connections to one file, `SAVEPOINT` outside BEGIN, the
  1 MB size limit) are documented in HANDOVER §6f; change the design if one
  of them starts to matter.
- Not done on purpose: CodeRabbit's docstring-coverage warning (not this
  repository's style); `.gz` copies of Python wheels (zip already, gzip
  saves under 2%); compiling sqlite3 into ruby.wasm (a custom wasm build
  for every ruby.wasm update - revisit if ActiveRecord is wanted).
- matplotlib (HANDOVER §6d), not done: a PNG from `savefig` shows boxes
  for Japanese (DejaVu Sans has none; a CJK font would add several MB -
  the SVG on screen is fine); a slimmer wheel without the unused fonts
  (2.5-3 MB less, but a repacked wheel with its own SHA-256); a Figure as
  a cell's last value shown as its chart, like a DataFrame's table;
  `to_a` of a Python list of objects gives their `str` (the gem's
  PyCall::List keeps the objects); the red-data-tools `matplotlib` gem
  (`require "matplotlib/pyplot"`) would need its own shim.
- PR #1's description only covers its first commit (merged anyway).

## Working on this machine (Windows)

- Browser tests need Playwright from the npx cache and the local redirect
  hook (both outside git):
  `PLAYWRIGHT_DIR=~/AppData/Local/npm-cache/_npx/<hash>/node_modules/playwright BASE=http://127.0.0.1:18021/ node --import ./tmp/playwright_redirect.mjs test/browser_test.mjs`
  (1.62.1 matches the installed Chromium). That line works as before.
  Since 2026-12-14 `test/*.mjs` import Playwright through
  `test/playwright.mjs`, which reads `PLAYWRIGHT_DIR` (and
  `PLAYWRIGHT_PATH`, HANDOVER §8) itself: the tests should run without
  `--import ./tmp/playwright_redirect.mjs` - **not tried on Windows**; if
  it holds, the hook is only needed for `tools/measure_load.mjs` and
  `tools/render_social_cards.mjs`, which could import the helper too.
  The experiments' scripts take
  `PLAYWRIGHT_DIR` directly, without the hook; `experiments/10-accessibility`
  needs `npm ci` there first (axe-core).
- Dev server: `PORT=18021 ruby tools/dev_server.rb`. Stopping it as a
  background task can leave `ruby.exe` running, and Windows lets two
  servers share a port - the old one may answer. Check with
  `Get-NetTCPConnection -LocalPort <port>`.
- `core.autocrlf` is on: vendored assets are `-text` in `.gitattributes`.
  If `tools/compress_assets.rb --check` says STALE after a checkout, delete
  the file and check it out again.
- Helper scripts are files (in `tmp/` or `tools/`), not inline `-e`
  commands - the machine runs endpoint protection.
