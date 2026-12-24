# Open work

What is unfinished, what state it is in, and where the context for it lives.
`docs/HANDOVER.md` explains how everything works; this file lists what is in
flight. Keep it short and current: tick items off, delete finished sections
(what was done is in the git log and the pull requests).

Last updated 2026-12-23. Every entry was checked that day against `main`
(718b752, and #79 after it), the pull requests and the CI runs. Where an entry needs
something the repository cannot show (a device, the host, a Windows
machine, a site), it says **not checked** and why.

## Where the context is defined

| What | Where |
|---|---|
| What the site is, its features | `README.md` |
| How it works, where the traps are | `docs/HANDOVER.md` - §1 hosting and deploys, §2 layout, §3 lessons, §4 gems, §6-§6z one section per feature or runtime, §7 bridges, §7a-§7c server, MCP, landing page, §8 tests, §11 older open ends |
| How a lesson teaches, and why | `.claude/skills/lesson-craft/`, `docs/PEDAGOGY.md` |
| Which claims in lessons were checked | `docs/facts/<lesson>.md`, skills `fair-claims` and `fact-check` |
| The page shell on PicoRuby, its portability rules | `docs/PICORUBY_SHELL.md`, `test/shell/portability_test.rb` |
| Every bundled component and its licence | `THIRD_PARTY_NOTICES.md` |
| All lesson text, code, checks and UI strings | `html/lessons.js` - the source of truth |
| Experiments (prototypes) | `experiments/NN-<idea>/NOTES.md` - what was tried, measurements, what was left out |
| Lesson generators, local Playwright helper (scratch, **not in git**) | `tmp/` on the Windows machine - **not checked** here. The lessons have been edited by hand in `lessons.js` since; a generator that runs again overwrites that |
| Hosting details | `docs/HOSTING.local.md` - local only, excluded from git |

## The lesson revision: continue at `roda`

The lessons `hallo` to `sinatra` were reworked in five languages
by the `lesson-craft` rules (PRs #65-#73, 2026-12-14 to 2026-12-20). **Next
is `roda`** (55th; `roda` to `bigdecimal` have their `feedback` since
2026-12-24, their prose is as it was), then the rest of the Basics (`rails` to `bigdecimal`),
the side trips and the other parts (`three` to `mikro-gc`). Left in the
lessons already done:

- **Bonus exercises have no `feedback`**, except `dateien`'s: they do not
  answer the likely wrong attempts in words. The main exercises do, but for `pdf`, the Python lessons, `sequel`, `erb`, `picoruby`,
  `ironruby`, `fluxpinel`, `jruby`, `ruboto`, `truffleruby` and the Pico part:
  `check_harness.rb` cannot run their wrong answers on CRuby.
- **Over the budget of 400 English words** (`show.js --stats`), the longest:
  `sortierverfahren` 522, `labyrinth` 467, `unicode` 466, `aehnlich` 458,
  `operatoren` 457, `backtracking` 456, `bundler` 455.
- `tl-blocks` and `tl-errors` open with what `bloecke` and `ausnahmen` now
  teach; they could start one step further.
- `listen` and `sortieren` both show `max_by(2)`.
- The French, Italian and Japanese prose has not been read by a native
  speaker (said in PRs #66-#68; no later review is recorded).

Exercises in general:

- **Bonus exercises**: the Basics have one up to `dateien`. `hallo`, `irb`, `doku` and
  everything from `gems` (50) on have none; one per timelog lesson would make a
  second pass through the project.
- **A second nudge** for the long exercises (timelog, Pico): `hints` is an
  array, but only `truffleruby` has two. `fluxpinel`'s exercise has neither
  nudge nor solution.
- Which hints a learner saw is not persisted (`@hints_shown` in
  `html/shell/app.rb`); the progress file (HANDOVER §6a) could carry it.
- The solution is one answer; where a check accepts several shapes, a
  second one could be offered as "another way".

## Tests and CI

`.github/workflows/test.yml` runs on every pull request since 2026-12-14
(52 runs by 2026-12-23, the last ones green).

- **`live_test.mjs` has one failure on `main`**: "a live error shows just the
  headline of its explanation" (run on 2026-12-23; PR #72 saw the same).
  `browser_test.mjs` passed that day, the Snake check included.
- **No browser test runs in CI.** `jump_test`, `phone_a11y_test`,
  `progress_test`, `language_test` and `first_run_test` need only what is in
  git. A job would take a pinned Playwright (there is no `package.json`),
  its Chromium (cached by version), `ruby tools/dev_server.rb &` with a wait
  for port 8011, then the tests. How stable they are on a GitHub runner is
  unknown (`phone_a11y_test` holds requests back and reads layout shifts);
  a `workflow_dispatch` job that may fail would show it. `browser_test` and
  the lessons on runtimes the deploy host builds stay out.
- The harnesses (`check_harness.rb`, `gems_harness.rb`, `pico_harness.rb`,
  `friendly_errors_*.rb`) are not in CI either.
- CI runs Ruby 3.3, the server container 4.0 (`docker-compose.yml`): a
  second Ruby in the matrix, once someone has run the list on it.
- The linter's findings depend on the prism it runs on (6 warnings on 0.19,
  11 on 1.9.0) and it does not say which it has; it could refuse one older
  than its tests expect.
- `tools/measure_load.mjs` and `tools/render_social_cards.mjs` still import
  Playwright from the global path instead of through `test/playwright.mjs`.
- In a fresh checkout `--check` of `build_spinel`, `vendor_ironruby`,
  `vendor_jruby`, `vendor_jruby_swing` and `vendor_truffleruby` says
  `MISSING`: those files are put there on deploy (HANDOVER §1). Not a stale
  pin, nothing to fix.

## Never tried on the real thing

None of this can be checked from the repository; no commit or pull request
says that someone has done it.

- **Browsers and devices**: Firefox and Safari, a real phone, a real screen
  reader (NVDA, VoiceOver). In particular the slider of ⏯, the game's and
  ruby2d's canvas with a screen reader, and the embedded cell (its sandbox,
  the missing Referer, `frame-ancestors`) outside Chromium.
- **Android's fonts** (HANDOVER §7c): does `local("Roboto Bold")` match
  there, what does the first paint look like? The code font has no measured
  Android fallback.
- **A real Pico 2 W** (HANDOVER §6r): the drivers, the timing, the PicoGo,
  the page's USB and Bluetooth links. Say "tested in the simulator" until
  someone has.
- **ruby2d's lesson with the real gem**: its programs run on the gem's own
  Ruby here, but a look at them in a real window is owed.
- **On the host**: that the reverse proxy passes `Host` on (else every bridge
  request is 403), and an embed from a real idogawa.com page.
  `nginx/default.conf` can pin the bridge map to the domain; it still has
  the general pattern. The course is at letsruby.com now, while HANDOVER §1
  and that comment name only chunkybacon.idogawa.com.

## Checks that let too much through

Found on 2026-12-24, small; each would need a stricter check that still
takes every reasonable answer:

- `tl-cli`: `argv.first` as the command passes, no case has an option first.
- `tl-dsl`: `@config ||= Configuration.new` passes, though the task asks for
  a fresh configuration each time.
- `tl-errors`: the check looks for `retry`, which the method's name contains.
- `faker`: the seed may be set after the customers are made.
- `three`: a tower without light passes.
- `mikro-gc`: no case has a cycle without the target; `mikro-yjit`: a version
  compiled anew on every pass passes.

## Open ends by feature

- **Offline copy: the sizes shown are out of date.** The dialog
  (`offlineExplain` in `lessons.js`) says up to 68 MB to download and 101 MB
  of storage, without Python 23 and 49 MB; README says 104 / 52, HANDOVER
  §6c 104 / 70. The files of `offline-files.txt` now add up to 76.5 MB and
  115.7 MB, without Python 31.6 and 64.0 MB (MiB; a text file without a
  `.gz` counted gzipped, the way it was measured before; Pyodide is
  unchanged at 44.9 / 51.7). `test/shell/workspace_test.rb` holds the old
  text.
- **Layout shifts** (HANDOVER §7c): a font more than 1.5 s later than the
  shell still swaps in and can break a paragraph anew; the landing page's
  fonts are preloaded but not waited for.
- **Live runs and time limits** (HANDOVER §6b, `html/autorun.rb`): a live run
  traces every line, about 36x slower in ruby.wasm (measured in
  `experiments/05-ruby-music`), so a cell looping over ~100k elements hits
  the 1 s limit; option 3 there, a cheaper tracer, would help every cell.
  Since PR #72 ▶ runs have a limit too, which makes tight micro-benchmark
  loops up to ~40x slower: the numbers `tl-performance` prints come out
  higher than without it.
- **Every cell is evaluated as `chunky.rb`** (`EVAL_FILE`), so an error in a
  method from an earlier cell reports that cell's line numbers. The friendly
  errors work around it; evaluating each cell as `chunky-<idx>.rb` would fix
  it (touches `error_line`, `AutoRun`'s paths, the explanations' `file:`).
- **Friendly errors**: the heuristics are line-based (multi-line
  expressions, heredocs, `%w[]` get the generic message). Ideas in
  `experiments/04-friendly-errors/NOTES.md`: per-lesson hints, a "Chunky
  says" line, a corpus grown from real failing cells.
- **Saved code** follows a cell that moved within its lesson since PR #68.
  A cell whose starter changed still opens with the new starter, and a Pico
  cell's tab does not move along (`html/shell/store.rb`).
- **Accessibility** (`experiments/10-accessibility`): the letter (`rumale`)
  is pointer-only, a typed-digits fallback would make it keyboard-usable;
  Run buttons turn `disabled` while running (`aria-disabled` would keep the
  focus, but the tests check `.disabled`).
- **⏯** (`html/step_recorder.rb`, `stepper.js`): recording stops at 600
  steps, mid-run in demos of `zufall`, `rekursion`, `turtle`, `backtracking`
  and `aehnlich` and in the solutions of `knobeln`, `turtle` and
  `enumeratoren` (bonus). Steps are lines, not expressions; "assigned" is
  found by a regex (Prism would be exact). Not in the workshop.
- **Turtle** (`html/turtle.rb`): no `fill`, no `write "text"`. More exercises
  the check helpers can grade are in
  `experiments/06-turtle-graphics/NOTES.md`.
- **Music** (lesson `musik`): the exercise checks a WAV file; none uses
  `audios` (what was played, without a file) yet.
- **Games** (lesson `snake`): two arrow keys within one round still turn
  Chunky straight back into himself (tried 2026-12-23: ↑ then ← while
  heading right ends the game; a queue of turns would fix it). `on_click`
  has no lesson cell. The figures are emoji and look different on every
  system; sprites through `"img:url"` would be the same everywhere. Not
  tried in the workshop.
- **ruby2d** (HANDOVER §6l): not here are `Image`, `Sprite`, `Tileset`,
  `Audio`, the pixel `Canvas`, `BitmapText`, `Button` and gamepads. Text is
  drawn in the page's sans serif, so `Text#width` differs a little;
  per-corner colours are approximated. Not tried: the workshop, the embed.
- **The embedded cell** (HANDOVER §6k): three.js, Python, SQLite, exercise
  checks, live runs and ⏯ are not wired up. Gems outside the cache and
  `Net::HTTP` do not work, as a sandboxed page sends no Referer. An "Open in
  the workshop" link would need the course to import code from a fragment.
- **Pico** (HANDOVER §6r): an e-paper and the LED or button in one cell -
  their wires cross; no lesson does it.
- **Rails** (HANDOVER §6v): the companion gem has `mock_get` but no
  `mock_post` (only checks use it); `test/rails_test.mjs` runs two of
  the seven lessons in Japanese, all seven in German and English.
- **SQLite** (HANDOVER §6f): an integer beyond 32 bits is bound as text;
  subqueries, CTEs and computed columns get no declared type (it comes from
  a regex over FROM/JOIN); `create_function` raises, so Sequel's
  `setup_regexp_function` cannot work. The limits of file databases are in
  §6f; change the design if one starts to matter.
- **matplotlib** (HANDOVER §6d): a PNG from `savefig` shows boxes for
  Japanese (no CJK font); a Figure as a cell's last value is not shown as
  its chart; the red-data-tools `matplotlib` gem would need its own shim.
- **IronRuby**: findings for upstream are at the end of HANDOVER §6s.
- **Unmerged branches with work of their own**: `truffle-oracle` (Oracle
  GraalVM edition in the browser, an experiment, 2026-12-09) and
  `claude/project-thread-37dhie` (lesson `fluxpinel`, the `method_missing`
  cell only shows it working, 2026-12-10; in work on 2026-12-23).
- **Not done on purpose**: CodeRabbit's docstring-coverage warning (not this
  repository's style); `.gz` copies of Python wheels (zip already); sqlite3
  compiled into ruby.wasm (a custom build for every ruby.wasm update).

## Working on this machine (Windows)

**Not checked** on 2026-12-23 (that was on Linux), except the first point's
code.

- `test/*.mjs` import Playwright through `test/playwright.mjs`, which reads
  `PLAYWRIGHT_PATH` and `PLAYWRIGHT_DIR` (HANDOVER §8), so
  `--import ./tmp/playwright_redirect.mjs` should no longer be needed for
  them - not tried on Windows. The two tools named under "Tests and CI"
  still need it.
- Dev server: `PORT=18021 ruby tools/dev_server.rb`. Stopping it as a
  background task can leave `ruby.exe` running, and Windows lets two
  servers share a port - the old one may answer. Check with
  `Get-NetTCPConnection -LocalPort <port>`.
- `core.autocrlf` is on: vendored assets are `-text` in `.gitattributes`.
  If `tools/compress_assets.rb --check` says STALE after a checkout, delete
  the file and check it out again.
- Helper scripts are files (in `tmp/` or `tools/`), not inline `-e`
  commands - the machine runs endpoint protection.
