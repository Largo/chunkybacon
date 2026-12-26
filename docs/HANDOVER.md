# Handover: Ruby lernen mit Chunky Bacon

Everything you need to run, change and extend the site. The README says
what the site is; this document says how it works and where the traps are.
Work in progress - what is unfinished, and in what state - is in
`docs/OPEN_WORK.md`.
Last updated 2026-10-16. The course is in German, English, Japanese, French and Italian, with a cheat sheet.

## 1. Where it runs

| | |
|---|---|
| Live | https://chunkybacon.idogawa.com/ (behind the host's reverse proxy); the host's address and paths are kept outside the repository |
| Host | container `chunkybacon` (nginx:latest) |
| Checkout on the host | this repo, branch `main` |
| GitHub | https://github.com/Largo/chunkybacon (public) |

`docker-compose.yml` bind-mounts `html/` read-only into the container and
`nginx/` as its `conf.d` (the folder, not the file: git replaces a file on
update, and a single-file mount would keep serving the old one). Consequences:

- **Saving a file under `html/` is a deploy.** There is no build step and no
  restart. nginx sends `Cache-Control: no-cache` for html/rb/js/css/json, and
  `index.html` forces `cache: "no-cache"` on the `.rb` fetches, so a normal
  reload picks up the change.
- **Pushing to `main` is a deploy.** GitHub tells the host about every push
  (a webhook; it also checks by itself every few hours), and within seconds
  the host moves its checkout to `origin/main` and reloads nginx (only if
  `nginx -t` passes; otherwise the old config keeps running).
- **Accepted pull requests merge themselves - and so deploy.**
  `.github/workflows/automerge.yml` merges a pull request when CodeRabbit
  approves it (it does once all its comments are resolved:
  `reviews.request_changes_workflow` in `.coderabbit.yaml`) or when the
  label `automerge` is set; only the approved/labelled head commit, and only
  once `test.yml` has passed for it. Keep a pull request that must not go
  live yet as a draft or leave a comment unresolved. After the merge it
  starts `test.yml` on `main`; if that fails, an issue "Tests fail on main"
  is opened - the deploy has happened by then.
- **Changing `nginx/default.conf`** by hand on the host needs `docker exec chunkybacon nginx -t && docker exec chunkybacon nginx -s reload`.
- **Compression**: nginx gzips text on the fly; `ruby+stdlib.wasm` goes out
  as the `ruby+stdlib.wasm.gz` next to it (`gzip_static`, 33 → 10 MB). That
  `.gz` must match the wasm: `ruby tools/compress_assets.rb --check`
  (`tools/update_ruby_wasm.rb` rewrites it).
- The gem proxy's disk cache lives in the named volume `gemcache`.
- **One thing is built on deploy, not committed**: Spinel for lesson `spinel`
  (`html/assets/spinel/`, §6n). The host's deploy hook runs
  `sh tools/after_deploy.sh` after moving the checkout; it builds only when
  `tools/spinel.json` or `tools/build_spinel.rb` changed (minutes, with
  Ruby 3.3+ on the host or in a `ruby:4.0` container: `docker compose
  --profile build run --rm spinel-build`), and is a no-op otherwise. Until
  it has run once, lesson `spinel` says that Spinel could not be loaded; the rest
  of the course does not depend on it.
- **The JRuby lesson's runtimes are put there on deploy, not committed**
  (`html/assets/jruby/`, `html/assets/jruby-swing/`, §6t): the same
  `tools/after_deploy.sh` runs `tools/vendor_jruby.rb` and
  `tools/vendor_jruby_swing.rb`, which copy pinned, SHA-256-checked files
  from the host's `.cache/` (stocked once, by hand, with `--from`) and are
  no-ops while current. Nothing is built on deploy. Until they have run,
  lesson `jruby` says that JRuby could not be loaded.
- **Who may frame `embed.html` is set on the host, not in git** (§6k):
  `EMBED_FRAME_ANCESTORS` in the checkout's `.env` (unset:
  https://idogawa.com). `tools/after_deploy.sh` writes it into
  `nginx/embed-frame-ancestors.inc` and reloads nginx when it changed.
- **One thing is built on a laptop and copied**: the 📦 Program toolchain for
  lesson `spinel` (`html/compile/toolchain/`, §6d): `tools/compile/build.sh`, then
  `tools/compile/publish.sh`. The host never builds it, and a push does not
  carry it.

The upstream test `cd test && node browser_test.mjs` runs against the live
port by default; see §8 for a private dev copy.

## 2. Repository layout

```
html/
  index.html            the page, JS helpers both Rubies call (fetch*Sync,
                        ensureThree, afterPaint, cell editors), import map
  shell/                THE PAGE, on PicoRuby (§2a): app.rb, course.rb,
                        view.rb, router.rb (addresses), store.rb, workspace.rb
                        (progress dialog, workshop file panel), cheatsheet.rb
                        (the cheat sheet, §3a), jsg.rb, support.rb, boot.rb;
                        manifest.txt (load order), loader.js, bridge.js
  assets/picoruby/      PicoRuby.wasm 4.0.3 (loader patched to text/picoruby;
                        tools/vendor_picoruby.rb) - the shell's, and the
                        PicoRuby lesson's second instance (§6m)
  browser.script.iife.js  ruby.wasm browser loader (patched: fetches OUR wasm)
  ruby+stdlib.wasm      Ruby 4.0 (@ruby/4.0-wasm-wasi 2.10.1), 32 MB
  main.rb               THE KERNEL, on CRuby: ChunkyApp runs cells, checks,
                        gems and widgets; ChunkyAudio (show_audio: a WAV's
                        samples, the wave as SVG); browser-environment fixups
  lessons.js            ALL lesson content, the cheat sheet + UI strings, as JSON in JS
  browser_gems.rb       gem installer + stdlib shims (socket, net/http, resolv)
  sandbox_sim.rb        virtual FS for relative paths, virtual sleep,
                        Fiber-based Thread, FileWatch (downloads)
  rack_playground.rb    show_browser: talks Rack to Sinatra/Roda apps, mock_get
  shoes_dom.rb          Lacci (Shoes) display service drawing into the page
  pycall.rb             require "pycall": PyCall's API over Pyodide, matplotlib's
                        backend for charts under the cell (§6d)
  numo_narray.rb        require "numo/narray": Numo in pure Ruby, for Rumale (§6e)
  sqlite3_sqljs.rb      require "sqlite3": the gem's API over sql.js, for Sequel (§6f)
  letter.js             show_letter's envelope: drawing, digits as 8x8 (§6e)
  ansi.rb               terminal colours in a cell's output: ANSI codes -> spans (§6g)
  object_graph.rb       show_objects: names and objects as boxes and arrows, an SVG (§6)
  turtle.rb             turtle { forward 100 }: Chunky draws, an animated SVG; checks read the path (§6)
  processing.rb         require "processing": the gem's API in pure Ruby, frames recorded (§6h)
  processing.js         a sketch's window: paints the frames, sends mouse and keys (§6h)
  game.rb               show_game: ChunkyGame, a grid game's cells, timers and keys in plain Ruby; runs headless for checks (§6)
  game.js               a game's grid: the loop on requestAnimationFrame, keys, focus, its live region (§6);
                        a ruby2d window's canvas (the same loop, draw commands, SDL key names)
  ruby2d.rb             require "ruby2d": ruby2d's C extension in Ruby (draw calls -> commands),
                        show handing the window to the page, the top-level mixing taken back (§6l)
  assets/ruby2d/        ruby2d 1.0.0's own Ruby files, joined unchanged (tools/vendor_ruby2d.rb), + LICENSE.md
  herb_bridge.rb        require "herb/herb": Herb's C parser, handed to its WebAssembly build (§6j)
  picoruby_lab.js       a lesson with "engine": "picoruby" (lesson `picoruby`): its runs and
                        IRB lines to a Web Worker, the time limits, chunky:picoruby (§6m)
  picoruby_worker.js    that worker: a second PicoRuby.wasm, its scheduler turned per request
  picoruby_lab.rb       the Ruby in the worker: a Task serving requests, a Sandbox per session
  picoruby_cells.rb     the kernel's side: PicoRuby's answers as values, errors, Prism's syntax errors;
                        PicoRubyCells::Board, the `board` of a Pico lesson's check (§6r)
  picoruby_worker_core.js  the worker's logic, importable by node (test/pico_wasm_test.mjs): the
                        scheduler in 16 ms turns, inputs mid-run, streamed output, tabs in /lib (§6r)
  pico_sim/             the Pico lessons' simulator, plain Ruby run in the lesson's worker (and
                        under CRuby by the harness): prims.rb (the C side of GPIO/PWM/ADC/I2C/SPI),
                        world.rb, bench.rb, devices/, stand_ins/ (CYW43, Net::HTTP sockets, BLE,
                        camera), vendor/ (PicoRuby 4.0.3's own mrblib, unchanged), manifest.txt (§6r)
  pico/lib/             the lessons' drivers, shown in read-only tabs: {de,en,ja}/epd2in13.rb,
                        bme280.rb, picogo.rb (the code identical, the comments translated), font5x7.rb
  pico_board.js         the bench: an SVG Pico 2 W on a breadboard, the cell's parts wired to it,
                        cards (robot arena, camera, Wi-Fi, laptop), the controls below (§6r)
  pico_laptop.rb        require "ble" in a Pico lesson's CRuby cell: the `ble` gem's API over
                        the bench's simulated radio (lesson pico-ble, §6r)
  assets/pico/          prremote-sequence.svg (lesson pico-deploy); assets/data/pico/: canned
                        HTTP answers and the camera's two pictures (tools/make_pico_fixtures.rb)
  assets/herb/          Herb's parser as WebAssembly + 3 files of @ruby/prism (tools/vendor_herb.rb)
  spinel.rb             spinel(code), show_spinel_irb: CRuby's run of the program (the oracle), on the kernel (§6n);
                        fluxpinel(code) the same for lesson `fluxpinel` (§6n2)
  shell/spinel.rb       their widgets below the cell and IRB on Spinel, in the shell (PicoRuby) (§6n)
  spinel/               the Spinel lesson's workers, Ruby on PicoRuby.wasm too: boot.js (the one JS file:
                        PicoRuby in a worker), manifest.txt, wasi.rb (a WASI host), toolchain.rb
                        (Ruby -> C -> wasm), compiler_worker.rb, run_worker.rb (§6n)
  assets/spinel/        NOT IN GIT: built on deploy by tools/build_spinel.rb (§6n)
  jruby_lab.js          lesson `jruby` ("engine": "jruby"): its runs to a Web Worker, chunky:jruby, the
                        status line, the Swing bonus's iframe (§6t)
  jruby_worker.js       that worker: JRuby 10.1 compiled to JavaScript by TeaVM (assets/jruby/jruby.js)
  jruby_lab.rb          the Ruby in the worker: one binding for the lesson's cells
  jruby_cells.rb        the kernel's side: JRuby's answers as values, the USGS data for CRuby
  jruby_swing.html, jruby_swing.js, jruby_swing_boot.js
                        the bonus: JRuby 9.4 + Glimmer/Swing on CheerpJ, in an iframe, after a click (§6t)
  assets/jruby/, assets/jruby-swing/
                        NOT IN GIT: put there on deploy by tools/vendor_jruby.rb, tools/vendor_jruby_swing.rb (§6t)
  workshop.rb           the workshop's runs: project files as the virtual FS,
                        require_relative between them, gets, write-back
  autorun.rb            live runs (§6b): what may run by itself, the time
                        limit, taking back the files a rehearsal wrote;
                        ▶'s own time limit and the loops it refuses (§6b)
  earlier_cells.rb      the cells above a cell that have not run yet, which
                        ▶ runs first (§6p)
  exercise_feedback.rb  what a failed check says about the attempt: an
                        exercise's "feedback" (§6v)
  minitest_cells.rb     run_tests: a test class that a second ▶ only reopens
                        is registered again, without its old tests
  lesson_refs.rb        lesson numbers filled in from the place: "lesson
                        {{nr:id}}" (§3); for the server, the linter and the
                        shell tests - the page has its twin in shell/bridge.js
  step_recorder.rb      ⏯ step through (§6): a cell's run recorded line by
                        line - the line, each frame's variables, the output
  stepper.js            ⏯'s stepper below the cell: the fox's sentence, the
                        variables, a slider; the line marked in the editor (§6)
  knobs.js              the sliders, text and colour fields that change a value in
                        a demo's code, and when a playground runs by itself (§6b2)
  friendly_errors.rb    a failing cell's error explained in de/en/ja (§6);
                        its rules (_rules.rb) and texts (_messages.rb) apart
  welcome.html          the landing page at / (§7c): welcome.js draws "Continue: <lesson>"
                        and the lesson finder; pages.js picks the language of the pages
                        around the course and rewrites their links into it; pages.css
  lesson-index.js       generated: the table of contents (ids, titles, slugs, sections,
                        a few ui strings) for the landing page (tools/build_lesson_index.rb)
  storage.js            where the work lives: localStorage change times, the
                        progress file, a connected folder (File System Access)
  offline.js, sw.js     offline mode (§6c): the page's side and the service worker
  offline-files.txt     what the offline copy holds (tools/offline_files.rb)
  embed.html            one runnable cell for other sites' pages (§6k), served
                        sandboxed; embed-frame.js its inside (the kernel's
                        stand-ins), embed.css, embed-ui.js (generated: the ui
                        strings); embed.js turns <pre data-chunky> into it
  social/               github-social.png, the link-preview card (og:image),
                        written by tools/render_social_cards.mjs; not offline
  assets/               app.css, CodeMirror, three.js (vendored), the fox SVG,
                        fonts/ (self-hosted web fonts + fonts.css, OFL 1.1),
                        data/ (files lessons read: digits.csv)
  gems/cache/           .gem files + manifest.json (instant offline installs)
nginx/default.conf      static files + same-origin bridges (rubygems, ruby-lang),
                        the embed's sandbox (§7)
server/                 the optional Roda server (§7a): permalinks, /api, the bridges
docker-compose.yml
LICENSE                    MIT for the code; course content is CC BY-SA 4.0 (README)
THIRD_PARTY_NOTICES.md     bundled components and their licenses - update it
                           with the gem cache, the wasm or the vendored assets
tools/build_gem_cache.rb   regenerates html/gems/cache/
tools/update_ruby_wasm.rb  updates the wasm + loader from npm
tools/compress_assets.rb   the .gz copies nginx serves (the wasm runtimes)
tools/vendor_pyodide.rb    Pyodide + pandas, sympy, scikit-learn, matplotlib into html/assets/pyodide/ (§6d)
tools/vendor_sqljs.rb      sql.js (SQLite in WebAssembly) into html/assets/sqljs/ (§6f)
tools/build_box_font.rb    html/assets/fonts/chunky-box-drawing.woff, box drawing for the code font (§6g)
tools/vendor_herb.rb       Herb's WebAssembly parser into html/assets/herb/ (§6j)
tools/vendor_ruby2d.rb     ruby2d's Ruby files into html/assets/ruby2d/ruby2d.rb, the .gem checked against rubygems.org's SHA-256 (§6l)
tools/build_spinel.rb     Spinel + clang as WebAssembly into html/assets/spinel/, pinned in tools/spinel.json (§6n)
tools/build_fluxpinel.rb  loaded by it: Fluxpinel (native half + wasm) into the same folder (§6n2)
tools/bench/fluxpinel_logq.rb  logq natively: CRuby / YJIT / ZJIT / Spinel + Fluxpinel, the lesson's numbers (§6n2)
tools/after_deploy.sh      what the host's deploy hook runs after the checkout moved: the Spinel build,
                           the JRuby lesson's files (§1)
tools/vendor_jruby.rb      TeaVM JRuby + the USGS data (tools/jruby-data/) into html/assets/jruby/, pinned
                           in tools/jruby.json (§6t)
tools/jruby-teavm-lesson.patch  the source of that build: git am on Largo/jruby-teavm 730d53b (§6t)
tools/vendor_jruby_swing.rb  the Swing bonus's jars into html/assets/jruby-swing/, pinned in
                           tools/jruby_swing.json (§6t)
tools/offline_files.rb     html/offline-files.txt - rerun after adding/removing a file
tools/dev_server.rb        nginx's stand-in without Docker: html/, the bridges, the same headers and rules (§7)
tools/build_embed_ui.rb    html/embed-ui.js from lessons.js's ui strings (--check: current?)
tools/build_lesson_index.rb  html/lesson-index.js from lessons.js: rerun after a title, slug,
                           section or the order of the lessons changed (--check: current?) (§7c)
tools/make_embed_url.rb    a cell's address for some code: the URL, an <iframe>, a "▶ Run" link (§6k)
tools/patch_picoruby_loader.rb  PicoRuby's loader: text/ruby -> text/picoruby
tools/vendor_picoruby_mrblib.rb  PicoRuby 4.0.3's peripheral mrblib into html/pico_sim/vendor/
                           (--check: unchanged, and the wasm's version) (§6r)
tools/make_pico_fixtures.rb  html/assets/data/pico/: the canned HTTP answers (--http: fetch anew), the camera PGMs
tools/build_font5x7.rb     html/pico/lib/font5x7.rb from X11 misc-fixed's 5x7.bdf (public domain)
tools/vendor_picoruby.rb   PicoRuby.wasm from npm into html/assets/picoruby/ (checksums,
                           loader patch, .gz, NOTICE.md); --check: offline, files as recorded
tools/measure_load.mjs, tools/shell_metrics.rb  load times, code size (PICORUBY_SHELL.md)
tools/render_social_cards.mjs  docs/social/card.html -> docs/social/twitter-card.png
tools/lesson_numbers_to_ids.rb  a lessons.js from before 2026-10-16 to lessons numbered by place (§3)
                           (1600x900: X, Bluesky, Mastodon, README) and
                           html/social/github-social.png (1600x800: GitHub social
                           preview, og:image); rerun it after changing card.html.
                           og:image is the site's own copy,
                           https://chunkybacon.idogawa.com/social/github-social.png
docs/social/               the social cards: card.html (source) and twitter-card.png
gem/chunky_bacon/          the companion gem: the course's helpers on a computer,
                           the fox, `chunkybacon run` (§10a)
gem/chunkybacon/, gem/chunky-bacon/  its alias gems (like rubyllm -> ruby_llm)
test/check_harness.rb      every lesson offline under CRuby
test/lint_lessons.rb       lessons.js content linter (lint_allow.txt: accepted
                           findings; lint_lessons_test.rb: its tests)
test/friendly_errors_harness.rb  92 beginner mistakes (friendly_errors_corpus.rb)
                           against the explanations; friendly_errors_robustness.rb
test/gems_harness.rb       gem installer offline under CRuby
test/shell/run.rb          Minitest for the shell, on a stub of PicoRuby's js
test/autorun_test.rb       live runs under CRuby: runnable?, the time limit; ▶'s limit, silent loops
test/earlier_cells_test.rb which cells above ▶ runs first (§6p)
test/exercise_feedback_test.rb  an exercise's "feedback": the first entry that
                           holds, the attempt quoted and escaped (§6v)
test/chunky_llm_test.rb      the sentences that give Chunky Mini a name
test/minitest_cells_test.rb  run_tests in a cell that runs again: its tests run, a
                           renamed or deleted one does not
test/ansi_test.rb          ANSI colours to HTML under CRuby
test/object_graph_test.rb  show_objects under CRuby: walk, SVG, alt text, the gem's copy
test/turtle_test.rb        turtle graphics under CRuby: path, check helpers, SVG, texts, the gem's copy
test/game_test.rb          show_game under CRuby: the lesson's Snake by timer and keys, restart, the copies checks play
test/ruby2d_test.rb        ruby2d under CRuby: windows frame by frame, draw commands, keys, mouse, replayed copies, mixing, every cell of lesson `ruby2d`
test/step_recorder_test.rb ⏯'s recorder under CRuby: steps, frames, hidden locals, caps, every cell of the stepper lessons
test/live_test.mjs         Playwright: live runs in a lesson and the workshop, a lesson without them
test/endless_loop_test.mjs Playwright: code that never ends - ▶, a cell above, a check - stops, the page goes on
test/server_test.rb        the optional server under Rack::MockRequest
test/permalink_test.mjs    Playwright: permalinks, against the server (port 8012)
test/browser_test.mjs      Playwright end-to-end
test/first_run_test.mjs    Playwright: a newcomer's first minutes - the landing
                           page's way in, lesson `hallo`'s first mistakes explained,
                           failed checks and hints, the keyboard's way out of
                           an editor, saved code after a cell moved (§6v)
test/progress_test.mjs     Playwright: progress file, workshop, folder (52 checks)
test/boot_failure_test.mjs Playwright: what the page says when a runtime fails
test/language_test.mjs     Playwright: which language a visitor gets (11 checks)
test/offline_test.mjs      Playwright: offline mode, behind a proxy it takes down
test/ruby_wasm_test.mjs    Playwright: CRuby's wasm in Cache Storage, a 304 on the next visit (§6c2)
test/embed_test.mjs        Playwright: an embedded cell on another (made-up) site (§6k)
test/picoruby_test.mjs     Playwright: the PicoRuby lesson - cells, IRB, exercise, live runs, the stop (§6m)
test/jruby_test.mjs        Playwright: the JRuby lesson - every demo, CRuby's side, the exercise, en + de,
                           the Swing bonus on CheerpJ (SKIP_SWING=1 leaves it out) (§6t)
test/pico_sim_test.rb      the Pico simulator under CRuby: prims, vendored mrblib, devices, Net::HTTP, BLE, Board API (§6r)
test/pico_cruby_host.rb    the worker's host for CRuby: a virtual clock, Tasks as Fibers, canned HTTP
test/pico_harness.rb       the Pico lessons' exercises on the simulator under CRuby (check_harness.rb delegates)
test/pico_lint.rb          the linter's rules for tabs, board, bench (group `pico`)
test/pico_laptop_test.rb   pico_laptop.rb against a fake bench; pico-ble's laptop cell in 3 languages
test/pico_wasm_test.mjs    node: the probes, every part and every Pico demo cell on real PicoRuby.wasm
test/pico_lessons_test.mjs Playwright: the seven Pico lessons - every cell, the bench, tabs, Stop, BLE, exercises
test/pico_board_test.mjs   Playwright: the same machinery on a lesson file (tmp/pico-lessons/_demo.json)
test/pico_bench_shots.mjs  Playwright: screenshots and checks of every bench part (wide, mobile, dark)
test/dev_server_test.rb    the dev server's bridge rule and embed headers, and that nginx/default.conf says the same
test/make_lessons_json.js  writes test/lessons.json for the harnesses
docs/HANDOVER.md           this file
docs/PICORUBY_SHELL.md     the shell/kernel split in depth: bridge API,
                           PicoRuby's traps, measurements, jsg
```

## 2a. Two Rubies: the shell and the kernel

The page runs two Ruby VMs. **The shell** (`html/shell/*.rb`, PicoRuby.wasm,
0.9 MB gzipped, up in ~0.3 s) draws everything the learner reads: header,
index, lesson text and editors, language, routing, the foxes' bubble, the gems
panel, the cheat sheet, the progress dialog and the workshop's file panel. **The kernel**
(`html/main.rb`, CRuby's ruby.wasm, 10 MB gzipped) starts only after the
shell has drawn the page, and runs cells, checks, gems and widgets. A lesson
is readable in 0.4 s (1.0 s on a 20 Mbit/s line) instead of 1.2 s (5.8 s);
a Run clicked while the kernel loads waits and runs once it is up.

- `shell/loader.js` fetches the files in `shell/manifest.txt` and joins them
  into ONE `<script type="text/picoruby">` (PicoRuby runs every script tag as
  a concurrent task). PicoRuby's loader is patched to read `text/picoruby`,
  so it leaves `main.rb` (`text/ruby`) to CRuby's.
- `shell/bridge.js` is the only contact: the shell calls `ChunkyBridge.*`
  with plain values, the kernel listens for `chunky:*` events and answers
  through `ChunkyBridge.*` (table in PICORUBY_SHELL.md §2). It also parses
  `LESSONS_JSON` once into `window.LESSONS`: **never `JSON.parse` the lesson
  data in PicoRuby** - 35 s for 300 KB.
- **Where new code goes**: anything at lesson *render* time (an asset
  preload when a lesson opens, a new UI string on the page) belongs in the
  shell; anything at *run* time (`show_pdf`, widgets, checks) in `main.rb`.
- **PicoRuby is not CRuby** (PICORUBY_SHELL.md §5): no `\A`/`\z` in regexps,
  no `sort_by`/`group_by`/`each_slice`/`find_index`/`Struct`, no enumerator
  without a block, `NodeList#each` yields nothing. The Minitest suite runs
  under CRuby, so `test/shell/portability_test.rb` scans the shell for these.
- `?kernel=eager` in the URL starts CRuby with the page instead (for
  measuring; `bridge.js` makes it the default in one line).

Both Rubies drive the DOM in the style of [jsg](https://github.com/Largo/jsg).
In the shell, PicoRuby's own bridge already returns Ruby values
(`el.textContent`) and `shell/jsg.rb` adds the rest (`el.textContent = "x"`,
`el.hidden?`, `JSG.d`). The kernel loads the real gem from the cache at boot
(`BrowserGems.install("jsg")`, main.rb): `input.value`, `el.style.display =
"none"`, `$d.createElement("div").tap { ... }`, `$window.threeReady?`. What
jsg changes on ruby.wasm's `JS::Object`, for main.rb, shoes_dom.rb and
learners' cells alike:

- results come back as Ruby values: strings, `true`/`false`, **numbers as
  Float** (`.to_i` where an Integer is wanted), JS arrays as Arrays;
- JS `null` is `nil`: `el.closest(".x")` is nil when nothing matches, so
  `if widget` replaces the old `js_null?`;
- a property that is `undefined` raises `NoMethodError` - read optional ones
  with `obj[:prop]`, which jsg leaves as it was, like `call(:name, ...)`
  (three-rb uses only those two, so it is unaffected);
- a capitalized name without arguments is a constructor or namespace:
  `$window.URL.revokeObjectURL(url)`.

The two fetchers at the top of main.rb run before jsg is installed (they
install it), so they keep the plain style with `.to_s`.

## 3. Lessons

`html/lessons.js` is `window.LESSONS_JSON = JSON.stringify({ ui, lessons, cheatsheet })`,
pretty-printed with two spaces. It round-trips through `JSON.parse` /
`JSON.stringify(d, null, 2)` byte-identically, so the safest way to edit
structure (insert or move a lesson, add a cell) is a small node script that
parses, changes and rewrites it; prose edits can be done by hand.

```json
{ "id": "html",
  "section": { "de": "Grundkurs", "en": "Basics", "ja": "基礎コース" },   // optional: starts a group in the sidebar
  "files": { "digits.csv": "assets/data/digits.csv" },   // optional: files next to the code (§6e)
  "live": false,   // optional: no live runs in this lesson (§6b)
  "stepper": true, // optional: ⏯ beside ▶ on its code cells (§6)
  "engine": "picoruby", // optional: cells and IRBs run on PicoRuby.wasm, not CRuby (§6m)
                        // or "ironruby": cells run on IronRuby (.NET in wasm) (§6s)
                        // or "truffleruby": cells run on TruffleRuby in Linux in wasm (§6z)
  "pico": { "board": "pico2w" }, // optional: a Pico lesson - cells with "board" get the bench (§6r)
  "funicular": true, // optional: every cell is a Funicular app - CRuby headless, then PicoRuby below the cell (§6w)
  "de": { "title": "HTML parsen", "cells": [ ... ] },   // no number: it is the lesson's place (§3)
  "en": { "title": "Parsing HTML", "cells": [ ... ] },
  "ja": { "title": "HTMLのパース", "cells": [ ... ] } }
```

A section opens a group in the sidebar's index and runs until the next one
(`View.nav_groups`); the group is named by its first lesson's id, which is
what `chunkyui_nav_closed` stores for a folded group. Give a section only to
lessons that start a real course - a lesson on its own belongs in "Ausflüge"
(side trips), not in a group of one.

`"stepper": true` puts ⏯ (step through) beside every ▶ of the lesson but an
IRB's (`View.lesson_html`, `Course#stepper?`). It is on the Basics whose
cells are plain Ruby and short, where watching a run teaches something:
lessons `variablen` to `operatoren` (variablen, strings, wenn, schleifen, muster, arrays, bereiche,
zufall, hashes, mengen, reduce, listen, symbole, sortieren, formatieren, unicode, zeit, methoden,
bloecke, geheimschrift, gitter, zahlensysteme, brueche, ausnahmen, rekursion, knobeln, enumeratoren,
turtle, the algorithm lessons sortierverfahren to markov, struct, klassen, module, operatoren) -
assignments, a branch taken, a loop's passes,
a block's variable, a method called and returning, recursion. Not on
hallo and rechnen (one-line cells: one step), the IRB, nor on 14-19,
whose cells install gems, start servers or fetch from the web - nothing of
the learner's own to step through there. `test/step_recorder_test.rb`
records every code cell of the flagged lessons (de and en) and requires
them to be Basics; run it after flagging another.

The sidebar itself (`index.html` `#sidebar`, `shell/app.rb`, `app.css`): from
the top of the window to its foot with its own scroll; head with the course
count and a bacon progress strip, the workshop, the gems panel (folded, a
button like the workshop's; open, its chips scroll inside it), a search
over titles and section names (Enter opens the first hit and empties the
field, so the whole index is back with that lesson marked; Escape empties
it), the groups with done counts. The search compares what `App#plain`
makes of a text - lower case and NFKC, so full-width letters from a
Japanese keyboard ("Ｒａｉｌｓ") are plain ones, in the needle and in the
titles (66 Japanese titles hold a full-width sign of their own). PicoRuby
has no `String#unicode_normalize`: the text goes through
`ChunkyBridge.plain` (JavaScript), once per text (`@plain`), and only while
a search is on. A finished lesson's tick is CSS; `View.nav_link` adds
`<span class="sr-only"> (done)</span>` (`ui.navLessonDone`) for a screen
reader. The fixed
`#sidebarToggle` puts it away on a wide screen (`chunkyui_sidebar`, a view
setting); at 820 px and below (`App::NARROW`, the same width as in app.css)
it is a drawer that a lesson, a tap beside it or Escape put away again.
The toggle's name is `ui.navToggle` (`aria-label`, set by `render_nav`); on
a phone, with the drawer away, the word `ui.navTitle` ("Lessons",
`#sidebarToggleLabel`, `aria-hidden`: the name has it) stands below the
icon - it fits the 3.5rem the masthead leaves it at 320 px in all five
languages (`test/jump_test.mjs`) - and the button has the masthead's
colour. **The button covers no text**: at 820 px and below the masthead is
`position: sticky` (z-index 20, under the drawer's 30 and its scrim's 25)
and stays under the fixed button when the page is scrolled - before, the
button lay over the lesson's first words; `html` has `scroll-padding-top:
4.5rem` there, so what the page scrolls to stops below the masthead. On a
wide window with the index put away, `main` gets the same 4.25rem on the
left as the masthead (`body.sidebar-closed main`), or scrolled text ran
under the button. `test/phone_a11y_test.mjs` looks for text under the
button at several scroll positions, phone and wide.
The drawer is modal: opening it moves the focus to the workshop link, and
while it is out `.column` (header, lesson, footer) is `inert`
(`App#sidebar_expanded`, also when the window grows past NARROW); the
toggle and the skip link sit outside `.column` and stay reachable.

A language is whatever `ui` has a key for: the shell takes
the list from there, `index.html`'s `#langSelect` names them. German has its
own code (German names, Katze/Fuchs); **Japanese runs the English code** -
only the Ruby comments are translated, `check` is byte-identical to `en`, and
the harness checks `ja` with the English solutions. So a change to an English
code cell or check must be made in `ja` too (same cell, same code, comments
in Japanese). Japanese prose is です・ます体, hints are Chunky speaking
(casual); app.css adds Japanese fallback fonts under `:lang(ja)`. German is
written the Swiss way: `ss`, never `ß` ("heisst", "gross"). **French and
Italian work like Japanese**: English code with translated comments, `check`
byte-identical, en's solutions (the linter's parity group, the harnesses'
`SOLUTION_LANG`); French says "vous", Italian "tu". The linter, the check
harness and the server take their language list from `ui`; a string table in
the page's JavaScript or Ruby (turtle.rb, ruby2d.rb, jruby_lab.js, ...) falls
back to English, never German, for a language it lacks, and de, fr and it
write a decimal comma ("1,4 s").

Which language a visitor gets is decided in the browser, by
`shell/bridge.js` (`pickLang`, read by the shell as `ChunkyBridge.lang`), no
server involved:

1. `?lang=en` (or `de`, `ja`) in the address - for links in a given
   language. It is saved like a choice in the selector and removed from the
   address again, so a later switch is not undone by a reload.
2. the language chosen last time (`chunky_lang` in localStorage)
3. the first of the browser's preferred languages (`navigator.languages`,
   the list it also sends as `Accept-Language`) that the course has;
   `de-CH`, `de-AT` count as `de`
4. English

A detected language is not saved - only a choice is. `test/language_test.mjs`
covers the order; the other browser tests run with a `de-DE` locale because
they read the German interface.

Cells, per language:

| `t` | fields | meaning |
|---|---|---|
| `h` | `html` | prose block; `<div class='task'>` = the exercise text, `<div class='offweb'>` = "on your machine" box, `<div class='docs'>` = "look it up": links into the official docs (one per lesson, right before the task), `<button type='button' class='cheat-link' data-cheat='strings'>` = opens the cheat sheet (at a section if named) |
| `c` | `code` | runnable demo cell |
| `x` | `code`, `probe`, `check`, `hint` | (an `"engine": "ironruby"` or `"truffleruby"` lesson) `probe` is code run there after the learner's, its inspect is the check's local `probe` (§6s, §6z) |
| `c` | `code`, `raises` | a demo that fails on purpose (the errors lesson): `raises` names the error class, and the harness checks the cell raises exactly that |
| `c` | `knobs`, `playground`, `alone` | controls that change a value in the cell's code, a cell laid out for playing, and "needs nothing from the cells above" (§6b2) |
| `x` | `code`, `check`, `hint` | the exercise cell of the lesson (one main one; bonus ones below, `"bonus": true`); `check` is Ruby evaluated in the lesson binding with locals `output`, `result`, `code`, `images`, `downloads`, `audios` (the WAVs `show_audio` got), `games` (copies of the games `show_game` made, to play headless) |
| `x` | `bonus` | `true` on a second exercise at the end of a lesson (after its `<div class='task bonus'>`): checked and praised like the main one, with its own 💡, but the lesson's tick comes from the main exercise alone (`App#bonus_passed`), Alt+R runs the main one, and the harness takes its solutions from `SOLUTIONS["<id>#bonus"]`. Most Basics lessons (rechnen to operatoren, dateien) end with one; `fehler`'s is a bug without a message, `turtle`'s a seven-pointed star |
| `x` | `hints`, `solution` | the exercise's help behind 💡 (§6v): `hints` are the lighter hints shown before `hint` (one nudge today: where to start, which method), `solution` a finished solution the learner can compare with and put into the cell. `solution` must be one of `check_harness.rb`'s `SOLUTIONS[id]` for the language (ja shows en's), so what 💡 offers is verified; the browser-only lessons' are run by `browser_test.mjs` |
| `x` | `feedback` | what a failed check says about the attempt (§6v, `exercise_feedback.rb`): a list of `{ "if": condition, "say": text }`. The conditions are Ruby and see what `check` sees (`output`, `result`, `code`, the cell's variables); after a failed check the first that holds is answered with its text, in place of a hint. Like `check`, the conditions of ja, fr and it are byte-identical to en's; the texts are each language's own (Chunky speaking, HTML). `%{shown}` in a text is what the cell showed (its output, or `=> value`), `%{output}` and `%{result}` the two alone - escaped, shortened, as `<code>`. A last entry with `"if": "true"` is a catch-all ("the cell shows %{shown}; the task asks for …"). Every entry needs a wrong answer that reaches it: `check_harness.rb`'s `WRONG` or `FEEDBACK_WRONG` |
| `c`/`x` | `tabs` | Pico lessons (§6r): more files of the cell, each a tab beside `code` (the main file, `app.rb`, or `main` if given). `{"name": "epd2in13.rb", "src": "pico/lib/en/epd2in13.rb"}` is fetched and read-only; `{"name": "dechunk.rb", "code": "...", "readonly": false}` is inline and editable (saved per learner). The worker writes them to `/lib`, the code says `require "epd2in13"` |
| `c`/`x` | `board`, `bench` | Pico lessons: `board: {"parts": [...]}` runs the cell on the simulated Pico and shows the bench with these parts; `bench` is a script of inputs at fixed times (`{"at": 300, "press": 14}`, `"set"`, `"release"`, `"arena"`, `"ble"`, `"wifi"`) - an exercise with input parts needs one. Its check gets one more local, `board` (§6r) |
| `c` | `engine: "cruby"` | in a Pico lesson: this cell runs on CRuby - the laptop's side of lesson `pico-ble` (`require "ble"` is `pico_laptop.rb`) |

Rules that the code and tests rely on:

- `id` is stable and is the URL (`/#bigdecimal`). **A lesson's number is
  its place in `lessons`**, nowhere in its text: a title has none
  ("Methoden"; the sidebar, the tab and link previews number it), and a
  reference to another lesson puts the lesson's id where the number goes -
  "lesson {{nr:methoden}}", "aus Lektion {{nr:methoden}}",
  "レッスン{{nr:methoden}}" - so the words, plurals and Japanese grammar stay
  the author's. The numbers are filled in when the course is loaded:
  `resolveLessonNumbers` in `shell/bridge.js` for the page,
  `html/lesson_refs.rb` for the server, the linter and the shell tests. So
  **inserting, moving or removing a lesson is one change to the `lessons`
  array** - no title, reference, doc or test to renumber. (Until
  2026-10-16 titles and references carried numbers;
  `tools/lesson_numbers_to_ids.rb` converts a lessons.js from then, e.g.
  on an old branch.)
  One generated file follows the array: after a lesson is added, moved,
  removed or renamed (title, slug, section) run
  `ruby tools/build_lesson_index.rb` - `html/lesson-index.js` is the
  landing page's table of contents (§7c), and the tests fail while it is
  stale.
- A class a lesson defines lives as long as the page: a later lesson that
  reopens `Katze` with `< Tier` would hit "superclass mismatch". New lessons
  name their classes anew (the inheritance lesson: Tier, Hund, Waldtier,
  Rotfuchs).
- All cells of a lesson share one binding (notebook kernel). Demo and
  exercise names deliberately differ (Katze vs Fuchs) so a demo cannot
  satisfy the check. A bonus exercise must not need the main exercise's
  solution either (EarlierCells leaves an exercise out while it holds its
  starter - the harness runs each exercise with the demos alone). A cell run before the cells above it gets them run
  first (§6p), so a demo cell may use what any cell above it makes - but
  not the exercise's names: the exercise is left out while it holds its
  starter.
- Checks accept output OR result; `puts` is never required.
- A local a check assigns lives on in the lesson's binding (an eval in a
  Binding keeps its new locals), and a block in the learner's next run
  then writes to it instead of to a variable of its own: the Snake
  check's `x, y = ...` once broke the learner's `x, y = fox.first`. Name
  a check's helpers as lambda or block parameters (`->(game, x = nil) {
  ... }.(games.last)`), as the Snake check does.
- Tests and docs name lessons by id, never by number: the tests read the
  count and a lesson's place from the course (`lesson_count`,
  `lesson_number(id)` in `test/shell/harness.rb`; `window.LESSONS` in the
  browser tests), the docs write "lesson `spinel`". Nothing states how
  many lessons there are - not the README, the docs or the social cards -
  so a new lesson changes no other file; the linter flags a count in the
  docs.
- `test/check_harness.rb` needs a `SOLUTIONS[id]` entry (one or more solution
  snippets for `de` and `en`; `ja` uses `en`'s) or it aborts (the Pico
  lessons' entries are `<<~'SOL'` heredocs, handed to `pico_harness.rb`). Its body runs in
  a method because lesson bindings capture top-level locals, and each
  language runs in a process of its own because top-level `def`/`class`
  outlive the binding (an English solution would let the Japanese starter
  pass). In `%()` literals write `\\d`.
- `test/lessons.json` is generated (gitignored):
  `node test/make_lessons_json.js`.
- Progress, language and per-cell code persist in `localStorage` - and from
  there in a progress file or a connected folder, see §6a.
- **Inserting, removing or moving cells** in a lesson, and rewriting a
  starter, is safe for learners' saved code: it is keyed by the cell's
  index and its starter's fingerprint (§6a), so it never lands in another
  cell. The price: a code cell whose index or starter changes opens with its
  starter, and the learner's version of it stays hidden in storage - and any
  cell inserted before a code cell, prose too, changes its index. So where
  the lesson reads as well either way, add cells after the code cells
  learners will have worked on, and leave starters alone for cosmetic fixes.
- `test/lint_lessons.rb` checks the mechanical half of these rules: a
  title with a number, a reference written as a number ("Lektion 9") or
  naming no lesson (`{{nr:nope}}`), a doc that names a lesson by number, and
  whether the sentence around a reference is about the lesson it names.

Helpers available in cells (defined in `main.rb`): `install_gem`,
`show_image` (a ChunkyPNG image, a PureJPEG encoder, PNG/JPEG/GIF/WebP bytes,
an SVG's text, a Rubyvis chart (§6o) or the name of a file the cell wrote;
`alt:` for its alt text), `show_objects(a: a, b: b)` /
`show_objects(binding)` (boxes and arrows, in `object_graph.rb`, §6),
`turtle { forward 100; right 90 }` (Chunky draws; `Turtle.from(images)` in a
check, in `turtle.rb`, §6),
`show_game(width:, height:) { |g| ... }` (a grid game the page drives; a
check plays `games`, in `game.rb`, §6),
`show_browser(app, path)` + `mock_get`, `mock_post`, `show_irb`, `show_files`, `show_three(scene, camera, orbit:, &animate)`,
`show_shoes { ... }`, `show_letter(boxes:) { |digits| ... }` (§6e),
`spinel(code)` / `show_spinel_irb` (Spinel, in `spinel.rb`, §6n; in a lesson with `"spinel": true` every cell is run as `spinel(its code)` - `ChunkySpinel.cell_source`, `Course#spinel?`),
`fluxpinel(code)` (Fluxpinel, §6n2; `"fluxpinel": true`, `Course#fluxpinel?`),
`download_file(data, name)`, `show_pdf(pdf)` (a file
name, PDF bytes, a Prawn or HexaPDF document), `show_audio(sound, rate:)`
(WAV bytes, a file name or an Array of samples, §6), `run_tests` (Minitest; `minitest_cells.rb` lets a second ▶ run the cell's tests again), `run_specs` (RSpec: after `install_gem "rspec-core"` and `"rspec-expectations"`, runs the `RSpec.describe` groups defined so far, prints RSpec's report and `RSpec.reset`s, so a second ▶ starts fresh; options as for the rspec command, `run_specs "--format", "documentation"`);
in `pycall.rb`: `show_plot(fig)` (a matplotlib figure, §6d).

## 3a. The cheat sheet and the documentation

**The cheat sheet** is `lessons.js` `cheatsheet`: an array of sections,
`{id, lessons: [lesson ids], title: {de, en, ja}, docs: [{de, en, ja, url,
urlJa}], rows: [{c: code, l: lesson id, de, en, ja}]}`. The code (`c`) is
shared by all languages and shown as escaped text; the explanations are the
course's own html (`<code>` inside). `l` ties a row to the lesson that
introduces it (the first that shows or explains it; a later lesson of the
section where the first use is only in passing). A section's rows stand in
the order of those lessons, and `lessons` lists each of them in the course's
order; the sheet draws one table per lesson under "Lektion n", so no row
reads as if an earlier lesson had taught it. A row no lesson introduces has
no `l` and comes last, under `ui.cheatMore` ("Ausserdem"; three rows,
2026-12). `cheatsheet_test.rb` checks order and lists; a new row needs its
`l` and its place. The header's `#cheatBtn` opens it as `#cheatsheet`,
an aside beside the layout (`shell/cheatsheet.rb`, the CSS under "the cheat
sheet" in app.css):

- From 1280 px on (`Cheatsheet::OVERLAY` is `max-width: 1279px`) it stands
  to the right of the lesson column and `.layout` makes room; below that it
  lies over the page (over the index's toggle, too). It is a panel, not a
  page: opening it keeps the lesson and its cells' binding.
- Open or shut is a view setting (`chunkyui_cheat`), brought back at start on
  a wide screen only. Escape empties its search, then closes it - a docked
  sheet only when the keyboard is in it (`App#hotkey` asks
  `Cheatsheet#escape` first).
- Drawn only when shown, again only when the language or the search changed;
  each language's rows are read through the bridge once and kept as Ruby
  values, so searching filters plain arrays. A search that finds a
  section's name shows all its rows. A row whose code has a line break or
  more than 20 characters stands above its explanation (`.cheat-wide`).
- A section's lesson numbers link to the lessons (`App#href`, so `/de/...`
  with permalinks); a click opens the lesson and, on a phone, closes the sheet.
- `<button class='cheat-link' data-cheat='id'>` in a lesson's text opens it
  (at that section); lessons `hallo`, `doku` and `tl-capstone` have one.
- Tests: `test/shell/cheatsheet_test.rb`; `browser_test.mjs` opens, searches
  and follows a lesson link. The draft sources it was written from are not in
  the repository: edit the JSON (a node or Ruby script, as for lessons).

**Docs boxes**: every lesson has one `<div class='docs'>` right before its
task: English pages on docs.ruby-lang.org/en/4.0 for de and en (German says
"(englisch)"), Rurima (docs.ruby-lang.org/ja/latest) for ja where it has
the page, else the English one marked 英語; gems link their own docs. All
links answered 200 when written (2026-10). Lesson `doku` (`doku`) teaches
reading the docs: the signature line, `#` versus `.`, return values
(`upcase!` → nil), `method(:x).owner` for the right page, gems'
docs, `ri`/`show_doc`.

**did_you_mean**: ruby.wasm boots without it (no gem_prelude), so `main.rb`
requires it; `suggestion_html` puts `error.corrections` below a cell's error
or an IRB line's (`ui.didYouMean`, `ui.didYouMeanJoin`). The errors lesson
(11, `fehler`) relies on it ("💡 Meintest du name?").

## 4. Gems

### How installing works (`html/browser_gems.rb`)

`install_gem "x"` → `BrowserGems.install`:

1. `SUBSTITUTES` - `bigdecimal` → `bigdecimal-pure` (a dependency on the C
   extension installs the pure gem; also for a bare `require "bigdecimal"`).
2. `DEFAULT_GEMS` (forwardable, singleton: default gems of the image that
   prime names) count as built in (§6o). `NATIVE_GEMS` fail fast - unless
   `builtin?` finds them in the wasm image (json, date, openssl … are
   compiled in and count as installed).
3. Source: `html/gems/cache/manifest.json` first, then rubygems.org through
   the nginx proxy (`/rubygems/api/v1/gems/<name>.json`, `/rubygems/gems/`).
   Runtime dependencies recurse, minus `OPTIONAL_NATIVE_DEPS` (ruby_pptx
   declares nokogiri but falls back to REXML).
4. The `.gem` (tar of metadata.gz + data.tar.gz) is unpacked in Ruby. A gem
   with `extconf.rb` is refused with a `NativeGemError` naming THAT gem (the
   UI says "X braucht Y"), except `PURE_FALLBACK_GEMS` (racc).
5. The whole gem is written to `/browser_gems/<name>-<version>/` on the wasm
   filesystem (writable memory; `BrowserGems.root`) and its gemspec
   `require_paths` go on `$LOAD_PATH`. From then on plain `require`,
   `require_relative`, `autoload`, `__dir__`, `Dir[]` and data files next to
   `lib/` work exactly as on disk. `POST_INSTALL_PATCHES` appends small fixes
   (lacci's changelog lookup).

Only the **shims** are still evaluated from memory: `Kernel#require` falls
back to them when the real feature fails to load. `socket`, `net/http`
(stdlib API over `Net::HTTP.transport`, wired in main.rb to sync XHR with a
host allowlist; GET/HEAD only), `net/https`, `resolv`. **Do not shim
`io/wait`**: the real `net/http` must keep failing so the shim wins.
`require_relative` in main.rb falls back to fetching the site's own files
over HTTP only for callers not on the filesystem (`caller_path` not starting
with `/`); stdlib and gems get a plain LoadError.

### The pure stand-ins

| gem | what | source of the cached file |
|---|---|---|
| `nokogiri-1.19.4.gem` | [nokogiri-pure](https://github.com/Largo/nokogiri-pure): Nokogiri with C ext, libxml2, libxslt, gumbo ported to Ruby, built from its `nokogiri.gemspec` (name `nokogiri`, so dependents resolve to it) | `tools/build_gem_cache.rb` builds it from a checkout (`NOKOGIRI_PURE=/path`, default `../../../../nokogiri-pure`) |
| `bigdecimal-pure-0.1.0.gem` | [bigdecimal-pure](https://github.com/Largo/bigdecimal-pure): BigDecimal on Rational, native preferred when present | downloaded from rubygems.org like any other gem |
| (no gem: a shim) | `sqlite3`: the sqlite3 gem's API on sql.js (`html/sqlite3_sqljs.rb`, §6f), so Sequel's SQLite adapter and other sqlite3 users run | `tools/vendor_sqljs.rb` |
| (no gem: a shim) | `ruby2d`: the gem's own Ruby (`html/assets/ruby2d/ruby2d.rb`) with its C extension stood in for by `html/ruby2d.rb` (§6l); `ruby2d` is in `NATIVE_GEMS`, so `install_gem "ruby2d"` finds it built in | `tools/vendor_ruby2d.rb` |

Nokogiri loads in about 2.3 s in Chrome (4 MB of Ruby compiled on the fly);
nokogiri-pure loads its files in a fresh Fiber because ruby.wasm compiles on
the JS native stack.

### Rebuilding the cache

`ruby tools/build_gem_cache.rb` downloads the LATEST version of every gem in
`GEMS` plus dependencies (`PINNED`, `EXTRA_DEPS`, `OPTIONAL_NATIVE_DEPS`
mirror the loader), builds `LOCAL_GEMS`, and rewrites `manifest.json`.
Because it takes latest versions it can move sinatra/roda/etc.; run the
three test suites afterwards. Manifest entries can also be added by hand
(`{version, file, deps}`) when only one gem changes.

### What works (probed in a real browser, 2026-09-30)

All 32 tried: nokogiri, loofah, sanitize, rails-html-sanitizer, premailer,
feedjira, rubyXL, roo, caxlsx, docx, reverse_markdown, kramdown, nori,
rouge, liquid, mustache, haml, slim, rqrcode, terminal-table, pastel, prawn,
asciidoctor, rspec-expectations, mail, i18n, zeitwerk, activesupport,
dry-types, parser, builder, tzinfo (+tzinfo-data). Network-using gems only
reach the hosts in `NET_HTTP_HOSTS` (ruby-lang.org, rubygems.org,
api.github.com). What cannot work: anything needing a C extension with no
pure stand-in (sqlite3, pg, ffi …), threads, sockets, subprocesses.

**Rails** runs too (lesson `rails`, §6v): `install_gem "rails"` installs
railties, actionpack, actionview, activemodel, activerecord and
activesupport from the cache with what they need (zeitwerk, thor, rackup,
rake, tzinfo + tzinfo-data, rack-test, rails-dom-testing,
rails-html-sanitizer, loofah, crass, erubi, builder, useragent,
connection_pool, drb; 2.3 MB of .gem files), and a `Rails::Application`
boots, routes, renders ERB views from files and answers the mini browser.
Left out on purpose (`OPTIONAL_NATIVE_DEPS`): actioncable (nio4r and
websocket-driver are C), the mail, storage, text and job frameworks and
bundler under `rails`, irb under `railties` (its rdoc now needs rbs, C).

prawn and hexapdf are in the cache (lesson `pdf`). prawn's ttfunk depends on
bigdecimal (→ bigdecimal-pure); hexapdf depends on openssl and strscan, both
compiled into the wasm (`NATIVE_GEMS` + `builtin?`; `tools/build_gem_cache.rb`
skips them as `BUILTIN`). In Chrome: both install from the cache in 0.5 s,
a 2-page Prawn PDF takes 0.12 s, HexaPDF open + stamp + write 0.17 s.

The QR-bill lesson (`qr-rechnung`) caches qr-bills, rqrcode,
rqrcode_core, swiss_qr and qr_reader - all pure Ruby. qr-bills wants
rqrcode below 3, so `PINNED` holds rqrcode 2.2.0 and its rqrcode_core
1.2.0 (the cache tool takes the latest version and does not read version
requirements). swiss_qr depends on bigdecimal (→ bigdecimal-pure) and loads
qr_reader only when it reads an image; qr_reader is not a declared
dependency, so the lesson installs it itself. qr_reader 0.0.3 or newer is
needed: 0.0.2 crashed ruby.wasm on PNG and Flate data (zlib called with a
block). In Chrome: the three gems install from the cache in 0.4 s, a code as
SVG or PNG takes about 0.6 s, `SwissQr.read` on the 1024 px PNG or on the
lesson's Prawn PDF about 1 s. Traps: qr-bills reads the IBAN from
`bill_params[:creditor][:iban]`, not from the address hash its own skeleton
puts it in, and writes the address type `S` for an empty debtor, which
swiss_qr rejects (the exercise's hint says so).

### Lessons on gems that cannot run here

- **RSpec** (lesson `tl-rspec`) is cached as rspec-core 3.13.7,
  rspec-expectations 3.13.6, rspec-support 3.13.8 and diff-lcs 1.6.2
  (`PINNED`: rspec-expectations wants it below 2). rspec-mocks is not
  needed: rspec-core falls back to its null mocking adapter. `run_specs`
  (main.rb) runs the examples defined so far with `RSpec::Core::Runner#run`
  (not `Runner.run`, which traps INT) and `RSpec.reset`s after. A cell is
  not a file, so `ChunkySpecSource` gives RSpec's SnippetExtractor the
  running cell's code (`ChunkyApp#evaluating`) to print the failed line.
  The harness has a smaller `run_specs` without that line. Loading
  rspec-core puts `describe`/`context` on `main` and `Module` for the rest
  of the page, as it does anywhere.
- **Bundler** cannot load (the image's RubyGems is stripped: no
  `Gem::VERSION`). Lesson `bundler` builds its ideas in plain Ruby: a
  Gemfile read through `instance_eval` (like `Bundler::Dsl`), the real
  `Gem::Version`/`Gem::Requirement` (`require "rubygems/requirement"`
  works), a real `Gemfile.lock`'s specs parsed with a regex, a
  one-gem-at-a-time resolver as the exercise.
- **RBS** (lesson `tl-rbs`): the rbs gem has a C parser, so typeprof and
  steep cannot install either. The lesson shows RBS as text (validated with
  `rbs validate` from rbs 3.10.0) and models `rbs test` (`rbs/test/setup`):
  `type_ok?` (`===`), `parse_sig` (one regex), `enforce` (a prepended
  `Module.new`). The guards go on subclasses so the first cell can run again.
- **Ractor** does not exist in ruby.wasm (`Ractor.new` raises
  NotImplementedError); lesson `tl-fibers` covers it in prose and an
  offweb box. Lesson `tl-threads` runs on SimThread (§5).

## 5. Browser-environment fixups (in `main.rb`, top)

Things ruby.wasm/WASI lacks that gems assume, each patched at boot:

- `/tmp` created and `Dir.tmpdir = "/tmp"` (WASI reports no permission bits,
  so stdlib's check rejects it).
- `File.chmod/chown/utime` swallow `ENOSYS`/`ENOTSUP` (rubyzip extracting).
- `Gem.find_files` stub and `rubygems/deprecate` (stripped `Gem` module);
  `ENV["MT_NO_PLUGINS"]` so a gem that loads full RubyGems (rubyzip) does
  not make Minitest pick up the image's bundled Minitest 6 over cached 5.x.
- Minitest 5.x from the cache with a serial `parallel_executor`.
- `sandbox_sim.rb`: relative paths go to an in-memory store behind
  `File`/`Dir`; absolute paths pass through. `./x` is `x` there (a cell's
  `__dir__` is `"."`, so `File.join(__dir__, name)` makes the first; the
  OCRAN lesson does). `File.binwrite` and
  `File.open`, what gems write with, are not redirected: their files land in
  the real working directory, so `File.read`/`exist?`/`delete` of a relative
  path fall back to a real file when the store does not have it (pure_jpeg
  asks `File.exist?` before `File.binread`). `sleep` is a virtual clock (a
  real sleep crashes the VM uncatchably); `Thread` is a Fiber scheduler that
  interleaves at sleep points. A contended `Mutex#lock`/`synchronize` and a
  `Queue#pop` on an empty queue wait their turn there (`SimThread.wait_until`)
  instead of raising or stopping the page; when every thread waits, it is
  the `ThreadError` "No live threads left. Deadlock?" (`test/sim_thread_test.rb`). `FileWatch` snapshots both stores per cell run
  to offer downloads; it skips `BrowserGems.root` and `/tmp`. `Kernel#open`
  for reading finds a file only the store has (Daru's `from_csv`, §6o). It compares
  contents, so it also notes what `File.open` and `File.binwrite` wrote: a run that
  writes the same bytes again (Prawn's PDFs are deterministic) still offers
  the file.
- Real `Module#autoload` works now that gems are files; the loader no longer
  hooks it.
- The stripped `Gem` gets what gems ask of it at load time: `Gem::Version`
  (`rubygems/version`; rack-test compares Rack's release), `Gem::Requirement` (faraday-multipart, §6y), `Gem.path` and
  `Gem.default_dir` (ActiveSupport's BacktraceCleaner and file watcher: the
  installed gems' directory, `BrowserGems::ROOT`), `Gem.win_platform?` (no)
  and `Kernel#gem` (a no-op: Active Record's SQLite adapter asks for sqlite3
  2.1; a module prepended to Kernel, so it outlives the full RubyGems
  that railties loads, §6v). `error_highlight` is loaded: the image only
  declares the module, and Rails' error page calls `ErrorHighlight.spot`
  for every frame.
- `STDOUT` is `CellStdout` (sandbox_sim.rb): a cell's output is caught by
  swapping `$stdout` for a StringIO per run, so an object that keeps the
  stream it was given (a Logger: `config.logger = Logger.new(STDOUT)`)
  would write into a buffer read long ago. The stand-in writes to whatever
  `$stdout` is at the time of the write and forwards everything else
  (`tty?`, `sync=`) there; `$stdout = STDOUT` goes to the real stdout, not
  into a loop. `Logger.new($stdout)` still binds to one cell's buffer.
- Every lesson, IRB widget and workshop file gets its binding from
  `TopLevel.binding`: compiled on its own, so it has a top-level scope of
  its own. Bindings made from `TOPLEVEL_BINDING` all share one, and a
  `using` in one cell then held for every later lesson and for main.rb
  itself (§6h).

## 6. Widgets and their traps

- **Sinatra apps and a second run**: a class lives as long as the page, so
  running a cell again reopens its app - and Sinatra answers with the
  first route that matches, so a wrong answer once (or a half-typed one in
  a live run) beat every correction, the solution included.
  `RackPlayground.fresh_apps` (around the eval in `evaluate`, main.rb)
  `reset!`s the apps a cell created before that cell runs again. Roda needs
  none of it: a new `route do` replaces the old one.
- **show_browser**: synthesises a Rack env; Sinatra's default 404 page
  references an external image (harmless console 404s in tests). The
  app's page sits in a shadow root of `.mb-view` (in a `.mb-page` div), so
  its `<style>` cannot restyle the course; its default CSS is
  `MB_PAGE_STYLE` in main.rb, and tests read `.mb-page` (Playwright's
  selectors pierce the shadow root, `textContent` of `.mb-view` is empty).
  A shadow root has no `<html>`/`<body>`, so `page_styles_scoped` points
  the page's `html`/`:root` selectors at `:host` and `body` at `.mb-page`
  (selectors only, not @-rules or values): Sinatra's 404 page is still
  grey and centred, inside the fake browser. Not handled: `html.x`
  (would need `:host(.x)`) and attributes on the `<body>` tag itself.
  What the app prints while it answers (a Rails app logs every request:
  `Started GET "/menu"` … `Completed 200 OK`) is caught in
  `navigate_browser` and shown in the `.mb-log` pane under the page (the
  last `MB_LOG_LINES` lines, ANSI colours as in a cell's output, hidden
  until there is something; `ui.browserLog` names it) - the first page
  loads after the cell has run, so without the pane the log of every
  request would go to the console. The Rack env carries `REMOTE_ADDR`
  127.0.0.1, so a log line reads `for 127.0.0.1 at …` as on a server.
  **Forms**: a submit button (or Enter in a text field) inside the page
  sends its form as a browser would - the fields as `FormData` with the
  button pressed, urlencoded, a GET as the query string, a POST as the body
  with its content type (`submit_browser_form`). **Cookies**: what the app
  sets (`set-cookie`, Rack 3's array or newline-joined string) is kept per
  widget (`@browser_cookies[bid]`, `Max-Age=0` or a past `Expires` forgets
  one) and sent back as `HTTP_COOKIE`, so a Rails session, its flash and
  the authenticity token work. **Redirects**: 301/302/303 are followed with
  a GET, 307/308 with the same request, five at most; the URL bar shows
  where it landed (`browser_request`). A form's `_method` field is the
  app's business: Rails' `Rack::MethodOverride` turns the POST into the
  PATCH or DELETE (lesson `rails-crud`). `RackPlayground.request` takes any
  method, body, content type and cookie; `RackPlayground.post` and
  `Kernel#mock_post(app, path, params)` (status, body, location) are for
  checks: the forms lesson's check posts an empty name with a price and
  reads the price back from the 422 page, so it saves nothing.
- **show_three**: one shared `Three::Backends::ThreeJS` for all stages
  (a second backend rebuilds a clean scene as defaults); canvas ids from a
  page-wide counter; contexts disposed on re-run/lesson change.
- **show_shoes** (`shoes_dom.rb`): Lacci allows one `Shoes::App` per process
  unless the display service claims multi-app support (it does); its
  `destroy` shuts down every app, so cells dispose only their own;
  `unsub_all_shoes_events` between lessons. Apps size to content unless
  `height:` is given. `shoes_dom.rb` can only be evaluated once Shoes is
  loaded, so `show_shoes` installs and requires lacci itself when a cell
  (or its live run) comes before the lesson's first; evaluated without it,
  the file stopped half way and the half-defined `ShoesDom` broke every
  Shoes cell until a reload.
- **show_irb**: continuation lines via a SyntaxError heuristic
  (`INCOMPLETE_RE`), `_` supported.
- **show_pdf**: an `<iframe>` on a Blob URL, so the browser's own viewer
  renders it. Headless Chromium and the Electron preview have no PDF viewer
  and show it blank - the tests check the bytes (`%PDF`), not the picture.
- **show_audio** (from `experiments/05-ruby-music`, lesson `musik`): WAV bytes,
  the name of a file the cell wrote (virtual or real), or an Array of
  samples in -1..1 (`ChunkyAudio.wav`, 16-bit mono, `rate:` 22,050) -
  an `<audio controls>` on a Blob URL like `show_pdf` (released on the
  cell's next run), above it the wave as an SVG `<img class="cell-wave">`:
  the whole sound as min/max bars and 12 ms around the loudest sample, so
  a sine, a square and a saw look like what they are. `ChunkyAudio.pcm`
  walks the RIFF chunks (first channel of a stereo file). The player is
  named "Ein Klang, 2,0 Sekunden" (`audioLabel`), which `#runStatus`
  reads (`App#picture_words`); the wave is `alt=""`, and as an `<img>`
  its "2.00 s" stays out of the status line's text. A check gets the
  WAVs as `audios`; `.wav` downloads as `audio/wav`; the workshop plays a
  WAV a program wrote (§6a). Computing sound is slow under the live
  runs' tracing (~36x in wasm), so the lesson has `"live": false` (§6b).
  Chromium decodes the WAVs headless too, so the tests read `duration`.
- **Running a cell** freezes the page (CRuby is synchronous); the shell
  paints the running look (stripe, dimmed editor, wobbling fox) and the
  bridge hands the run to the kernel after `afterPaint`; compositor-only CSS
  animations keep it moving. CRuby's ~1 s boot freezes the page the same way.
  Respects `prefers-reduced-motion`.
- **Keyboard and screen readers** (audit and measurements:
  `experiments/10-accessibility/NOTES.md`). An editor is named "Code,
  cell 2" (`codeLabel`, counting code cells only) with a hidden hint; Tab
  indents, Escape then Tab leaves it (`initCell` in index.html). Each Run
  button is named "Run cell 2" (`runCellLabel`, contains the visible "Run"),
  the exercise's says `aria-keyshortcuts="Alt+R"`. A run with ▶, Shift+Enter
  or Alt+R writes one line to `#runStatus` (`role=status`, `.sr-only`;
  `App#announce_run`): `ranOk`/`ranError` with the cell's output, cut at
  280 characters (an explained error by its headline only, `brief_output`),
  and for an exercise the foxes' bubble - emptied first, the
  text 50 ms later, so the same result twice is read twice. Live runs never
  write there, and `.cell-out` is no live region on purpose (live runs
  rewrite it while the learner types). The Run button keeps `disabled`
  while it runs (the tests check it), which drops the focus to `<body>`;
  `settle_cell` hands it back to the button if it was there
  (`@refocus`). After a lesson change (`select_lesson`, `open_workshop`:
  index, bubble link, search Enter, back/forward) the focus goes to the
  lesson's `<h2>` (`focus_heading`, `tabindex="-1"`), not on the first
  load. `#skipLink` is the first Tab stop (shown only when focused) and
  does the same; its `href="#lessonBody"` is never followed, as the router
  would take it for a lesson id. The language select has a hidden label
  (`langLabel`) and its options their own `lang`; the spinner's three
  texts are marked up the same way. Widgets (main.rb): the IRB history is a
  `role=log` live region and its input named (`irbInput`), the mini
  browser's status is live and its URL field named (`browserUrl`), a 3D
  canvas is `role=img` (`threeLabel`) and an animated scene stands still
  under `prefers-reduced-motion`, the letter's answer is mirrored into a
  live `.letter-answer`. The shell stub (`test/shell/stubs/js.rb`) keeps
  `document.activeElement` the way Chrome does.
- **A cell's error, explained** (`friendly_errors.rb`, from
  `experiments/04-friendly-errors`): below a failing cell a
  `.friendly-error` box in the lesson's language - a headline, the cell's
  line with a caret under the culprit (`.friendly-snippet`), what to do,
  and Ruby's own message folded away in a `<details>`. An ordered rule table
  (`friendly_errors_rules.rb`, first match wins) over the error, the cell's
  code and its binding (read with `local_variable_get` only, never `eval`);
  texts in `friendly_errors_messages.rb`. No rule, no box: the old
  `.cell-error` line stays (the learner's own `raise "…"`, JSON errors).
  `ChunkyApp#friendly_error` fetches the three files on the first error
  (~90 KB, ~55 ms, `fetchTextSync` + `eval` like `shoes_dom.rb`: a cell
  runs synchronously, where `require_relative` cannot fetch - so
  friendly_errors.rb only requires the other two when `FETCHED` is unset)
  and off the clock (`AutoRun.untraced`); an explanation takes 0-30 ms.
  A live run shows only the headline (`.friendly-brief`); one the time limit
  stopped shows the hint and below it all of it - why the loop never ends.
  An error inside another workshop file keeps Ruby's message with its
  "(helper.rb:3)". Traps: ruby.wasm's Prism **colours** a SyntaxError's
  code frame with ANSI codes (a Ruby in a pipe does not), so the rules read
  `Context#message`, stripped - the harness checks every syntax error both
  ways. And every cell is evaluated as `chunky.rb`: a method from an earlier
  cell reports that cell's line numbers, so the rules check that the line
  in the current cell looks right (a `def name` on it) before quoting it.
  For the first lessons (docs/PEDAGOGY.md P13, P17; 2026-12):
  **a spelling suggestion is never just the first of Ruby's candidates** -
  `put` has two (`puts`, `putc`), and ruby.wasm lists `putc` first, so
  lesson `hallo` said "Did you mean putc?". `FriendlyErrors.pick` takes the one
  candidate the learner can know (`TAUGHT`: puts, print, p; or a name from
  the cell) and otherwise names them all (`typo_many`). **Characters that
  look right and are not** (`odd_character`, ahead of every other rule,
  for a SyntaxError's marked line or a NameError's name): typographic
  quotation marks (“ ” „ ‘ ’ « » …), full-width forms (（ ） ＂ … U+FF01-FF5E)
  and the full-width or non-breaking space are named with their glyph and
  the straight, half-width form Ruby reads; inside a straight-quoted string
  they are text and left alone (`Context#code_only`). **A decimal comma**
  (`4,0`, outside brackets, on a line Ruby complains about) is
  `syn_decimal_comma`; `puts 3,5` is valid Ruby (two values) and cannot be
  caught. **A capitalised word where a value is expected** (`puts Hello`,
  `name = Kaz`) gets `const_text`: the quotes first, no "class or
  constant" - `Fox.new` and `Fox::X` keep `const_unknown`. A corpus case
  may now say what the English text must (not) contain (`text`, `not_text`)
  and in which order Ruby offered its candidates (`corrections`).
  The corpus runs under the local Ruby: with 3.3's parse.y nine syntax
  cases that rely on Prism's wording MISS, before and after this change -
  `first_run_test.mjs` checks the new rules in the page's own Ruby.
- **show_objects** (`object_graph.rb`, from `experiments/03-object-graph`):
  `show_objects(a: a, b: b)`, `show_objects(binding)` or
  `show_objects({ a: a }, max_depth: 2)` draws the names on the left and
  the objects behind them as boxes, an arrow per reference, in the style
  of Python Tutor (lessons `arrays`, `hashes`, `klassen`: `dup` is shallow, two names for one
  object, `equal?`). All Ruby: a breadth-first walk by `__id__` gives a
  `Graph` (one box per object, however many arrows reach it; numbers,
  symbols, nil, true, false written inline; caps `max_depth: 6`,
  `max_nodes: 40`, `max_items: 10`, `max_text: 28`), a heuristic layout
  and an SVG with inline attributes (an `<img>` sees no page CSS or web
  fonts). The `Picture` goes through `show_image` (`to_data_url`), and
  app.css's `.cell-image[src^="data:image/svg+xml"]` keeps it at its
  own size - without that rule it would be the 160 px pixelated
  thumbnail meant for ChunkyPNG pictures. Like the turtle's drawings it
  has an alt text: `Graph#describe` ("a → #1, b → #1. #1 Array: …") travels
  as `alt_text` through `show_image` and `add_image(url, alt)`, and
  `#runStatus` reads it (`App#picture_words`); other pictures keep
  `alt=""`. Loaded at boot with `require_relative` (17 KB, ~10 ms to
  evaluate), so offline needs nothing beyond `offline-files.txt`.
  `show_objects(binding)` shows the cell's own locals and nothing of
  main.rb: the prototype hid `TOPLEVEL_BINDING.local_variables`
  (`app_path`, `numo`), but a cell's binding is `TopLevel.binding`, a
  scope of its own that never saw them - so the hiding is gone (it
  would have hidden a learner's own `numo`); `hide:` is still an
  option. The walk asks `Kernel` (`bind_call`) for class, ivars,
  `frozen?`, so a class overriding them or a `BasicObject` cannot break
  it. The companion gem ships a copy (`object_graph_test.rb` keeps it
  equal); the check harness requires the file, so the demo cells run
  there through its `show_image` stub.
- **Turtle graphics** (`turtle.rb`, from `experiments/06-turtle-graphics`,
  lesson `turtle`): `turtle { ... }` instance_evals the block on a new `Turtle`,
  so `forward 100` needs no receiver and a learner's top-level `def`s
  (private methods of Object) can call it too; `turtle { |t| t.fd 10 }`
  works as well. Logo conventions: Chunky starts at (0, 0) looking up,
  headings are compass degrees, `right` turns clockwise, y grows upwards.
  The turtle **records** every step and turn; the picture is made from
  the record afterwards (`to_svg`: fitted to 460x400, strokes animated
  with `stroke-dasharray`, the fox along the path with SMIL
  `animateMotion`, still under `prefers-reduced-motion`), and so is the
  grading: `to_data_url` remembers a snapshot of the turtle by its data
  URL (the last 30), and `Turtle.from(images)` gives a check the turtles
  this run showed - `lines`, `edges` (straight runs joined), `corners`,
  `closed?`, `winding`, `regular_polygon?(n, side)`, `area`,
  `same_shape?`. No kernel change for the picture: it goes through
  `show_image` like `show_objects`, keeps its size by the same SVG rule,
  and its `alt_text` ("Chunky hat 4 Striche gezeichnet") is what
  `#runStatus` reads. `Turtle.lang` (set in `sync_state`) picks the
  language of that and of its errors (`Turtle::TooFar` after 100 000 steps
  or 200 000 turns - an endless loop or a recursion without a base case -
  and a refused colour; colours go into SVG attributes). A live run sets
  `Turtle.animations = false`: the picture is a still then, as an
  animation would start over at every pause in typing; ▶ animates.
  Loaded at boot (15 KB, ~6 ms to evaluate). The gem ships a copy
  (`turtle_test.rb` keeps it equal).
- **show_game** (`game.rb` + `game.js`, from `experiments/08-game-loop`,
  lesson `snake`, Chunky's Snake): `show_game(width: 20, height: 15) { |g| ... }`
  builds a `ChunkyGame` and runs the setup block at once, so its errors are
  the cell's (a block without `|g|` is instance_exec'd). In it:
  `g.cell(x, y, look)` / `g.cell(x, y)` (`:outside` beyond the edge),
  `g.clear`, `g.inside?`, `g.free_cells`, `g.on_key(:left) { }`,
  `g.on_click { |x, y| }`, `g.every(0.15) { }`, `g.status`, `g.game_over`.
  A look is a sprite name (`:chunky` 🦊, `:bacon` 🥓, `:wall` …), a colour
  (`:body` is Chunky's orange) or any emoji. Its traps:
  - **The page owns the loop.** CRuby runs on the page's thread, so a game
    can neither loop nor `sleep` (sandbox_sim's sleep is virtual: `loop {
    ...; sleep 0.15 }` would just hang). `mount_game` hands game.js a
    block, which game.js calls at most once per animation frame and only
    when a timer is due (the last answer's `next`) or events came in
    (`"k:left|c:3,4|r"`): one crossing each way, the events in as one
    string, the changed cells out as one JSON string; game.js touches
    only those cells. Its clock advances only while the game runs (at
    most 100 ms a frame), and Ruby catches up at most 3 runs per timer, so
    a pause or a sleeping tab never fast-forwards the game.
  - **It runs only while it has the focus and is not paused.** A click,
    or Tab and then Space/Enter, starts it; Esc pauses it and keeps the
    focus; Tab or a click elsewhere leaves it, paused. So the arrow keys
    never scroll the page or reach the editor, a live run mounts a game
    but never starts it (the lesson keeps its live runs, §6b), two games
    never both run, and nothing moves until the learner asks - that is
    its answer to `prefers-reduced-motion` too (nothing in its CSS
    animates). Role `application`, named "Spiel mit 20 × 15 Feldern"
    (`gameTitle`), described by `gamePlay` and `gameKeys`; the grid and
    the veil are `aria-hidden`. A polite live region inside
    (`.game-say`) says a changed status at most every 1.5 s, the end of a
    round and errors - never every tick (Snake sets the same status every
    round). `#runStatus` reads a game by its name, not its emoji
    (`App#brief_output`, `#picture_words`). `data-state` (paused, playing,
    over, error) and `data-over` are there for the tests.
  - **The time limit belongs to the running game.** A tick runs from the
    event loop, where no ▶ is running, so an endless loop in `every` would
    freeze the page for good. `GameGuard` (main.rb) is `AutoRun`'s
    mechanism - TracePoint `:line, :b_call, :c_call`, the clock read
    every 128 events, `AutoRun::Stopped` on the next event in the
    learner's file once it is late - switched on when the game starts running ("f:1" from game.js)
    and off when it stops ("f:0"); a step only moves the 1 s deadline
    (`GAME_TICK_LIMIT`, the message `gameTooLong`). Enabling a TracePoint
    per step instead costs 4-6 ms a step in ruby.wasm (CRuby
    re-instruments every loaded iseq); this way a Snake step costs ~2.3 ms
    with the guard and ~1 ms without (measurements in the experiment's
    NOTES).
  - **Keep game.rb's internals event-light**: under the guard the cost is
    TracePoint events, so no Ruby block per cell in what runs every tick
    (`clear` walks a Hash of the filled cells; `free_cells` walks all of
    them, but only when called).
  - **What stops a game**: a re-run of its cell (`dispose_games(idx)` in
    `run_cell`), another lesson or a reset (`sync_state`), game.js itself
    once its node has left the page, game over, an error in a tick (shown
    under the grid with its line), the time limit. A restart (click or
    Space after game over) runs the setup block again and empties what
    the last round left on the page. Each mount keeps the closure behind
    its JS function alive, as `show_letter` and `show_three` do.
  - **Checks play copies, under a time limit**: `games` holds
    `ChunkyGame#fresh` copies (the setup block once more), so a check's
    `press`/`advance` leaves the game below the cell at its start;
    `advance` runs every tick, uncapped. The check runs the learner's
    ticks at once, so `check_exercise` wraps it in
    `AutoRun.with_time_limit` (2 s) when there are games - without it an
    endless loop in a tick of the exercise cell froze the page. `puts` in
    a tick goes into a log under the grid.
  - The workshop takes the same path (the guard watches `Workshop.paths`)
    but has not been tried. The companion gem's `show_game` raises NotHere
    (a game on a computer: ruby2d or gosu, its message says).
- **ruby2d** (§6l, lesson `ruby2d`): a ruby2d window is a game to the page -
  `show` hands a `Ruby2D::Page::Runner` to `add_game`, `mount_game` sees
  `canvas?` and gives game.js `canvas: true` (a `<canvas>` instead of the
  grid, the `r2d*` labels, no restart after `close`). Everything above
  holds for it: focus, pause, the guard, stop on re-run and lesson change.
- **Step through a cell, ⏯** (`step_recorder.rb` + `stepper.js`, from
  `experiments/02-time-travel-tracer`; lessons with `"stepper": true`, §3).
  ⏯ sends `ChunkyBridge.step(idx)`: the same run as ▶ (`chunky:run` with
  `step: true`, `run_cell(idx, step: true)`), with the eval wrapped in
  `StepRecorder#run`. After the output is written, `show_steps` hands the
  trace to `ChunkyBridge.steps(idx, json)`; bridge.js parses it (never
  PicoRuby) and `ChunkyStepper.show` puts the stepper on top of
  `#cell-out-<idx>`, above the run's own output: the fox's sentence ("Zeile
  2 ist dran - zum 3. Mal."), the frames (the cell, a method with its
  arguments, a block with its pass; a value that changed in yellow, one
  from an earlier cell with ⟲), the output so far, ⏮ ◀ slider ▶ ⏭, "⏵
  Abspielen". The line about to run is marked in the cell's own editor
  (`addLineClass(.., "background", "step-now")`; `step-call`,
  `step-return`, `step-error` colour it). Its traps:
  - **The recorder is a targeted TracePoint.** A `:script_compiled` hook
    waits for the eval of exactly this code (`eval_script == code`, the
    iseq's path `chunky.rb`) and enables `:line, :call, :return, :b_call,
    :b_return` on that iseq only, which covers its methods and blocks: gems,
    the stdlib, the page's Ruby and **methods an earlier cell defined**
    (same file name) raise no events and are one step. A block given to
    `turtle` is this cell's code, so it is stepped (instance_eval'd or
    not). The eval is the normal one in the lesson's binding, so what the
    cell leaves behind is what ▶ leaves.
  - **A cell of comments only has no event to enable**, and
    `enable(target:)` then raises "can not enable any hooks" - and after
    that no targeted TracePoint in the process sees an event again (CRuby
    4.0.1; found while integrating). `events?` asks the iseqs first; such a
    cell records just its end ("=> nil"). An exercise before the learner
    wrote anything is exactly that.
  - **Hidden variables**: eval hoists every local of the cell (nil before
    its line ran), so a variable shows once it is non-nil, came from an
    earlier cell, or a line assigning it ran (a regex). The locals
    `check_exercise` sets live on in the binding and would show as ⟲ in
    the next cell: `StepRecorder::HIDDEN` lists them, and the test keeps it
    equal to `check_exercise`'s `local_variable_set`s - **add a new check
    local there too**.
  - **Caps**: 600 steps (then the tracing stops and the cell runs on at full
    speed; the stepper says it stopped taking notes), values cut at 60
    characters, big Arrays/Hashes summarised, 5 frames (recursion: the
    innermost), 16 variables; objects with Ruby's own `inspect` get a
    shallow one. Costs in ruby.wasm: about 0.1 ms a step, a Basics cell
    under 10 ms, the cap about 0.25 s with its JSON (the tree in lesson `turtle`
    hits it: ~360 ms per ⏯ there, ~130 ms for the others, two paints
    included). Loaded at boot: 14 KB, ~6 ms to evaluate.
  - **Errors**: a targeted TracePoint never sees `:raise` (it happens in a C
    frame), so the last recorded line becomes the error step, with the
    state as it began; the friendly explanation (above) shows below the
    stepper as on ▶, and the line keeps its `.marker`.
  - **What ends a recording**: any change to the cell's code (the editor's
    `change`, setValue too: a reset), any run of the cell (`clearCellMarks`,
    which `run_cell` calls first), another lesson. **A language change
    keeps it** at its step where the cell's code is the same apart from
    comments (`ChunkyStepper.page`, called by `setState` after the paint:
    en ↔ ja, and German cells whose code is the English one, like
    schleifen's first) and drops it where it is not - the German code has
    other names. The binding is fresh then; the stepper is a recording.
  - **Keyboard and screen readers**: ⏯ is named "Schritt für Schritt
    durch Zelle 2" (`stepCellLabel`, the visible words plus the cell, like
    Run); after it the focus goes to the slider (`settle_cell`,
    `@refocus_step`; back to ⏯ when nothing was recorded), a native range
    input: arrows, Home, End, Page Up/Down; named `stepSlider`, its
    `aria-valuetext` "Schritt 3 von 12". ◀ ▶ ⏮ ⏭ are `aria-disabled` at
    the ends, never `disabled`, so the focus stays on them. A polite live
    region in the stepper says the step's sentence and what changed ("i =
    2") after a move of the learner's - not on ⏵'s ticks, and not on the
    first step (the slider's name and the run's status line are said
    then). `#runStatus` reads the run's output without the stepper
    (`App#brief_output`). ⏵ steps every 0.7 s, every 1.5 s under
    `prefers-reduced-motion`; nothing in the stepper animates. The group
    is named like ⏯.
  - Limits (the experiment's NOTES): steps are lines, not expressions; a
    one-line block shares its line with the statement around it; `_1` and
    `it` cannot be read from a binding; a `while` condition raises no
    event after its first pass; no object identity (that is
    `show_objects`). Not in the workshop: only the open file would be
    traced (`require_relative`'d files are iseqs of their own).
- CodeMirror cells must not be built while `#app` is `display:none`
  (blank editors after hard reload). Prose `pre/code` CSS stays scoped to
  `.lessonText`, or it bleeds into CodeMirror's internal `<pre>`s.

## 6a. Progress files, a connected folder, the workshop

Nothing is stored on a server - by design. The work stays on the learner's
machine:

- **localStorage** is the working copy, as before. `storage.js` wraps
  `Storage.prototype.setItem/removeItem`, so every `chunky_*` key main.rb
  writes gets a change time (in `chunkysync_times`, which is not synced).
- **Progress file** (every browser): the header button *Fortschritt* opens
  a dialog to download `chunkybacon-progress-<date>.json` and load it again.
  Format: `{format: "chunkybacon-progress", version: 1, entries: {key: {v, t}}}`.
  Loading merges key by key: the newer `t` wins, a removed key (lesson reset)
  travels as `v: null`, `chunky_done` is united. The shell re-renders on the
  `chunky-progress-loaded` event. When localStorage fills up partway (about
  5 MB in Chromium) the entries before that are in, kept and shown, and the
  dialog says the storage is full (`fileFull`, by the rejection's name:
  `QuotaExceededError` - before 2026-12-16 it said "not a progress file");
  anything else that fails is `fileInvalid`.
- **Folder** (Chrome/Edge, File System Access API): *Ordner wählen* picks a
  folder; its handle is kept in IndexedDB. Every change is merged into
  `chunkybacon-progress.json` there (800 ms debounce, flushed when the tab is
  hidden). A write that fails (a full disk, a file that cannot be read) is
  `ChunkyStorage.error()`: the dialog shows *Speichern im Ordner
  fehlgeschlagen: ...* and the button's dot turns orange until a save works
  again; a failed write aborts its stream, so the browser's swap file
  (`.crswap`) does not stay in the folder, and a progress file that cannot
  be read is not written over (`test/progress_test.mjs`, with the failures
  put into the browser's File System API). After a browser restart the permission may need one click
  (*Ordner wieder öffnen*; the button shows an orange dot). **Needs a secure
  context**: https or localhost. The live site is https, so it works there;
  on a plain `http://<ip>` the browser hides the API and the dialog offers
  only the file.
- **An editable tab** of a Pico cell (§6r) is saved under the cell's key
  plus `~<name>`, with the tab's own starter as the fingerprint:
  `chunky_cell_<lang>_<id>_<idx>@<fp>~dechunk.rb`; read-only tabs are never
  saved, a reset removes the tab keys too.
- **A cell's saved code** is the key `chunky_cell_<lang>_<id>_<idx>@<fp>`:
  the cell's index in the lesson and a fingerprint of its starter code
  (`shell/store.rb`: a polynomial hash of the bytes, base 36, at most six
  characters). The kernel's `run_cell` hands the code it runs to the shell
  (`chunkySaveCode(idx, code)`, a callback from `App#wire_events`), which
  files it under the cell on screen; `render_lesson` shows saved code only
  under the key of the cell now at that index, and a reset removes that key.
  So when a lesson's cells change, saved code never shows in another cell: a
  cell whose index or starter changed opens with its starter, and what was
  saved for it before stays in storage, unused. `Store.fingerprint` must
  never change (a test pins it) - that would hide every learner's code.
- Keys from before the fingerprint (`chunky_cell_<lang>_<id>_<idx>`, until
  2026-10) are moved by `Store.migrate_code_keys`, at boot and after a
  progress file or folder was merged in (`chunky-progress-loaded`), so an
  old progress file lands right too: to the fingerprinted key of the cell
  they were saved for, by `Store::LEGACY_MOVES` (id => old index => index
  now, the same in all three languages: the `show_objects` cells, then the
  demo cells added before most exercises, moved them - `arrays` 7 → 16,
  `hashes` 3 → 14, ...). A change that moves code cells again must update
  that table: `node tools/legacy_cell_moves.js` prints it from lessons.js.
  Where both keys exist the newer wins (`chunkysync_times`); the old key is
  removed, so the removal travels and an old copy cannot bring it back. A
  key this course has no code cell for is left alone.
- **A cell that moved inside its lesson keeps its code**
  (`Store.migrate_moved_cells`, in the same run): a fingerprinted key
  whose lesson no longer has that starter at that index, but has exactly
  one code cell with that fingerprint elsewhere, moves to that cell's key
  (the newer wins, the old key is removed, as above). So putting a cell
  into a lesson or taking one out costs no learner their code and needs
  no table; only a cell whose starter text changed opens with its starter
  again. Two cells with the same starter cannot be told apart - such a
  key stays where it is - and a tab's key (`~name`) is left alone. Per
  boot it costs one fingerprint per saved key, and one pass over a lesson
  that has a key out of place. Tests: `test/shell/course_store_view_test.rb`,
  `first_run_test.mjs` (in the real shell).
- **Workshop** (`#werkstatt`, link above the lessons): the learner's own
  programs. Without a folder the files are `chunky_file:<path>` keys (so they
  travel in the progress file); with a folder they are real files in it
  (read in at connect and on window focus; dotfiles, `node_modules`,
  `vendor` and files over 1 MB skipped). The editor is cell 0; main.rb's
  `run_cell` hands the run to `workshop.rb`: project files become
  `SandboxFS.store`, `require_relative` resolves project files, `gets` reads
  the input box, `$0` names the file; afterwards every file the program
  wrote (FileWatch: through SandboxFS or onto the real filesystem) and every
  deletion go back through `workspaceWrite`/`workspaceDelete`, and the
  lesson's demo files return. A run saves the open file. Files can be
  renamed (✎; without an extension typed, the old one stays).
- **Pictures, PDFs and sounds** (png, jpg, gif, webp, pdf, wav - the same
  list in `workshop.rb`, `storage.js` and `shell/workspace.rb`): kept as `data:`
  URLs in localStorage and in a run's snapshot, as real binary files in a
  connected folder; up to 1 MB, bigger ones stay downloads. A run gets their
  bytes in `SandboxFS` *and* as real files (so `File.binread`, ChunkyPNG's
  `from_file` and Prawn's `image` find them). The ones a run writes are
  previewed below the editor (unless the program called
  `show_image`/`show_pdf`/`show_audio` for the same bytes), and selecting one in the file
  list shows it in place of the editor - a picture from its data: URL (tiny
  ones pixelated at 160 px), a PDF in the browser's viewer and a WAV in a
  player named after the file, both from a Blob URL
  (`ChunkyBridge.objectUrl`, released when the preview goes). The editor
  never holds a picture's data: URL: saving, a run's save and a change from
  storage leave a previewed file alone.
- **SQLite databases** (db, sqlite, sqlite3 - `application/vnd.sqlite3`) are
  binary files the same way: `BINARY_TYPES` in `storage.js` and
  `workshop.rb` (its `PREVIEW_TYPES` stay pictures and PDFs, so a database
  is kept, not previewed after a run), allowed as uploads in
  `shell/workspace.rb`. Selected in the file list, a database shows a short
  card in place of the editor (`.ws-database`, the `wsDatabase` string with
  its size). How a program reads and writes one: §6f.
- Dev on this machine: serve on localhost (127.0.0.1 counts), where the
  folder API is available. `test/progress_test.mjs` drives the folder through
  the origin-private file system (same API, no native picker).

## 6b. Live runs

A cell runs by itself a second after the last key (`⚡ Live` beside ▶). The
shell does the timing, the kernel the guarding:

- **Shell** (`shell/app.rb`, *live runs*): index.html's `initCell` calls
  `window.chunkyEdited(idx)` on every change that is not `setValue` (the
  page's own); `edited` waits `LIVE_DELAY_MS` in a Task and asks
  `ChunkyBridge.autorun(idx)` - only for the latest key (`@live_gen`), on
  the page it was typed on (`@view_gen`), while the cell is idle, the
  switch on and the cell quick. `autorun` never queues: while CRuby loads,
  typing is just typing. A run (live or ▶) over `LIVE_SLOW` (0.3 s) pauses
  that cell's live runs until a quick ▶ run (the switch is struck through) -
  measured without installing and loading gems (`chunky:ran`'s `own`, from
  `AutoRun.library_time`), which a cell's first run does once.
  A live result is quiet: no shake, no reveal, no run time, no bubble - only
  a pass that is new (`@last_outcome`) cheers and marks the lesson done.
  Switches: `chunkyui_live` (lessons, on unless "off") and
  `chunkyui_live_ws` (workshop, off unless "on"); view settings, not synced.
- **A lesson without live runs**: `"live": false` on a lesson in
  `lessons.js` (the music lesson, 37: its sample loops take a second and
  more under the tracing, so every cell would be stopped). The shell's
  `live?` is false there (`App#lesson_live?`, `Course#live?`), so no key
  asks for a run; the switch stays in every toolbar, off, struck through,
  `aria-disabled` rather than `disabled` (it stays focusable, so its title,
  `liveLesson`, is read), and a click has Chunky say why and puts it in
  `#runStatus` - the page's own switch is left as it was. The kernel
  answers a live run in such a lesson with `skipped` too (`run_cell`).
- **Kernel** (`run_cell(idx, auto: true)`, `autorun.rb`): the code is stored
  as on ▶, then `AutoRun.runnable?` - it must compile (with the binding's
  locals declared, so `x /2` parses as on ▶), and IRB cells and loops that
  raise no TracePoint event (`while true; end`, `while true do x = 1 end`,
  one-line modifier loops) are
  refused outright → outcome `skipped`, output untouched. The run is a
  **rehearsal**: after the run - and after the exercise's check, which may
  read what it wrote (`end_rehearsal` in `finish_cell_run`) - a lesson's
  `SandboxFS` store is restored and files it wrote on the real filesystem
  are deleted (`AutoRun.take_back`); in the workshop nothing goes back to
  the project (`workspaceWrite`/`workshopAfterRun` are skipped). Its output,
  previews and downloads still show. **No downloads**: `install_gem` of a
  gem neither installed nor cached, the Net::HTTP transport and a write to
  a SQLite database opened before the live run (§6f) and importing a
  Python module Python has not imported yet (§6d) raise
  `AutoRun::NeedsRun` (outcome `needs`, a hint to press ▶); `require`
  auto-installs cached gems only. **A time limit**:
  `AutoRun.with_time_limit` (TracePoint `:line`, `:b_call`, `:c_call`, the
  clock read every 128 events) raises `AutoRun::Stopped` after `LIMIT`
  (1 s), but only on a line of the learner's own file(s) - never inside a
  gem being loaded or the app (outcome `stopped`, a hint). The sample and
  the stop are apart (`@late`): tied together - "every 128th event, if it
  is the learner's" - `loop { }`, two events a round (its block, a line in
  `<internal:kernel>`), was never stopped when the events before it had
  the wrong parity; a live run earlier on the page was enough to freeze a
  game for good (found 2026-10-06 with the ruby2d lesson;
  `autorun_test.rb` runs `loop { }` after four prefixes). Installing a
  cached gem and every `require` run untraced and off the clock
  (`AutoRun.untraced` moves the deadline by their time). Both exceptions
  descend from `Exception`, so `rescue => e` in learner code cannot swallow
  them. The output gets `.is-rehearsal` (errors fainter, an explained error
  as its headline only, §6); no line is marked.
- **▶ has a time limit too** (added 2026-12-20): the page runs Ruby on its
  only thread, so code that never ends froze the tab for good. Now ▶, each
  cell above that ▶ runs first, an exercise's check and its feedback
  conditions stop after `AutoRun::RUN_LIMIT` (10 s) of the learner's own
  code (`ChunkyApp#run_limited` → `AutoRun.with_run_limit`, raising
  `AutoRun::TooLong`, a `Stopped`): outcome `error`, the line marked, the
  hint `runTooLong` and the friendly `endless_loop` explanation; a stopped
  check fails with `checkTooLong` as its feedback. It cannot cost what a
  live run's watch costs - in ruby.wasm each TracePoint event takes about
  1.6 µs, 40× a tight loop's round - so it watches only the learner's
  compiled code: a `:script_compiled` TracePoint catches each piece compiled
  from an own file and a TracePoint per piece listens to its `:line`
  events (`enable(target:)`), gems and the page run untouched. Pieces stay
  in `AutoRun.learned` (newest 300), so a method from an earlier cell is
  watched when a later one calls it. A loop whose round has no line event
  (`i += 1 while i < 9`) or a block without a line (`loop { }`) - found in
  the compiled code, `AutoRun.loop_kind` → `:calls` - switches on the
  slower watch of every call (`with_time_limit`'s) from the moment it runs.
  A loop with neither a line nor a call in its round (`while true do x = 1
  end`) could not be stopped at all: `evaluate` does not start it
  (`AutoRun.silent_loop?` → `SilentLoop`, hint `runSilentLoop`). No cell or
  solution of the course is such a loop (checked 2026-12-20); measured in
  the page, the lessons' demo cells run a few ms slower (lebensspiel 10 →
  42 ms), a micro-benchmark of 300 000 rounds up to 40×.
- **Games** (`show_game`, §6): a live run mounts the game, paused, and
  never starts it - it runs only with the focus, which the editor keeps -
  so the Snake lesson keeps its live runs, and so does the ruby2d lesson
  (§6l): its windows are games to the page. The exercise's check plays a
  copy of the game, under its own time limit, on a live run too.
- **The cells above** that have not run yet are rehearsed with the cell,
  inside its time limit; when one of them would install a gem, fetch or
  import, the cell runs alone and says which wait for ▶ (§6p).
- **⏯ never runs live**: a live run is never recorded (`run_cell` ignores
  `step` with `auto`, and the shell asks for live runs from keys only). A
  key in a stepped cell ends its recording at once, before the live run a
  second later, which then writes its output without a stepper. Recording
  on every pause would cost up to 0.25 s a run (the cap), and the line
  numbers of a half-typed cell move under the slider.
- **▶ has its own, longer limit** (`with_run_limit`, RUN_LIMIT seconds, see
  "▶ has a time limit too" above). Loops that raise no TracePoint event are
  refused before they start (`silent_loop?`, and for code an `eval`
  compiles while running, the `:script_compiled` hook). Still outside every
  limit: a Processing sketch's `draw`, called frame by frame from
  processing.js. An endless loop that raises no event and that `runnable?`
  and `silent_loop?` do not recognise would hang the page - add its shape
  there (to probe a shape, run it in a child process with a timeout: an
  event-less loop hangs the tracing parent too).

## 6b2. Knobs and playgrounds (`knobs.js`)

A demo cell can have controls that change its code while it runs, in the
manner of Josh Comeau's CSS articles - but the learner sees *which* value
in the code each of them changes. Added 2026-12-23 to `strings`, `wenn`,
`schleifen`, `muster`, `bereiche`, `formatieren`, `geheimschrift`,
`brueche`, `knobeln` and `turtle`.

```json
{ "t": "c", "code": "height = 5\n...", "alone": true,
  "knobs": [ { "name": "height", "min": 1, "max": 15 } ] }
```

- **A knob belongs to one variable**: `knobs.js` looks for the first line
  `name = <a plain value>` (a comment may follow) and writes the new value
  there. The label is the variable's name, so a knob needs no translation;
  `de` has its own names, the other languages en's. Kinds: a slider (`min`,
  `max`, `step`, 1 unless given; a decimal step writes Floats, `38.0`),
  `"type": "color"` (`"#rrggbb"`) and `"type": "text"` (a string in double
  quotes; `"`, `\` and `#` are dropped, so it stays one).
- **The code is the truth**: typing moves the slider; a line without a plain
  value (`height = 2 + 2`) switches the knob off, `ui.knobLost` as its
  title. The value is marked in the editor (`.knob-mark`, `mark.knob`:
  `clearCellMarks` leaves it). A knob's change has CodeMirror's origin
  `+knob`: one drag is one undo step, and `initCell` does not count it as
  typing.
- **Runs**: `window.chunkyTurned(idx, done)` → `App#turned`, a live run (§6b)
  at once, whatever the ⚡ switch says. One at a time: what is turned
  during a run, or while CRuby, Python or SQLite loads (`chunky:load-over`
  from bridge.js), runs afterwards with the code as it is then
  (`@knob_due`). A slow cell (`LIVE_SLOW`) runs only when the knob is
  let go (`done`). Letting go also puts the result in `#runStatus`; other
  live runs stay silent.
- **`"playground": true`**: controls on top, then the output and the code,
  side by side where the lesson has 52rem (`@container lesson`), wider than
  the text column. The controls come first so that nothing moves under the
  pointer when the output grows. It runs once by itself when it scrolls into
  view (IntersectionObserver) and after ↺, so it must not give away the
  answer to a question asked before it. Ordinary knob cells wait for the
  learner, as a prediction above them needs.
- **`"alone": true`**: the cell needs nothing from the cells above, so its
  live runs do not rehearse them (§6p) - with them the tree of `turtle` was
  over `LIVE_SLOW`. ▶ still runs them. Leave it off where a cell uses a
  method from above (`geheimschrift`).
- **Speed** (headless Chromium in a container, 2026-12-23): the spiral of
  `turtle` and its tree at depth 5 take about 90-150 ms a run, half of it
  the live run's trace over `Turtle#to_svg`. Drawing outside the trace
  (`AutoRun.untraced`) was tried and dropped: the picture calls methods of
  what the learner put into the Turtle, and an endless one must be stopped.
- `save_code` no longer stores the untouched starter of a cell with nothing
  saved: a playground runs by itself, and every write reaches the folder.
- **Not possible** in a lesson with `"live": false` or another engine.
- **Tests**: `test/knobs_test.rb` (every knob finds its value in every
  language, `alone` cells run alone at both ends of each slider),
  `test/shell/live_test.rb`, `test/knobs_test.mjs` (browser).

## 6c. Offline mode

The progress dialog's *Offline lernen* keeps the whole course on the device
(~117 MB stored, up to ~77 MB to download; Pyodide is 52 / 45 of it): the course then opens and runs
without a connection. **Off until the learner turns it on** - before that
no service worker is registered and nothing changes. The choice is
`chunkyui_offline` (a view setting, not synced).

- **Python is a checkbox** ("Python mitnehmen", ticked by default; ~52 MB):
  `chunkyui_offline_python` = `off` leaves `assets/pyodide/` out.
  `offline.js` sends the choice with every refresh (`{ python }`), `sw.js`
  filters the list by it (`PYTHON`), so a change takes effect at once and the
  next index drops the files (a change during a download queues another
  one). A page from a copy without Python does not try to load it
  (`ensurePython` stops at once) and a PyCall cell says why (`pythonOffline`).

- **Online nothing changes.** `html/sw.js` sends every request to the
  network as before - a deploy is seen on the next load, just as without it.
  The copy only answers when the network does not (an error, a 5xx from a
  proxy whose server is down, or a page taking over 6 s). A page that came
  from the copy takes every file from it, so it is one version throughout.
- **The copy** is the files in `html/offline-files.txt` plus the page as
  `./` answers it (with the server: the permalink page, so `/de/methoden`
  works offline too). After an online visit, once the kernel is up, the
  worker checks it (at most every 10 minutes): a HEAD per file, and only
  files whose ETag/Last-Modified changed are fetched (no validator, as with
  the server's page: a SHA-256 of the body). A new copy counts only once
  complete and a second check saw no deploy meanwhile; one Cache Storage
  entry per file version, `__offline__/index.json` names the current ones -
  writing it is the switch. An interrupted download resumes where it was.
- **No build step for edits**: an edited file has a new ETag. **Adding,
  renaming or deleting a file under `html/`** needs `ruby
  tools/offline_files.rb` (`--check` says whether the list is current). A
  file missing from the list is simply not offline; a listed file that is
  gone is skipped.
- **Synchronous XHR does not pass a service worker in Chrome**, and the
  kernel fetches gems that way (`fetch*Sync` in index.html). So `sw.js`
  marks a page it serves from the copy (`<meta name="chunky-offline-copy">`),
  `offline.js` then reads the gem cache and the `.rb` files the kernel
  fetches on demand (`shoes_dom.rb`, `numo_narray.rb`, `processing.rb`,
  `herb_bridge.rb`, `ruby2d.rb` with `assets/ruby2d/ruby2d.rb`, the three `friendly_errors*.rb`) into memory before the kernel starts (`bridge.js` waits for
  `ChunkyOffline.kernelReady()`), and the sync helpers answer from there. A
  new file the kernel fetches synchronously must be added there too.
- **What needs the internet says so**: a gem not in the cache
  (`gemOffline`), `Net::HTTP` ("this page is offline"); `/api`, the bridges
  and the webhook are never answered from the copy.
- Tests: `test/offline_test.mjs` (Chromium, `BROWSER=firefox|webkit`; with
  the server on 8012 it also opens a permalink offline). Playwright's
  offline switch does not reach a service worker in Firefox, so the test
  puts a proxy in front of `BASE` and takes that down instead. To look at it
  in a browser: DevTools → Application → Service workers / Cache storage.

## 6c2. Ruby kept between visits (`ruby_wasm.js`)

Without offline mode, too, a visitor downloads CRuby's `ruby+stdlib.wasm`
(10 MB gzipped, 32 MB in memory) once, not on every visit:

- **Cache Storage, not the HTTP cache.** nginx sends no `Cache-Control` for
  the wasm, and a browser's HTTP cache often does not keep a file this big
  at all (measured in Chrome 156: even `cache: "force-cache"` downloaded all
  10 MB again). `html/ruby_wasm.js` keeps it in the cache
  `chunky-ruby-wasm-1` under `ruby+stdlib.wasm`.
- **Checked every time.** A copy goes out with its ETag/Last-Modified as
  `If-None-Match`/`If-Modified-Since` (`cache: "no-store"`, so the request
  reaches the server): a 304 of ~300 bytes uses the copy, a 200 replaces
  it. So after a deploy the new Ruby comes at once and never meets an old
  `main.rb`. No answer at all (offline) uses the copy.
- **Started with the page.** index.html loads `ruby_wasm.js` `async` with
  `data-start="now"`: the request goes out at ~0.7 s (low priority, the
  shell's files first) instead of when the shell is up (~1.6 s). The loader
  (`browser.script.iife.js`, patched by `tools/update_ruby_wasm.rb`) takes
  that same download through `chunkyRubyWasm.response()`; without
  `ruby_wasm.js` (the embed) it is a plain `fetch` as before.
- **The landing page fills it.** welcome.html loads it `defer` with
  `data-start="idle"`: once the page has loaded and is idle, the wasm goes
  into the cache without being kept in memory, so "Begin with lesson 1"
  finds Ruby there. Not with Save-Data on or on a 2G connection.
- Test: `test/ruby_wasm_test.mjs` (landing page → cache, the course's 304,
  the copy when the wasm gets no answer, a new ETag replacing the copy). In
  a browser: DevTools → Application → Cache storage → chunky-ruby-wasm-1.

## 6d. The 📦 Program button (lesson `spinel`: Windows and Linux programs)

The Spinel lesson (45, §6n) compiles to WebAssembly and runs the result in
the page. Its cells also have a 📦 Program button: the cell's Ruby becomes a
standalone **Windows `.exe`** or **Linux x86_64** program (static, musl),
built inside the tab - nothing is uploaded. The lesson's cells are plain Ruby
(`"spinel": true` in lessons.js: `main.rb` runs each as `spinel(its code)`,
so there is no heredoc to write), and the button builds the cell as it
stands; a cell that still hands its program to `spinel <<~RUBY ... RUBY`
gets the program inside built. **Only lesson `spinel`** has the button (`compile.js`
looks for the active lesson id `spinel`; the IRB cell has none), and the
lesson explains it in three cells after the IRB cell, the middle one a plain
program to try it on.

- `html/compile/compile.js` (plain JS, loaded by `index.html`) adds the
  button to the cells' `.cell-toolbar` as the lesson is drawn (a
  MutationObserver on `#lessonBody`) and talks to `html/compile/worker.js`. The three languages'
  texts are at the top of `compile.js`.
- The worker runs three WebAssembly programs in turn: **Spinel**
  ([matz/spinel](https://github.com/matz/spinel), built with wasi-sdk; Ruby
  to C, run through `compile/wasi-shim/`, a vendored
  `@bjorn3/browser_wasi_shim` 0.4.2), then **clang 20** (`-cc1`, x86 backend)
  and **lld 20** (`ld.lld`), both built from LLVM with Emscripten.
  `pkg/{win,linux}.tar.gz` hold, per target, Spinel's runtime archive (built
  for it), its headers, mingw-w64 (UCRT) or musl and the libraries of the
  link line; `res` is clang's own headers; `spinel` is the Ruby part of
  Spinel's core library. They are unpacked into the wasm file systems.
- **The toolchain is built on a laptop, never on the host** (about 130 MB,
  45 MB over the wire; not in git). `tools/compile/build.sh` builds it into
  `html/compile/toolchain/` (docker, ~30 min, ~10 GB; every step is skipped
  when done, `WORK=` moves the scratch folder) and
  `tools/compile/publish.sh user@host:/path/html/compile/toolchain` copies
  it to the host after checking every file against the hashes in
  `ready.json` (`ready.json` goes last). The deploy hook
  (`tools/after_deploy.sh`) neither builds nor deletes it; a push to `main`
  does not carry it, so publish again whenever `build.sh` made new files.
  **No `toolchain/ready.json`, no button** - a checkout or a host without
  the toolchain is the course as before, and lesson `spinel`'s own WebAssembly
  programs do not depend on it. The build writes `.gz` beside every wasm
  file for nginx's `gzip_static`.
- **Pins** (`tools/compile/build.sh`, `Dockerfile`, `build-llvm.sh`): Spinel
  by full commit, LLVM by the commit its tag points to, wasi-sdk and
  llvm-mingw by the SHA-256 of their release tarball, the Alpine image and
  the Ubuntu base image by digest, emsdk by commit and Emscripten by
  version (emsdk brings its own node; no nvm). Alpine's musl/libgcc files
  are checked against recorded hashes, because an image digest does not pin
  `apk`. A changed upstream stops the build with a message; to update a pin,
  change version and hash together after reading what changed. Not pinned:
  Ubuntu's apt packages in the builder image, and what emsdk downloads
  (it checks its own archives). `toolchain/ready.json` lists the SHA-256 of
  every shipped file; the wasm files themselves are not bit-for-bit
  reproducible. The vendored shim's provenance is in
  `html/compile/wasi-shim/NOTICE.md`.
- The toolchain is **not** part of the offline copy (`tools/offline_files.rb`
  skips `compile/toolchain/`): offline, the button reports an error.
- Traps: `Emscripten`'s `callMain` mutates the array it is given (pass a
  copy); the wasm lld has no zlib, so every ELF input must be stripped of
  compressed debug sections (build.sh does); Spinel-wasm finds its
  `builtins/` through `argv[0]`, so the worker passes `/sp/bin/spinel`; the
  mingw headers are trimmed to what Spinel's C includes - a program whose
  generated C needs more (FFI) fails to compile and shows clang's message.
- Limits: Spinel compiles part of Ruby (docs/limitations.md in its repo);
  the page's helpers (`show_image` ...) do not exist in a program; a cell is
  built alone, so no `require_relative`.
  The Windows port of Spinel is community-maintained.
- Verified: Hello World-class programs (class, Range, Hash, blocks) built in
  Chromium; the Linux binary runs, the `.exe` runs under Wine with the same
  output as Spinel on the host.

## 6q. The OCRAN lesson

The `ocran` lesson (after `scarpe`) packs a program into an .exe with
[OCRAN](https://github.com/largo/ocran). OCRAN cannot run in a browser (it
packs the Ruby installed on the building machine), so the cells practise
what the program itself must do, and the last cell writes the finished
program and its data file for download, to build at home:

- `unless defined?(Ocran)`: OCRAN runs the script once while building, with
  the constant defined. A cell defines `Ocran`, shows the main program stay
  quiet, and removes the constant again (`Object.send(:remove_const, ...)`)
  - it would otherwise outlive the lesson, as top-level constants do.
- `ENV["OCRAN_EXECUTABLE"]`: the .exe unpacks the script to a temporary
  folder, so `__dir__` is not where the .exe is. A cell sets the variable by
  hand and deletes it again. Paths use `/`: ruby.wasm's `File.dirname` is
  POSIX and does not split at `\` (Ruby on Windows takes both).
- The exercise's check sets and deletes `OCRAN_EXECUTABLE` itself
  (`D:/Apps/ImbissApp.exe`).
- The downloadable program was run with a real Ruby (plain, with
  `OCRAN_EXECUTABLE` pointing elsewhere, and with `Ocran` defined); the .exe
  itself was not built here.

## 6t. The JRuby lesson (`jruby`)

Lesson `jruby` (section "side trips", after `spinel`) runs its cells on
**JRuby 10.1**, compiled from Java to JavaScript by TeaVM
([Largo/jruby-teavm](https://github.com/Largo/jruby-teavm) at its public
commit 730d53b plus `tools/jruby-teavm-lesson.patch`, a lesson build: json
ext + jackson-core + ZXing + `lesson.Quakes` + atomics, and the Ruboto
lesson's Android stand-ins (§6u), and a fix of TeaVM's ReferenceQueue
typing (below); pins and the rebuild recipe in `tools/jruby.json`), in a
Web Worker - the PicoRuby lesson's
pattern (§6m). The patch is the complete source of the changes (JRuby is
GPL/EPL): `git am` on 730d53b gives the tree pinned in `tools/jruby.json`,
whose build gives the pinned `jruby.js` bit for bit (`stdlib.zip`: the same
entries, other zip timestamps). `vendor_jruby.rb` serves it next to
`jruby.js`. A new build means: commit in jruby-teavm (the builder's
local branch `ruboto-sim` holds the three commits), a new patch
(`git format-patch 730d53b..HEAD --stdout`), new pins, and both lessons'
browser tests:

- **The reference-queue fix** (third commit of the patch,
  `teavm-plugin/.../JavaIntegrationPlugin.java`, `QueuedReferences`):
  TeaVM 0.16.0's `WeakReferenceDependencyListener` makes a new dependency
  node for every method and connects the queue argument, not the
  reference, so to TeaVM `ReferenceQueue.poll()` returns nothing, and a
  method only ever called on polled references is left out of its class.
  JRuby's proxy cache (`ObjectProxyCache.Segment.expunge`) calls
  `EntryRef.hash()` so: after a JS garbage collection with Java proxies in
  the cache, the next run failed with `TypeError: d.bfq is not a function`
  - 29 of 30 runs of 2000 singleton-classed Java objects with idle gaps,
  about one Ruboto app start in four. Our listener connects every
  reference made with a queue to what `poll()`/`remove()` return: 0 of 30.
  Worth reporting to TeaVM; Largo/jruby-teavm's main has the bug too.
- `jruby_lab.js` (page): `ensureJRuby` (the shell calls it when the lesson
  opens - never elsewhere; ~7 MB the first time), a queue of runs, the
  `.jruby-status` line (it says "stopped" once a run past the limit or a
  reset ended the worker), a 60 s limit that ends the worker (JRuby cannot
  be interrupted), `chunky:jruby` answers. An output of half blocks only
  (the ZXing QR code) is drawn as an SVG of square modules
  (`JRubyCells.blocks_svg`), the text hidden next to it: as text, the rows
  depend on the font's block glyphs, and the QR code did not scan. `jruby_worker.js` boots `jruby.js`,
  mounts `stdlib.zip` and `data/quakes.zip` (at `/data`), evaluates
  `jruby_lab.rb` (one binding for all cells; the answer behind `\u0001`).
- `main.rb` (`start_jruby_run`, `jruby_answer`): the cells above that the
  worker's binding has not run go along and run first, quietly. CRuby
  checks the syntax first (its messages are the course's). A cell with
  `"on": "cruby"` runs on the page's ruby.wasm instead, on the same USGS
  file (`JRubyCells.load_data` writes it into the sandbox's FS) - the
  side-by-side of the parse. Each output gets a badge: which Ruby, how long.
- The exercise's check runs in CRuby; it also calls the learner's method
  there with magnitudes 4.5 and 6 (622 and 13 quakes in the snapshot), so a
  hard-coded 173 or an ignored parameter fails. Code that uses Java cannot
  run on CRuby (a NameError): it is checked by its answer for 5 only. When
  the check passes, CRuby runs the learner's code too and says whether both
  Rubies agree - or, for Java code, that CRuby has no Java.
- No live runs (`"live": false`): a stopped run costs a 3 s reboot.
- Numbers in the text are measured, never claimed: browser (3 boots × 3
  runs, headless Chromium, idle 8-core box) and desktop (JRuby 10.1.2 on
  Java 21 vs CRuby 4.0.6, 20 runs; startup 5, Jackson 8; JRuby's warm-up
  runs quoted apart). In the browser ruby.wasm is faster at
  everything; the lesson says so. The lesson text was generated from those
  results by `jruby-lesson-lab/builder/gen_lesson.rb` on the Hetzner box
  (`results/*.json` there); edit lessons.js by hand from now on, or rerun it.
- The data: USGS "all earthquakes, past month", a snapshot of 2026-10-17
  in git (`tools/jruby-data/`, public domain) - the feed changes every
  minute, and the text quotes 10,224 quakes and 173 of magnitude 5+.

**The Swing bonus** (CheerpJ): a card with a preview image and a button. The
click (handled in `jruby_lab.js`) puts `jruby_swing.html` into an iframe:
JRuby 9.4.15 (Ruby 3.1, interpreted) on CheerpJ 4.3 - a JVM in
WebAssembly, which needs the main thread and a page of its own. It boots,
then loads Glimmer and builds one hidden window (the first real window then
takes ~1 s instead of 5-7 s), and offers five cells: the fox with data
binding, feeding it from Ruby, a Celsius converter, a JFreeChart pie from a
Hash, FlatLaf's dark mode. Measured: ~27 s to ready on the idle box (JRuby
14-15 s, Glimmer 12-13 s), ~40 MB. CheerpJ's runtime comes from
`cjrtnc.leaningtech.com` only (it cannot be self-hosted; offline, the frame
says so); its Community License (fine for this open-source course) puts a
banner into the bottom 50 px of the display. The jars are ours,
`html/assets/jruby-swing/`, served without gzip, with ranges (nginx `\.jar$`).
The iframe posts its height (`{chunkySwing: "height"}`).

**Deploy.** Neither folder is in git. `tools/after_deploy.sh` runs
`tools/vendor_jruby.rb` and `tools/vendor_jruby_swing.rb`; both check
SHA-256 pins and are no-ops while current. Their sources on the host:
TeaVM's `jruby.js`/`stdlib.zip` and the two jruby-cheerpj jars from
`.cache/jruby/` and `.cache/jruby-swing/` - stocked once by hand:

    ruby tools/vendor_jruby.rb --from <jruby-teavm checkout, dist/ built as tools/jruby.json says>
    ruby tools/vendor_jruby_swing.rb --from <Largo/jruby-cheerpj checkout after ./run.sh prepare>

(the Maven Central jars are downloaded and checked by the tool itself).
A failure there leaves the rest of the course as it is, but makes
`after_deploy.sh` fail (status 3 when Spinel was fine): the hook keeps its
retry marker and runs it again every round, so stocking `.cache/` later is
enough - no commit needed. While it fails, the hook does not publish to
chunkybacon.idogawa.com either (it publishes after a success only).

**Before main gets this lesson** (not done yet - both are on the live host,
outside the repo):

1. Stock the live checkout's cache once (as root on the Hetzner box):

       cd /root/workspace/web/sites/chunkybacon
       ruby tools/vendor_jruby.rb --from <jruby-teavm checkout: 730d53b + the patch, built>
       ruby tools/vendor_jruby_swing.rb --from <Largo/jruby-cheerpj 6e134ab after ./run.sh prepare>

   (on the Hetzner box the builds are in
   `/root/workspace/jruby-lesson-lab/rebuild` - the fresh clone + patch
   whose `dist/jruby.js` is the pinned one; `builder/teavm-src` and
   `builder/teavm-ruboto` hold older or incremental builds that do not
   match the pin - and `/root/workspace/jruby-cheerpj`). Done for the
   current pin: the live `.cache/jruby/` holds it (the JRuby lesson's
   first build kept as `jruby.js.before-ruboto`).
2. Have `/usr/local/sbin/chunkybacon-deploy` publish both folders to the
   server behind chunkybacon.idogawa.com, as it does `html/assets/spinel/`
   (that 1-core server never builds or fetches anything heavy, and its own
   hook does not run `after_deploy.sh`) - in `after_deploy()`, call this
   after `publish_spinel`:

       publish_jruby() {
         for dir in jruby jruby-swing; do
           rsync -a --delete --delay-updates -e "ssh -4 -o BatchMode=yes -o ConnectTimeout=30" \
             "html/assets/$dir/" \
             "idogawa.dev:/home/dockeruser/workspace/chunkybacon.idogawa.com/html/assets/$dir/" ||
             { echo "rsync of html/assets/$dir/ to idogawa.dev failed" >&2; return 1; }
         done
         echo "jruby published to chunkybacon.idogawa.com"
       }
       # if sh tools/after_deploy.sh && publish_spinel && publish_jruby; then

   (~73 MB the first time, then only what changed; the Linode has room.)
   Its nginx needs this repo's `nginx/default.conf` too (the `.jar`,
   `.geojson` and `.patch` locations) - check that it serves them.

Tests: `test/jruby_test.mjs` (Playwright: every demo, the CRuby side,
errors, the exercise, en and de, the bonus on CheerpJ unless
`SKIP_SWING=1`), `test/check_harness.rb` (the exercise's solutions, on
CRuby, with the vendored data).

## 6u. The Ruboto lesson (`ruboto`): Android on a simulated phone

Lesson `ruboto` (side trips, right after `jruby`) teaches Ruboto 2
([Largo/ruboto](https://github.com/Largo/ruboto)): Android apps in Ruby. Its
lesson entry is `"engine": "jruby", "android": true`, so its cells run in the
JRuby lesson's worker (§6t) on the **same `jruby.js`** - nothing more to
download but 0.3 MB of photos. What makes the phone:

- **Android's classes are Java stand-ins compiled into `jruby.js`**
  (`android-src/` in the jruby-teavm patch, listed in its
  `java-classes.txt`): `android.app.Activity`/`AlertDialog`, `android.widget.*`
  (TextView, Button, EditText, CheckBox, Switch, SeekBar, ProgressBar,
  ImageView, LinearLayout, FrameLayout, ScrollView, ListView, Spinner,
  ArrayAdapter, Toast), `android.view.*` (View, ViewGroup + LayoutParams,
  Gravity, Menu/MenuItem), `android.os` (Bundle, Handler, Looper, Build,
  SystemClock), `android.util.Log`, `android.graphics.Color`/`Typeface`,
  SharedPreferences, `android.R`; Ruboto's own `org.ruboto.RubotoActivity`,
  `ScriptInfo`, `RubotoDialog`; the app's `org.ruboto.example.R` (its
  `R.drawable.*` are the photos); and `org.chunkybacon.sim.Device`, the phone:
  a virtual clock with the Handler queue, logcat, toasts, the dialog on
  screen, intents an activity started, preferences, and `snapshot`, the
  screen as JSON. They draw nothing. Real Java means JRuby's real Java
  integration does the Ruboto work: a proc becomes a `View.OnClickListener`,
  `text: 'Hi'` finds `setText`, `ViewGroup::LayoutParams.constants` feed
  Ruboto's symbol table. A class that is not there fails as "not in this
  build's java-classes.txt". `Bundle` is as strict as Android's: `getInt`
  finds only an int, anything else gives the default and Android's
  `W/Bundle ... expected Integer but value was a java.lang.Long` in logcat -
  and JRuby hands a Ruby Integer to `putExtra` as a long, so the lesson
  reads extras with `getLongExtra`. A Ruby Array is no `ArrayList`
  parameter (`java.util.ArrayList.new(array)`), as on desktop JRuby.
- **Ruboto's own Ruby, unchanged**: `html/ruboto_sim/vendor/ruboto/`
  (base, package, activity, widget, toast; `tools/vendor_ruboto.rb`, pinned
  commit in its `COMMIT`, `--check` offline). Only these five: service,
  broadcast receiver, preference need classes the phone has not.
- **`html/ruboto_sim/ruboto_sim.rb`** plays Ruboto's Java side
  (`ScriptLoader`) and Android's activity manager. A cell whose code has
  `class Name` (no superclass) before a `def onCreate` is an activity's
  script (the class must be top-level and hold the `def onCreate`; the
  lines are followed by indentation, so a class nested in it is not taken):
  before it runs, `Name` is set to the **singleton class of a new
  `RubotoActivity`**, so the class body defines its methods on that Java
  object - ScriptLoader's "methods on the meta class" way: `self` is the
  Activity, `Toast.makeText(self, ...)` works, `super` reaches Java. After
  the cell, the first such class is installed: the old app ends without
  callbacks (a reinstall), the phone turns upright, logcat empties, and
  `onCreate`, `onStart`, `onResume`, `onCreateOptionsMenu` run. A new
  instance of that activity (a rotation, the launcher after Back) runs the
  cell's code again, as Ruboto evaluates a script per component - quietly,
  and with Ruboto's symbol table reset to its state after the require
  (`fresh_process`; otherwise widget.rb warns "Overwriting symbol"); the
  cell's other activities are pointed at throwaway components meanwhile
  (they may be running), and a later cell that reopened the class (no
  `onCreate` of its own) is evaluated after it, so its change lasts. A cell
  that fails puts back the constants and scripts it replaced
  (`RubotoSim.rollback`): the running app keeps its good script. The
  other way, `start_ruboto_activity` with a block, gives a plain Ruby class:
  its instance gets `@ruboto_java_instance`, base.rb's `method_missing` does
  the rest (a `super` with no superclass method lands there too). Every
  callback is checked as Android checks it: no `super` in `onCreate`/
  `onStart`/... raises `SuperNotCalledException` with the `def`'s line. An
  exception in a callback crashes the app: logcat gets Android's `FATAL
  EXCEPTION` with the cell's lines, the screen "X has stopped". What the
  app `puts`es goes to logcat as `I/System.out`, line by line in order with
  its `Log.d` lines (`LogcatOut`), also during the cell's first start. A
  boolean callback (`onCreateOptionsMenu`, `onPrepareOptionsMenu`,
  `onOptionsItemSelected`) answering anything but true or false crashes
  the app as Ruboto's generated Java does on a phone (nil: a
  `java.lang.NullPointerException` from unboxing, anything else "failed to
  coerce"); false hides the menu.
  The lifecycle follows Android 14 (`test/ruboto_sim_test.mjs` pins each
  rule): `onSaveInstanceState` after `onStop`, whenever an activity stops
  without finishing (Home, a screen on top, a rotation); Back reaching
  Activity's own `onBackPressed` (no override, or an override's `super`:
  `RubotoActivity#onBackPressed` is redefined in Ruby to set a flag) moves
  the app to the background on its only screen (Android 12+) and ends a
  second screen in Android's order (it pauses, the one below comes back,
  then it stops and is destroyed); `finish()` in `onCreate` goes straight
  to `onDestroy`; "start the next screen, then finish" (a splash) creates
  the next one before the old one stops and ends; a dialog-themed activity
  (`start_ruboto_dialog`) only pauses the one below; an AlertDialog open on
  Home comes back with its activity; a rotation while
  an activity is stopped recreates it when it comes back, with what it
  saved; an activity's dialog dies with it (`E/WindowManager ... leaked
  window`); the menu shows only when `onCreateOptionsMenu` and
  `onPrepareOptionsMenu` answer true; a Spinner reports its first item
  after the first layout.
  `ChunkyLab.run_android` is `ChunkyLab.run` around this (prepare, eval,
  install, the probe); `ChunkyLab.fresh` wipes the phone too.
- **Why the lifecycle is Ruby's**: TeaVM's JRuby cannot generate classes, so
  Java cannot call a Ruby override (`activity.onCreate` from Java runs
  Java's). Ruby calls the callbacks; Java does what it does by itself
  (listeners, the Handler's Runnables, `finish()` and `startActivity()` are
  queued in `Device` and `RubotoSim.settle` acts on them). Desktop JRuby
  10.1 is no test bed for this: a `super` from a singleton method on a Java
  object fails there (`__super$` TypeError); TeaVM's build handles it.
- **The worker** (`jruby_worker.js`): a run with `android: true` loads the
  phone first (once: `ruboto_sim/manifest.txt`'s files written into JRuby's
  file system at `/ruboto`, `require "ruboto_sim"`), answers carry `phone`
  (the screen) and `probe`; `{kind: "phone", event}` is one input -
  `RubotoSim.input`: tap, text, seek, item, select, menu, dialog, back,
  home, launch, rotate, close (the crash dialog), tick - and answers with
  the new screen. Every event carries `ms`, the real time since the last
  screen - now `clock`, the moment on the phone's clock, so two inputs in
  flight do not count the same time twice (`ms`, a delta, still works for
  tests): the phone's clock moves to it first (Runnables due meanwhile run
  before the tap), and `install`, the app it was meant for: an input the
  page sent before a newer run's answer came is ignored.
  `ensureJRuby(true)` queues the phone's load right after the boot (a
  reset keeps it queued; another lesson drops it while it is not sent
  yet). A reset during a tap gives it a second's grace and then a fresh
  binding, instead of ending the worker; after a tap past its limit,
  main.rb forgets which cells above ran (the new worker has none). `jruby_lab.js` queues phone events behind runs
  (`chunkyJRuby.phone`, answer `chunky:phone`) with a limit of 10 s, not
  60 (Android says "isn't responding" after 5); a stopped worker makes
  every phone stale. Once the phone was loaded, another JRuby lesson gets
  a new worker (`ensureJRuby(false)` ends it): Ruboto's `Kernel#method_missing`,
  `View`, `Activity` ... must not leak into the JRuby lesson.
- **The page's phone** (`html/ruboto_phone.js`, loaded by
  `ensureRubotoPhone` for this lesson; CSS at the end of `app.css`, scoped to
  `.rp-screen` because the course's `button:hover` wins otherwise): draws a
  snapshot at 1 dp = 1 CSS px (360 x 640, scaled in a narrow column) -
  LinearLayout as a flexbox (weights, gravity, match/wrap), the app bar with
  its menu, dialogs, toasts one after another (2 s / 3.5 s), the launcher,
  the crash dialog, logcat beside it. One phone is live (the worker has
  one); a later cell's app makes the older phones stale (and `inert`). While
  a Runnable is due, and the page is visible and JRuby idle, the page sends
  ticks, so a slideshow follows real time. A focused text field the app has
  not changed (text, enabled, hint, kind) survives a redraw as it is
  (caret, selection, what is not sent yet), in a dialog too; a replaced one
  never sends its stale text; the keyboard's place is kept by each
  control's key, moves into a dialog or the menu as it opens and back to
  the control that opened it, and Escape closes them (the dialog is modal
  within the screen through `inert`, so no `aria-modal`; the menu is plain
  buttons and closes when the keyboard leaves it); `layout_weight` follows
  Android's measuring (0 dp, n dp, wrap_content, match_parent's inverted
  split); toasts go to a
  live region for screen readers; a ResizeObserver refits the phone (the
  scale stays at 0.7 or more: a narrow page scrolls the slot sideways); the
  photos are fetched when the first phone mounts.
- **The exercise** (`CounterActivity`, keep the count over a rotation):
  its `probe` taps +1 three times, rotates, taps again, through
  `phone` (`RubotoSim::Phone`: `tap`, `type`, `rotate`, `back`, `home`,
  `wait`, `menu`, `texts`, `toasts`, `log`, `app`, `crashed?` - it reads the
  screen with `Device.peek`, which leaves the log lines to the page);
  the check compares the probe's inspect and wants a `def
  onSaveInstanceState` (a global variable also survives a rotation, but not
  the process being killed in the background). Preferences are cleared
  before the check, and after it the app is installed anew, so the
  learner's phone starts at 0, upright.
- **Honest limits**, also in the lesson's box: no XML layouts
  (`setContentView(int)` says so), no Ruby subclasses of Java classes (not
  on a phone either), no camera, sensors, network, threads; this JRuby keeps
  a proc's Java conversion, a phone's makes a new one each time (Ruboto's
  README) - so the lesson keeps `proc.to_java(java.lang.Runnable)` for
  `removeCallbacks`. The 24 MB APK in the text is the debug build of the
  Wear OS reader made with Ruboto on this box (`wear-reader`).
- **The photos**: six NASA images (public domain), resized to 640 px,
  `html/assets/ruboto/drawable/` (in git), credits in
  THIRD_PARTY_NOTICES.md; the fox icon is `assets/chunky.svg`.

Tests: `test/ruboto_test.mjs` (Playwright: every demo app, typing at a
person's pace, the keyboard in dialogs, stale phones, crash,
SuperNotCalled, the exercise, runs with idle gaps, the JRuby lesson
afterwards, German, Japanese, no JavaScript `TypeError` in any run),
`test/ruboto_sim_test.mjs` (the Android rules above, under Node),
`test/check_harness.rb` runs the lesson's cells, starter, `RUBOTO_WRONG`
and solutions on the real `jruby.js` under Node (`test/ruboto_node.mjs`,
300 ms apart: the idle gaps are what exposed the reference-queue bug of
§6t), `ruby tools/vendor_ruboto.rb --check`. Deploy: nothing new - the phone's files are in git, the stand-ins
are in `jruby.js` (§6t's `vendor_jruby.rb` and `publish_jruby`).

## 6v. Rails in the page (lessons `rails` to `rails-through`)

Real Rails 8.1 (railties, actionpack, actionview, activesupport) from the
gem cache, as one file - the shape of Rails' own bug report templates - in
three cells that share the lesson's binding:

1. **Boot**: `install_gem "rails"`, `require "rails"` and
   `"action_controller/railtie"`, the app's folders, then
   `class DinerApp < Rails::Application` (`ImbissApp` in German: the
   Sinatra lesson's app is `Diner`/`Imbiss`, and a class lives as long as
   the page, §3) with `config.root = "/tmp/diner"`,
   `eager_load = false`, `consider_all_requests_local = true` (the error
   page with details, as in development; otherwise a missing route is an
   empty 404) and `logger = Logger.new(STDOUT)` (the `CellStdout` stand-in,
   §5, so the log reaches the cell or the mini browser's log pane).
   `DinerApp.initialize! unless DinerApp.initialized?` - `initialize!` raises the
   second time, and learners run cells again. From the cache: install and
   load 3.5 s, `initialize!` 1.8 s, the first request 0.1 s, then a few
   ms each (Chrome). Live runs: a cached install and the requires are off
   the clock, `initialize!` is one line of the learner's, so the live run
   is "stopped" after it has booted - harmless, and the app cell and the
   exercise then run live in 20 ms (the mini browser follows the typing).
2. **The app**: `config/routes.rb` written with `Rails.application.routes.draw`
   and read with `DinerApp.reload_routes!`, two views written under
   `app/views/diner/`, `DinerController < ActionController::Base` with
   actions that render by convention, `show_browser DinerApp, "/"`.
3. **The route table** from `DinerApp.routes.routes.reject(&:internal)`.

The exercise rewrites `config/routes.rb` with one more route and adds a
second controller (`KitchenController#bacon`, `KuecheController#speck`);
its check uses `mock_get` and `routes.recognize_path`. `test/rails_test.mjs`
runs the lesson in a browser in en and de; the check harness runs it under
CRuby from the same cache (`HARNESS_ONLY=rails`), where `/tmp/diner` is a
real folder.

Traps, each found the hard way:

- **The routes file must exist before `initialize!`** - the boot cell writes
  an empty `Rails.application.routes.draw do end`. Rails records
  `paths["config/routes.rb"].existent` at boot; a file written later is
  unknown to the routes reloader, and the development reloader
  (`config.enable_reloading`, on by default) reloads *all* routes whenever
  a watched file changed - a view rewritten by a re-run of the app cell is
  enough - and then finds none: every path is Rails' welcome page.
  `DinerApp.routes.draw` in a cell instead of the file has the same fate.
- **`app/views` must exist before `initialize!`** too: the controller's
  view paths are `paths["app/views"].existent` when `ActionController::Base`
  loads; a folder made later gives `MissingExactTemplate` for every action.
- **Absolute paths**: `config.root` is `/tmp/diner` because relative paths
  go to the in-memory `SandboxFS` (§5), which Rails' resolvers and
  `Dir.glob` cannot see; `/tmp` is skipped by `FileWatch`, so the app's
  files are not offered as downloads. Under the harness `/tmp/diner` is
  the developer's real `/tmp`.
- **The log of a click** is written after the cell has finished (the mini
  browser loads its first page then): `navigate_browser` catches it for
  the log pane (§6). A Logger made with `$stdout` instead of `STDOUT`
  logs into the boot cell's finished buffer, i.e. nowhere.
- **`SimThread`** (§5) needed `Thread.each_caller_location` (ActiveSupport's
  BacktraceCleaner takes its method object), `Thread::Backtrace`
  (SyntaxErrorProxy) and thread variables; `io/console/size` is a shim
  (`IO.console_size`, the route inspector's terminal width).
- Rails' development error page lists every route and the source of the
  failing frame; it needs `ErrorHighlight.spot` (§5) - without it, the page
  of the error page fails, `ShowExceptions` answers an empty 500.
- tzinfo finds no zoneinfo in wasm and raises `DataSourceNotFound` in
  `initialize!`: `tzinfo-data` is in the cache as an extra dependency of
  tzinfo (`EXTRA_DEPS` in tools/build_gem_cache.rb, manifest.json), 295 KB,
  0.3 s. `config.time_zone = "Bern"` works.
- One `Rails.application` per page: a second lesson would reopen `DinerApp`,
  not make an app of its own (`Rails.app_class` is set once).

**Active Record** (lesson `activerecord`, right after): `require
"active_record"` alone, `establish_connection(adapter: "sqlite3", database:
"diner.db")` on the sqlite3 stand-in (§6f, which gained the gem's 2.x API
for it), `ActiveRecord::Schema.define` with `create_table ... force: true`
(so the cell runs again), a model with a validation, `create!`, `where`,
`order`, `find_by`, `update!`, `errors.full_messages`; the exercise makes a
second table and model. `ActiveRecord::Base.logger = Logger.new(STDOUT)`
puts the SQL under each cell, in Active Record's colours. The database is a
relative path, so it is a `SandboxFS` file and offered as a download under
every cell that wrote it (28 KB), as Sequel's is; with `Rails.root` defined
(the Rails lesson ran first) Active Record expands it to `/tmp/diner/…`,
which works too, without the download. The shell's preload of sql.js looks
for `sqlite3` and `ActiveRecord` in a cell as well as `Sequel`/`SQLite3`
(`App#uses_sqlite?`, the lesson-open scan) - the kernel's `NotReady` path
would also load it, but only after a first run that fails. The lesson is
`BROWSER_ONLY` in the check harness (sql.js is JavaScript) and tested by
`test/rails_test.mjs` in en and de; German names need
`self.table_name = "gerichte"`, because Active Record pluralises English
(`Gericht` → `gerichts`) - the lesson says so. Forms (POST) would need the
mini browser to submit them (it only GETs); `has_many`/`belongs_to` are
mentioned, not shown.

**The two together** (lesson `rails-mvc`): the same `DinerApp` application
(it reopens the class and makes the folders and the empty routes file only
where they are missing, so it runs first or after the Rails lesson alike),
Active Record on `db/diner.sqlite3` under `Rails.root`, `resources :dishes,
only: [:index, :show]`, `link_to dish.name, dish` and `number_to_currency`;
the exercise adds the `show` action and the dish's name to its view. Its
traps:

- **No mtimes on the wasm filesystem**: `File.mtime` is 1970 for every
  file, so Action View's `CacheExpiry::ViewReloader` (the file watcher that
  drops compiled templates in development) never sees a rewritten view -
  it does see a new file, by the count. The installer's patch on
  `actionview` (`POST_INSTALL_PATCHES`) makes the reloader report a change
  before every request and drop the templates, a few ms each. Without it
  the exercise's rewritten `show.html.erb` rendered as compiled from the
  starter - and the first lesson got away with it only because its
  exercise rewrites routes, not views.
- **A view without an action**: Rails renders `show.html.erb` on its own
  when the template exists and the controller has no `show` (implicit
  render), so the starter's error is `undefined method 'price' for nil`,
  not a missing action - the task text says so.
- **`Kernel#gem` after RubyGems**: railties loads the full RubyGems, whose
  own `Kernel#gem` knows none of the installed gems, so Active Record's
  `gem "sqlite3", ">= 2.1"` failed in this lesson while the Active Record
  lesson (no railties) was fine. The stub is now a module prepended to
  Kernel (`ChunkyKernelGem`, main.rb): true for an installed, native or
  default gem, else the real `gem`. It must not `require`: a gem asking
  for itself while it loads recursed until the VM trapped ("unreachable").
- German: `ActiveSupport::Inflector.inflections(:en) { |i| i.irregular
  "gericht", "gerichte" }` once, and `Gericht` finds `gerichte` and
  `resources :gerichte` makes `gericht_path`/`gerichte_path` - nicer than
  the `self.table_name` of the Active Record lesson, which the text
  contrasts.

**Forms** (lesson `rails-forms`): the app and data cells of `rails-mvc`
(the generator copies them), then `resources :dishes, only: [:index,
:show, :new, :create]`, `new.html.erb` with `form_with model: @dish`,
`create` with `params.expect(dish: [:name, :price])`, `redirect_to @dish,
notice:` and `render :new, status: :unprocessable_entity`; the index and
show views print `notice`. In the mini browser (§6: forms, cookies,
redirects) the empty name comes back as 422 with the message and the
typed price, a valid form lands on the dish's page with the flash shown
once, the log shows `Started POST`, the `INSERT`, `Redirected to` and the
GET after it. Forgery protection is on (the token is in the form and in
the POST's parameters) and passes because the session cookie comes back;
`mock_post` without a session passes too (no `load_defaults`, so
`default_protect_from_forgery` is off for the check's bare request - the
browser path verifies the token all the same). The exercise adds the
price field and lets `create` accept it; its check posts an empty name
with a price and expects `value="2.8"` on the 422 page, so it writes
nothing. `secret_key_base`: Rails generates `tmp/local_secret.txt` under
`Rails.root` on the first session (the wasm filesystem takes it).
`test/rails_test.mjs` runs every Rails lesson in en and de, and `rails` and
`rails-forms` in ja (the Japanese cells are the English code under the
Japanese interface).

**All seven** (lesson `rails-crud`): `resources :dishes` without `only:`,
the form in a partial `_form.html.erb` that `new` and `edit` render,
`before_action :set_dish`, `update` and `destroy` (`status: :see_other`
after the delete, so the 303 is followed with a GET). `form_with` on a
saved record writes `_method=patch`, `button_to "Delete", @dish, method:
:delete` a one-button form with `_method=delete`; the mini browser posts
both and `Rack::MethodOverride`, in Rails' stack, makes the PATCH and the
DELETE of them - the log shows `Started PATCH`/`Started DELETE`. Without
`load_defaults`, `button_to` renders an `<input type="submit">`, not a
`<button>` (`button_to_generates_button_tag`), so its label is not in the
page's text. The exercise rewrites `index.html.erb` with a delete button
per row; its check counts the `_method=delete` fields and the
`action="/dishes/<id>"` forms on the index, so it writes nothing.

**Associations** (lesson `rails-associations`): standalone Active Record
on `menu.db`, `belongs_to_required_by_default = true` (as `rails new`
sets it, so the orphan's `valid?` is false with "Category must exist"),
`create_table :categories` and `:dishes` with `t.references :category`,
`has_many :dishes` / `belongs_to :category`, `starters.dishes.create!`,
`egg.category`, `mains.dishes.sum`, `joins(:category).where(categories:
{ name: })`, `includes(:dishes)` (the `WHERE … IN (…)` of the second
query is the N+1 point). The exercise makes `cooks` and `specials` and
declares both sides. German needs four irregular inflections (Kategorie,
Gericht, Koch, Spezialitaet), all in the setup cell, so the exercise keeps
en's shape (the linter allows the setup cell's six extra lines).

**Through, layouts, dependent** (lesson `rails-through`): the boot cell of
`rails-crud`, then Active Record on `db/menu.sqlite3` under `Rails.root`
with four tables - `categories`, `dishes`, `ingredients` and the join table
`dish_ingredients` (`t.references ..., foreign_key: true`, an `amount`
column) - and `has_many :ingredients, through: :dish_ingredients` on both
sides of the join model `DishIngredient`. It reopens `Category` and `Dish`
of `rails-associations` (same superclass, and it declares `belongs_to
:category` itself, so a dish made here passes the validation that lesson's
`belongs_to` left behind). The sqlite3 stand-in has `PRAGMA foreign_keys`
on (the adapter sets it) and sql.js enforces it: deleting a row still
referenced raises `ActiveRecord::InvalidForeignKey` ("FOREIGN KEY constraint
failed") and rolls back. That is why the schema starts with `drop_table
:dish_ingredients, if_exists: true`: with rows in the join table, the `force:
true` drop of `dishes` on a second run would fail the same way. The layout
cell writes `app/views/layouts/application.html.erb` (`yield`, `yield
:title`, `content_for?`) and needs `class ApplicationController <
ActionController::Base`: Rails finds `layouts/application` through the
controller's superclass, and the earlier lessons' controllers, straight
from `ActionController::Base`, get no layout (and still get none after
this lesson). `MenuController` (`SpeisekarteController`) renders the index
and a dish whose show view sets `content_for :title`; the `<title>` is in
the page but the mini browser has no tab, so the layout also puts the title
in its header. The dependent cell destroys a dish (`dependent: :destroy`:
its join rows go first) and then fails to destroy an ingredient still in
use (no `dependent:`, the foreign key refuses). The exercise gives
`Supplier` `has_many :deliveries, dependent: :destroy` and `has_many
:products, through: :deliveries`; the starter fails with the same
`InvalidForeignKey` at `dairy.destroy`. The check reads the two reflections
(`options[:dependent]` is `:destroy` or `:delete_all`, `options[:through]`)
and the result `[["Eggs", "Milk"], 2, 1]`. German needs six irregular
inflections (Kategorie, Gericht, Zutat, Lieferant, Lieferung, Produkt), all
in the data cell. BROWSER_ONLY in the check harness; `test/rails_test.mjs`
runs it in en and de.

## 7. nginx and the proxy

Compression: `gzip on` for text (html, rb - typed `text/plain` in the app-code
location, since `mime.types` has no `.rb` -, js, css, json, svg) and
`gzip_static on`, which serves `ruby+stdlib.wasm.gz` in place of the wasm.
Only files that change through a tool get a `.gz` (`tools/compress_assets.rb`),
so a hand-edited lessons.js or main.rb can never be shadowed by a stale one.

`nginx/default.conf` is deliberately not an open proxy: upstream hosts are
hardcoded (`rubygems.org`, `www.ruby-lang.org`), only the path is forwarded,
`GET`/`HEAD` only, rubygems locked to `api/v1/gems/` and `gems/`, per-IP
`limit_req` 5 r/s with burst 60 (a gem with many dependencies makes two
requests per dependency), responses disk-cached (gems 60 days). Locations
are `^~` so the no-cache regex cannot capture proxied `.json`. The resolver
is Docker's `127.0.0.11`, which only exists on user-defined networks - a
container started with plain `docker run` on the default bridge gets 502s.

**The bridges serve the course's own pages only.** `map "$http_referer|$host"
$chunky_bridge_ok` (http context, top of `default.conf`) matches
`~*^https?://([^/:|]+)(:[0-9]+)?/[^|]*\|\1$`: the Referer's host name -
port and path left aside - must be the host the request was sent to (`\1`
is a PCRE backreference). Nothing is hard-coded, so it holds at the
server's address today and at the domain later, and the server's address
never appears in the repository. Each bridge location starts with
`if ($chunky_bridge_ok = 0) { return 403; }` (an `if` with only a `return`
is safe), and answers with `Cross-Origin-Resource-Policy: same-origin`
(another site's `<img>`/`<script>` cannot load it) - and no CORS header
(`proxy_hide_header` drops one rubygems.org might send).
The rate limit stays. No Referer means 403: the course's pages always send
one (default policy `strict-origin-when-cross-origin`, same-origin: the full
URL); `offline_test.mjs` checks that a request the service worker passes
on keeps it. The embed sends none (§6k). A script outside a browser can
send any Referer - that is what the rate limit is for; the rule stops
other sites using the bridges through their visitors' browsers.

- **Pinning it to the domain** once chunkybacon.idogawa.com is live is one
  line: in that map, replace the pattern line with
  `"~*^https://chunkybacon\.idogawa\.com/" 1;` (the comment above the map
  says so).
- **The host's reverse proxy must pass the `Host` header on** (as for the
  permalinks' canonical links). If it sent the container's address as Host,
  every bridge request from the domain would be 403.
- Same rule in `tools/dev_server.rb` (`CourseRules`, the same pattern) and
  in `server/app.rb`'s bridges; `test/dev_server_test.rb` checks the dev
  server over HTTP and reads the pattern and the headers out of
  `default.conf` to compare (no nginx on a dev machine to run `nginx -t`).

**Headers for the embed.** `add_header Access-Control-Allow-Origin "*"` at
server level for the static files, repeated in the app-code location
(a location with an `add_header` of its own inherits none of the
server's). `*`, not `null`: the files are public, nothing goes with
credentials, and `null` would not be narrower - every sandboxed frame and
`data:` page on any site is `null`. The bridges have their own
`add_header`s, so they do not get it. `location = /embed.html` (exact, so
the app-code regex does not take it) sends `Cache-Control: no-cache` and
the `Content-Security-Policy` of §6k with `always`; its `frame-ancestors`
is `$chunky_embed_frame_ancestors`, set at the server level to
https://idogawa.com and again by the host's optional
`nginx/embed-frame-ancestors.inc` (§6k: written on deploy from
`EMBED_FRAME_ANCESTORS`, gitignored). The embed lives on the
course's own host: no second server block or host name.
`tools/dev_server.rb` sends the same; `FRAME_ANCESTORS=...` (same format,
same checks) replaces https://idogawa.com there, for tests
(`http://blog.test:*`). `test/dev_server_test.rb` checks that nginx's
policy, with its default filled in, is the dev server's.

## 6d. Python: Pyodide and the PyCall bridge

The PyCall lessons run real pandas (27), SymPy (28), NumPy (29), matplotlib
(26) and scikit-learn (31). The pycall gem cannot load in the browser - it opens
libpython with Fiddle - so:

- **Pyodide** (CPython 3.14 in WebAssembly) with pandas, numpy and their
  three small dependencies, sympy with mpmath, scikit-learn with scipy,
  joblib and threadpoolctl, and matplotlib with contourpy, cycler,
  fonttools, kiwisolver, packaging, pillow and pyparsing (9.1 MB), sits in
  `html/assets/pyodide/` (~52 MB; `PACKAGES` in the tool). Wheels are zip archives already, so they get no
  `.gz` (gzip saves under 2%):
  `tools/vendor_pyodide.rb` takes the core from the official GitHub release
  and the wheels from jsDelivr, checks each wheel against the release
  lockfile's SHA-256, and cuts `pyodide-lock.json` down to what is vendored
  (asking for another package then fails clearly). Bump `VERSION` there to
  update; then `ruby tools/compress_assets.rb` (the .gz of the wasm and
  `pyodide.asm.mjs`) and `ruby tools/offline_files.rb`. nginx serves `.mjs`
  as JavaScript (module scripts insist). A slimmer matplotlib wheel (3.6 MB
  of it are fonts: DejaVu Sans/Serif/Mono, STIX, Computer Modern) would save
  2.5-3 MB, but it would be a repacked third-party wheel whose SHA-256 is
  no longer the release's - left as it is.
- **Loading**: index.html's `ensurePython(code)` imports `pyodide.mjs` once
  (~9 MB), maps import names to vendored packages from `pyodide-lock.json`,
  loads the packages the `import_module("...")` calls in `code` name
  (pandas ~12 MB, sympy ~5 MB, scikit-learn ~19 MB with scipy, matplotlib
  ~9 MB with what it needs besides numpy; a dotted
  name counts by its first part, `sklearn.tree` -> `sklearn`) and
  collects what Python prints
  (`chunkyPython.takeOutput`). The shell calls it with a lesson's PyCall
  cells (render_lesson, like `ensureThree`; the names are read in JS, as
  PicoRuby has no `scan`); `shell/bridge.js` holds a run until Python is
  there, and live runs skip meanwhile. In the workshop the first `PyCall`
  call starts the core, and importing a vendored module not loaded yet
  starts loading it (`import_module` on `ModuleNotFoundError`); both ask to
  run again (`pythonLoading`).
- **The bridge** (`html/pycall.rb`, loaded by main.rb; `require "pycall"` is
  a shim) has PyCall's API: `PyCall.import_module`, `eval`, `exec`, `.new`
  for classes, `[]`/`[]=`, operators, keyword arguments, `to_a`/`to_h`.
  Python objects stay in a registry in Python; Ruby holds their numbers, and
  each operation is one JSON request through JavaScript - which keeps
  `int` and `float` apart (JavaScript would merge them), turns numpy scalars
  into numbers and Python exceptions into `PyCall::PyError`. A result with
  `_repr_html_` (a DataFrame) renders as pandas' table (`.py-table`); any
  other is its repr, a multi-line one (a Series) starting below the `=>`.
  `coerce` makes `2 * x` work (the 2 becomes a Python object, op `box`, as
  the gem's SwappedOperationAdapter does), and `to_a` turns sympy integers
  and floats into Ruby numbers. Ruby blocks cannot be passed to Python.
- **A tuple is an Array** of its converted items, as the gem's
  `pycall_pytuple_to_a` makes it (only an exact `tuple`; a namedtuple stays
  a PyObject there too): `fig, ax = plt.subplots` unpacks, `df.shape` is
  `[3, 4]`. A NumPy array does not unpack - `fig, (a, b) = plt.subplots(1, 2)`
  leaves `b` nil, as with the gem, whose PyObjectWrapper has no `to_ary` -
  so the lesson takes `axes[0]`, `axes[1]`. (`to_a` of a list of objects
  still gives their `str`, unlike the gem's PyCall::List.)
- **matplotlib** draws with the bridge's own backend (`BACKEND` in
  pycall.rb): written as `chunky_backend.py` into Pyodide's file system
  when the bridge starts, picked by `MPLBACKEND` (Pyodide's matplotlib
  would choose webagg, whose `show` wants a server), or by `switch_backend`
  when pyplot was imported first. It is Agg plus a `show` that renders
  every open figure as SVG and closes it (what matplotlib-inline does in
  Jupyter); the SVGs go along with that request's answer (`figures`), and
  `PyCall.request` puts each under the cell through `add_image` - an
  exercise's check sees it in `images`. `svg.fonttype: none` keeps text as
  text: smaller, the check can read a title, and the browser draws
  Japanese, which DejaVu Sans lacks (matplotlib only measures with it; a
  PNG from `savefig` shows boxes - the ja lesson says so). `savefig` with
  a relative name is read back and written into `SandboxFS` (`files`), so
  it is a download in a lesson and a project file in the workshop.
  `show_plot(fig)` (op `figure`) shows one figure explicitly; the
  companion gem has it too. After every run main.rb calls
  `PyCall.end_run`: figures drawn but not shown are closed, so the next
  run - a live one while typing too - starts with an empty board instead
  of drawing over the last one (Jupyter's inline backend does the same).
  Not covered: matplotlib's object API without pyplot
  (`matplotlib.figure.Figure.new`) never loads the backend, so its
  `savefig` stays in Pyodide; `File.binread` of a virtual file does not
  see SandboxFS (`File.read` does). A chart is 12-20 KB of SVG, a
  2000-point scatter ~225 KB.
- **matplotlib's first import** (`import matplotlib.pyplot`) takes 4-9 s,
  all of it Python on the main thread. When a lesson that imports it
  opens, `ensurePython` starts `warmMatplotlib` (index.html): the
  imports one module at a time (24 of them, the longest `import matplotlib`
  itself, ~1 s), with a pause between them so the page stays usable;
  `chunkyPython.warmSteps` has the times. Runs are not held meanwhile (a
  ▶ imports the rest itself; other lessons are not slowed), live runs
  are (bridge.js). In pycall.rb `import_module` runs untraced and counts
  as library time, like `require`, and a live run never imports a module
  Python does not have yet (`AutoRun::NeedsRun`, as with Faker, §6i), so
  typing does not freeze for it in the workshop either. The warm-up's last
  step draws a small chart off pyplot (the font, the caches - the first real
  chart would take ~0.3 s longer), and setting up the bridge, once per page,
  counts as loading a library too. After that a chart takes 0.2-0.5 s
  (`bbox_inches: "tight"` is about half of it; without it labels can be
  cut off) - around `LIVE_SLOW`, so a chart cell's live runs may pause
  after one (§6b) and ▶ draws it. `test/live_test.mjs` covers the rules.
- **The lesson** goes in small steps, one idea per cell: a DataFrame, one
  column (a Series), computing with columns, `sum`, a True/False mask, the
  rows it picks, back to Ruby with `tolist.to_a`, `value_counts`, `groupby`.
  A Python -> Ruby cheat sheet (`table.cheat`, app.css) sits after the
  import, and the plain-Ruby equivalent is shown next to the pandas way.
  Its code stays what the real gem runs (`tolist.to_a`, `to_dict.to_h`).
- **The SymPy lesson**: a float vs a `Rational` (a class, so `.new`), exact
  roots and `evalf(50)`, a symbol, `expand`/`factor`, `pretty` (with
  `use_unicode: false` - the code font has no fixed-width box-drawing
  glyphs, so the unicode drawing falls apart), `solve`, `subs` in a Ruby
  block, `diff`; the exercise finds where a cubic is flat (`diff` + `solve`).
- **The NumPy lesson**: arithmetic on a whole array, `mean`/`max`/`argmax`,
  a mask, `arange`/`linspace`, `reshape`/`shape`/`sum(axis:)`, seeded dice
  (`default_rng(42)`, so `bincount` is the same every run), `tolist.to_a`;
  the exercise counts scores >= 60 with `(a >= 60).sum`.
- **The matplotlib lesson**: `plt.plot` + `plt.show` (a line), `plt.bar`,
  then `fig, ax = plt.subplots` (the tuple unpacking, with a Python ->
  Ruby cheat sheet), NumPy's sin and cos with a legend, two panels from
  `plt.subplots(1, 2)` as `axes[0]`/`axes[1]` (the text says why not
  `fig, (a, b)`) with `plt.savefig("wetter.png")` before `show`; its
  scatter of ice creams by temperature leads to scikit-learn. The
  exercise draws the fox's mice as a bar chart titled `Fuchs-Jagd` /
  `Fox hunt`: the check wants `.bar` in the code and the title in an SVG
  under the cell.
- **The scikit-learn lesson**: `LinearRegression` (ice creams by
  temperature; `coef_`, `intercept_` - negative, which the text uses),
  a `DecisionTreeClassifier` cat-or-fox whose `export_text` shows it split
  on the ears only (the text builds on that: a heavy animal with short ears
  is a cat), then iris (bundled in the wheel, so offline too) with
  `train_test_split` and `score` (~0.96). The numbers in the text are what
  the code prints; check them after a scikit-learn update. The exercise
  predicts points for 6 study hours (87).
- **Tests**: the lessons need the browser - `check_harness.rb` skips them
  (`BROWSER_ONLY`), `test/browser_test.mjs` runs every cell (for
  matplotlib also the SVG, the download, the tuple rules, closing unshown
  figures, `show_plot`, Japanese text and the exercise's fail/pass).

## 6e. Rumale, a pure-Ruby Numo, and the letter

Lesson `rumale` does machine learning in Ruby itself, with
[Rumale](https://github.com/yoshoku/rumale): k-nearest neighbours on
vegetables, then on 1797 handwritten digits, then on a postcode the learner
writes onto a letter.

- **Numo is C.** Rumale is pure Ruby on Numo::NArray (numo-narray-alt since
  Rumale 2.x), which ruby.wasm cannot load. `html/numo_narray.rb` is Numo's
  API in plain Ruby: the dtype classes, broadcasting, indexing (integers,
  ranges, `true`, index arrays, Bit masks, one index counting flat), axis
  reductions, `dot`, `NMath`, and Numo's printing (`%g`, `(view)`,
  truncated lines) - compared against the real gem for every method the
  lesson and Rumale's kNN, GaussianNB and StandardScaler use. Not there: real
  views (`a[0, true]` is a copy), complex numbers, NaN options. main.rb serves
  it for `require "numo/narray"` and `"numo/narray/alt"` (fetched on the first
  require, like shoes_dom.rb); `numo-narray`/`numo-narray-alt` are in
  `NATIVE_GEMS`, and `builtin?` then finds the shim, so rumale-core installs.
  Only rumale-core and rumale-nearest_neighbors are cached: the `rumale`
  umbrella gem pulls in rumale-tree and numo-optimize (C), so the lesson
  requires `rumale/nearest_neighbors`.
- **Speed**: a 100x64 by 64x1500 `dot` takes ~1 s in Chrome (the stand-in
  skips zeros), and Rumale's own `predict` sorts every row of distances in
  Ruby (~45 ms a row there, the same with the real Numo). So the lesson
  trains on 1000 digits and tests on 50 (~2.5 s, 0.96), then refits on all
  1797 for the letter, which predicts 4 digits in well under a second.
- **Lesson files**: a lesson's `"files"` (name => path on the site) are put
  into the virtual filesystem when it opens (`load_lesson_files` in main.rb,
  sync XHR; `offline.js` preloads `assets/data/digits.csv` and
  `numo_narray.rb` for the offline copy), so `File.read("digits.csv")` works
  as next to a program on disk. `check_harness.rb` does the same.
- **`digits.csv`**: UCI's optdigits (CC BY 4.0, THIRD_PARTY_NOTICES), the
  1797 digits scikit-learn ships, taken out of the vendored wheel: 64
  numbers 0..16 (ink in each 4x4 block of a 32x32 bitmap), then the digit.
- **show_letter** (`letter.js`, `mount_letter` in main.rb): an envelope on a
  canvas with red postcode boxes. The strokes are kept as points; for each
  box the segments whose middle lies in it are scaled so the drawing's
  taller side fills 32 px (as the dataset's digits fill the height), drawn
  with a 4.2 px pen and counted in 4x4 blocks - the dataset's own recipe.
  When the pen lifts (250 ms later) the Ruby block gets the boxes with ink
  as JSON; its answer is written under the boxes with a postmark, an error
  below the canvas. The ink is kept per lesson/cell, so a re-run reads the
  same drawing with the new code. `data-answer` on the widget and
  `chunkyLetter.draw(strokes)` are for the tests. The words come from
  `ui.letter*`. The gem's `show_letter` raises NotHere.
- **Tests**: `check_harness.rb` runs the lesson on the stand-in (its
  `show_letter` feeds the block the dataset's 3, 0, 0, 0 and expects
  "3000 …"); `browser_test.mjs` writes 3000 on the letter and expects
  "3000 Bern".

## 6f. SQLite and Sequel: a sqlite3 stand-in on sql.js

Lesson `sequel` uses [Sequel](https://sequel.jeremyevans.net) with SQLite. Sequel
is pure Ruby (cached, `sequel-5.109.0.gem`); the sqlite3 gem under it is C.

- **sql.js** (SQLite 3.49 in WebAssembly, ~650 KB, 0.3 MB gzipped) sits in
  `html/assets/sqljs/`: `tools/vendor_sqljs.rb` takes the npm package and
  checks it against the registry's SHA-512; `tools/compress_assets.rb` makes
  the wasm's `.gz`. index.html's `ensureSqlite` loads it with a `<script>`
  tag (it defines `initSqlJs`); the shell calls it when a lesson's code
  mentions `Sequel` or `SQLite3`, and `shell/bridge.js` holds a run until
  `chunky:sqlite-ready`, as for Python. `window.chunkySqlite` has the calls:
  `open`, `close`, `query`, `batch`, `changes`, `lastInsertRowId`, JSON in
  and out (an INTEGER as text so 2**40 stays exact, a whole-looking REAL
  tagged so 3.0 stays a Float, a BLOB as base64).
- **The stand-in** (`html/sqlite3_sqljs.rb`, loaded by main.rb and
  registered as the `sqlite3` shim, so `install_gem "sqlite3"` counts it as
  built in): `SQLite3::Database` (`execute`, `execute_batch`, `query`,
  `prepare`, `transaction`, `changes`, `last_insert_row_id`, `quote`),
  `Statement`, `ResultSet` with `columns`/`types`, the exception classes,
  and `VERSION = "2.0.0"` (Sequel reads it). That is what Sequel's own
  `sequel/adapters/sqlite.rb` calls, so `Sequel.sqlite` runs unchanged.
- **Declared types**: Sequel converts result values by each column's
  declared type (1 -> true, "2026-10-05" -> Date). sql.js does not export
  `sqlite3_column_decltype`, so `query` reads `PRAGMA table_info` for the
  tables after FROM/JOIN and matches by column name; a computed column
  (`sum(...) AS total`) has no type and keeps SQLite's runtime type.
- **Databases in files**: no path (or `":memory:"`) is a database in memory,
  as before. `Sequel.sqlite("timelog.db")` is a SQLite file: opening reads
  its bytes (`chunkySqlite.open(base64)`), and at the end of each run
  main.rb calls `SQLite3::Database.save_all` - right before
  `FileWatch.changes_since`, so the file counts among the run's files (a
  lesson offers it as a download, the workshop keeps it with the project,
  in localStorage or as a real file in a connected folder). A relative path
  goes through `SandboxFS`, an absolute one to the wasm filesystem. Only a
  database the run used is saved, only if its bytes changed, never inside
  an open transaction. Not after every statement: sql.js's `export()` -
  `exportDb` - closes and reopens the database, which ends a transaction
  and forgets `last_insert_rowid`; the connection's `PRAGMA x = y`
  settings are set again after it (index.html). In the workshop every run
  is a program of its own, so `save_all(close: true)` closes its databases.
- **Live runs** (§6b): a database opened before the live run may only be
  read; a writing statement raises `AutoRun::NeedsRun` (the "press ▶" hint,
  `liveNeedsRun`). A database the live run opened itself may be changed -
  the rehearsal throws it away with its other files.
- **Loading**: a lesson loads sql.js when it opens; the shell's
  `start_cell_run` also calls `ensureSqlite` for any code that mentions
  `Sequel` or `SQLite3` (a workshop program, a changed cell), and the
  bridge holds the run until it is there.
- **Limits**: after a run that used a file database, its temp tables and
  `last_insert_rowid` are reset (the export reopens it). Two `Database`
  objects on one file, both used in one run: each saves, the one opened
  last wins. Transactions are tracked by the SQL's first word (BEGIN,
  COMMIT, END, ROLLBACK); a bare `SAVEPOINT` outside BEGIN is not. The
  workshop keeps binary files up to 1 MB (`Workshop::MAX_BINARY`),
  `storage.js` reads up to 1 MB per file from a folder and localStorage
  holds a few MB in all - bigger databases stay downloads. In lessons,
  in-memory databases of re-run cells are never closed (sql.js memory
  grows a little per re-run). No SQL functions written in Ruby
  (`create_function` raises, so Sequel's `setup_regexp_function` is out);
  errors carry the message but no extended code, and Sequel maps them by
  message (UNIQUE, NOT NULL, CHECK, FOREIGN KEY all come out right).
- **Threads**: a model's `save` runs in a transaction, and Sequel asks
  `Thread.current.status` before committing - `SimThread` has `status`
  for that (sandbox_sim.rb).
- **Tests**: the lesson needs the browser - `check_harness.rb` skips it
  (`BROWSER_ONLY`); `browser_test.mjs` runs every cell plus UNIQUE, a
  rollback, a big integer, and the file step (rows kept across runs, the
  download a SQLite file, a model's save, a transaction left open not
  saved); `live_test.mjs` the live-run rule and a workshop program's
  database (first run, re-run, reload, the card); `offline_test.mjs` runs
  Sequel and a file database from the copy.

**Active Record's SQLite adapter** (lesson `activerecord`, §6v) drives the
stand-in like the sqlite3 gem 2.x: `SQLite3::ForkSafety.suppress_warnings!`,
`Constants::Open::SHAREDCACHE`, the pragmas as methods (`Pragmas`,
`db.journal_mode = :wal`, checked with `Pragmas.method_defined?` first;
WAL and mmap in memory answer what they answer), `busy_handler_timeout=`,
`total_changes` (`SELECT total_changes()`), `encoding`, and a `Statement`
with the step-by-step side: `bind_params`, `column_count`, `step`, `to_a`,
`columns`, `types` - the statement runs once, on the first of these, and
keeps its rows until `reset!` or new bindings. Its rows are arrays whatever
`results_as_hash` says (Active Record opens with `results_as_hash: true`
and reads arrays from statements, as the gem has it); `ResultSet` carries
that flag from construction, and `get_first_value` reads a hash row too.
`Statement#execute` (Sequel's path) is as before.

## 6g. A terminal below the cell: TTY, colours, box drawing

Lesson `tty` draws with the [TTY toolkit](https://ttytoolkit.org): pastel,
tty-table, tty-box, tty-tree, tty-font (all cached, with strings,
tty-screen, tty-color, tty-cursor, unicode-display_width - pinned to 2.6,
as strings wants < 3 - and unicode_utils). Three things make a cell's
output behave like a terminal:

- **Colours** (`html/ansi.rb`, `AnsiHtml.to_html`): the cell's stdout and
  IRB's go through it - SGR codes (`\e[31m`, bold, background, 256 and
  RGB colours, inverse) become spans with `ansi-*` classes (app.css: the
  16 colours as a light-background terminal shows them) or inline styles;
  cursor movements are dropped. pastel only colours a terminal, and a cell's
  output is a StringIO, so the lesson says `Pastel.new(enabled: true)`.
- **Box drawing** (`html/assets/fonts/chunky-box-drawing.woff`, built by
  `tools/build_box_font.rb`): Atkinson Hyperlegible Mono has no U+2500-259F,
  and a fallback font's are not as wide as its letters, so tables broke
  apart. The tool draws the 160 glyphs from rectangles (the arms read off
  the Unicode names), 0.632 em wide, the vertical strokes reaching the
  line box's edges at line-height 1.6; fonts.css maps the range onto the
  code font's family. Strokes thinner than ~1.4 px vanished at some
  heights in Chromium on Windows. SymPy's `pretty` still asks for ASCII
  (lesson `sympy`) - its other symbols are not in this font.
- **No window size**: tty-screen checks for `ioctl` on the real `$stderr`
  at load time and then calls it on `$stdout` - a StringIO, which had
  none. `sandbox_sim.rb` gives StringIO an `ioctl` that raises ENOTTY, as
  an IO redirected to a file does, so it falls back to 80 columns.

Not in the lesson (an offweb box shows them): tty-prompt, tty-reader,
tty-spinner, tty-progressbar. tty-reader needs `io/wait`, which must stay
unloadable (§4), and the others redraw with the cursor; tty-progressbar
prints nothing when its output is no terminal.

## 6h. Processing: a stand-in that records, a canvas that paints

Lesson `processing` is the [processing gem](https://github.com/xord/processing)
(xord, 1.4.0): `require "processing"`, `using Processing`, `setup do`,
`draw do`, the Processing names in camelCase. The gem is pure Ruby on
rays and reflexion, C++ on OpenGL, so it cannot run here.
`html/processing.rb` has its API (constants, colours and `colorMode`,
shapes, `beginShape`, text, `push`/`pop` and the 2D transforms, the maths
helpers, `Vector`, the mouse and key state and blocks,
`Processing(snake_case: true)`), read off the gem's `context.rb` and
`graphics_context.rb`; images, shaders, 3D and the camera raise
`NotImplementedError`.

- **Served like Numo** (§6e): a shim for `require "processing"` fetches
  and evaluates the file; `processing`, `rays`, `reflexion` and `rucy`
  are in `NATIVE_GEMS`, so `install_gem "processing"` finds it built in.
  The offline copy preloads it (`offline.js`).
- **Recording**: what a frame draws becomes `[name, *args]` commands, a
  `style` and a `matrix` command only when they changed (the matrix is
  tracked in Ruby, 2D affine). `processing.js` paints them on a canvas
  that keeps its pixels between frames, like the gem's window.
- **The lifecycle** follows the gem's window: the matrix and the stacks
  reset before every frame and every event, `draw` wrapped in
  `push`/`pop`, styles set in `setup` lasting. The gem starts its window
  `at_exit` and only if there is a draw or event block; here
  `Processing.start__` runs after the cell (inside the live run's time
  limit), runs `setup` and the first frame and hands the sketch over;
  every cell run starts with a fresh context. `$processing_context__`,
  which the refinement calls, is the sketch's own while its blocks run -
  a page can have several.
- **Frames** (`mount_sketch`): `requestAnimationFrame` calls the Ruby
  block with `{dt, events}`; Ruby applies the events (mouse, keys,
  wheel - each firing its block), runs `draw` unless `noLoop`, and
  calls `paint` with the next commands. A failing frame stops the sketch
  and shows its error below the canvas; what a frame prints goes there
  too. A sketch out of view rests (IntersectionObserver); re-running the
  cell or leaving the lesson stops it.
- **`using` must not leak.** A refinement switched on with `using` inside
  `eval` lands in the binding's top-level scope, and every binding made
  from `TOPLEVEL_BINDING` shares that one: after lesson `processing`, `text` in the
  Scarpe lesson was Processing's, and `loop do` would have been too.
  Lesson, IRB and workshop bindings now come from `TopLevel.binding`,
  an instruction sequence compiled on its own (main.rb), which has a
  scope of its own; `check_harness.rb` does the same.
- **Checks**: `sketch` is the cell's started sketch;
  `sketch.simulate__([["move", x, y], ["down", x, y], ...])` plays
  events frame by frame and returns the shapes drawn, with their
  colours, and puts the sketch's mouse and keys back afterwards.
  `check_harness.rb` loads the stand-in for `require "processing"` and
  starts sketches the same way; `browser_test.mjs` reads pixels, moves
  the real mouse and paints a line.
- Differences from the gem worth knowing: `noise` is Perlin noise of the
  same kind but not the same numbers; text uses the browser's sans-serif;
  `text(str, x, y)` ignores `textAlign` as the gem does (only the box
  form aligns).

## 6i. Faker and its six seconds

Lesson `faker` is [Faker](https://github.com/faker-ruby/faker) 3.8 (cached with
i18n and concurrent-ruby; pure Ruby, psych is in the wasm image). Its
first lookup has I18n read the whole load path: 318 YAML files, 4.6 MB,
some 60 languages. In Chrome that is about six seconds - nearly all of it
libyaml and Psych building the tree (`Psych.parse` alone takes as long);
symbolizing and merging take 0.2 s. English is 42% of it, so loading only
the locales in use would still take seconds, and would make Faker behave
unlike the gem (`I18n.available_locales`, fallbacks); the lesson says
instead that the first call takes a few seconds, once per page.

A `POST_INSTALL_PATCHES` entry for i18n (`lib/i18n/backend/simple.rb`)
makes those seconds what they are, loading a library: `init_translations`
runs inside `AutoRun.untraced` (off the live run's clock, counted as
library time), and in a live run it raises `AutoRun::NeedsRun`, so typing
is never frozen for six seconds - the hint asks for ▶ (`liveNeedsRun`
names reading a gem's data now). Outside the browser (the harness) the
patch does nothing.

`Faker::Config.random` and `locale` are global (thread-locals), and so is
what `unique` remembers: a cell that throws six unique dice runs twice
only because it starts with `Faker::Number.unique.clear` - the lesson
says why. The exercise checks the seed (`Faker::Config.random.seed`) and
the shape of the customers, not their names.

## 6j. ERB, and Herb's parser as WebAssembly

Lesson `erb` is ERB (stdlib: `result_with_hash`, `trim_mode: "-"`,
`ERB::Util.h` against XSS, a page through a Rack lambda in the mini
browser) and then [Herb](https://herb-tools.dev), which parses HTML and
ERB together and reports what ERB lets through. Herb's gem is Ruby - AST
nodes, errors, the visitor, `Herb::Engine` - around one C extension,
`herb/herb`, the parser.

- **The gem** is in the cache, pinned to 0.10.3 (`PINNED`), and installs
  despite its `extconf.rb` (`PURE_FALLBACK_GEMS` / `ALLOW_EXTENSIONS`).
  Its archive has `content_security_policy?.yml`, so it cannot be
  unpacked on Windows (the lesson says so); the wasm filesystem does
  not mind.
- **The parser**: `tools/vendor_herb.rb` takes `@herb-tools/browser`
  0.10.3 (libherb and its prism compiled to WebAssembly, inlined into one
  ES module as raw bytes - hence `-text` in `.gitattributes`) and the
  three files of `@ruby/prism` it imports, from the npm registry,
  checked against its sha512, and points those imports at the copies.
  No bundler, nothing installed or run. `index.html`'s `ensureHerb`
  imports it (the shell calls it for a lesson whose code has
  `require "herb"`; `bridge.js` holds runs until it is there, as for
  Python), and `chunkyHerbCall(op, json)` answers synchronously with the
  backend's raw result as JSON.
- **`herb_bridge.rb`**, served for `require "herb/herb"`, is the C
  extension's part: `Herb.parse`, `lex`, `extract_ruby`, `extract_html`,
  `version`. The JSON has the field names of the gem's constructors
  (`initialize(type, location, errors, <fields...>)`), so a node, an
  error or a warning is built from its class's parameters, by name; the
  class comes from the type (`AST_HTML_ELEMENT_NODE` - `HTMLElementNode`).
  Tokens, ranges, locations and the parser options (timeout in seconds
  for Ruby, milliseconds for the WebAssembly build) are converted on the
  way. `diff`, `arena_stats` and `leak_check` raise NotImplementedError.
  Everything above the parser - `ParseResult#errors`, the tree's
  `inspect`, `Herb::Engine` - is the gem's own code.
- **Tests**: `check_harness.rb` cannot run Herb (no WebAssembly under
  CRuby; the gem does not install on Windows), so the lesson is in
  `BROWSER_ONLY`; `browser_test.mjs` runs every cell and the exercise (a
  Minitest test with `assert_empty Herb.parse(...).errors`, then the
  repaired template).
- Offline: the copy preloads `herb_bridge.rb` (sync XHR); the module is
  imported, which the service worker answers.

## 6k. The embedded cell (embed.html)

One runnable cell on someone else's page (README "Embedding a cell";
experiments/09-embed-cell/NOTES.md has the measurements and the security
analysis it started from).

- **The pieces.** `embed.js`, on the host page, turns every
  `pre[data-chunky]` into an iframe of `embed.html`: the code without its
  shared indentation, deflate-raw and base64url into the fragment
  (`#code=…&engine=…&gems=…&lang=…&load=…&run=1&id=…`; `src=` takes plain text for
  hand-made links), `loading="lazy"`, and the `sandbox` attribute as a
  second line of defence. The frame posts `{chunkyEmbed: "size", height}`
  and timings with `"*"`; the host page matches them by `event.source`
  (a sandboxed frame's origin is `"null"`) and follows the height. It
  listens only to its own cells (the frames it made, and hand-written
  iframes of the course's `embed.html`), names them itself (`chunky-N`,
  never an id a frame sends), checks that height and `ms` are finite
  numbers and a timing name is a short word, and keeps `timings` in
  prototype-less objects - another child frame on the host page (an ad,
  a video) could otherwise write onto the page's `Object.prototype` with
  an id `"__proto__"` (CodeRabbit, PR #21; `embed_test.mjs` checks it).
  `tools/make_embed_url.rb` writes the same address from Ruby (Zlib with
  window bits -15, `urlsafe_encode64(padding: false)`).
- **Inside** (`embed-frame.js`): the code is on screen as plain text at
  once, CodeMirror takes over when it has loaded. The plain text is laid
  out as the editor lays it out (`showPlain`, `embed.css` `.embed-plain`):
  the same font size (14px up to 820px), line height, padding and gutter,
  numbered lines wrapped at the same places with the same hanging indent,
  measured as CodeMirror measures (the width of an `x`, not CSS's `ch`,
  which is narrower in Atkinson Hyperlegible Mono; the gutter rounded up
  to whole pixels; again when the fonts have loaded). Without that, at
  375px the frame grew by half its height when the editor arrived, and a
  tap on ▶ at that moment hit nothing (the IronRuby post on idogawa.com).
  `embed.js` guesses the frame's first height from the same wrapping
  (`estimateHeight`, within a row) before the cell reports its own. Ruby loads when the cell
  is in view (IntersectionObserver, which in a frame measures against the
  top page), on the first ▶ (`load=click`) or at once (`eager`). It stands
  in for what `index.html` and `shell/bridge.js` give the kernel: a
  one-lesson, one-cell `LESSONS_JSON` (`id: "embed"`), the ui strings from
  `embed-ui.js` (generated by `tools/build_embed_ui.rb`, 38 KB instead of
  lessons.js's 800; `--check` in the test run, as it goes stale with every
  ui string), the bridge subset main.rb calls (`kernelReady`, `ran`,
  `gems`, `installed`, `steps`), `getCellCode`/`markCellLine`, the sync
  fetch helpers, `afterPaint`, and before the kernel `letter.js`,
  `processing.js` and `game.js`. main.rb itself is unchanged: it keeps a
  cell's code only through the shell's `chunkySaveCode`, which the embed
  does not register.
- **IronRuby cells** (`engine=ironruby`, `data-engine="ironruby"`,
  `make_embed_url.rb --engine ironruby`): the one lesson gets `"engine":
  "ironruby"`, so main.rb runs its cell as in the IronRuby lesson (§6s) -
  through `ironruby_lab.js`, which the embed loads with the kernel and
  whose `.ironruby-status` line (with the progress bar) it puts above the
  output. ruby.wasm still boots alongside: the kernel shows the answers,
  checks the syntax and explains errors. Default `load=click` (about 20 MB
  of .NET on top of ruby.wasm's 10). The worker is the problem: the page's
  origin is opaque, and `new Worker("https://<course>/ironruby_worker.js")`
  is a cross-origin worker, which no browser starts. So `embed-frame.js`
  sets `window.chunkyIronRubyWorker` (`ironruby_lab.js` uses it when it is
  there) to a worker from a `blob:` URL it makes - a **classic** one,
  because Chrome starts no module worker from a `blob:` URL in an opaque
  origin (checked in Chrome 157: `onerror` with no message, even without
  any CSP) - whose only line is `import("https://<course>/
  ironruby_worker.js")`. A dynamic import is a CORS fetch like every other
  file here, and in the imported module `import.meta.url` is the course's,
  so the worker finds `assets/ironruby/` unchanged. The worker inherits
  the page's opaque origin and CSP. The only addition to the policy is
  `worker-src blob:` (without it, `worker-src` falls back to `script-src
  'self'`, which a `blob:` URL is not); scripts, connections and
  `frame-ancestors` stay as they were, there is still no
  `allow-same-origin`, and the `blob:` it allows can only be one this
  page made itself.
- **Accessibility**: the editor is named (`ui.embedCode`) and described
  (`ui.codeHint`: Shift+Enter, and Escape then Tab leaves it - no keyboard
  trap); ▶ keeps the focus through a run (disabled while it runs, focused
  again after); a polite `#runStatus` says what the run did
  (`ui.embedRanOk` / `embedRanError`: the output, shortened, pictures,
  games and sounds by their names).
- **Security model.** The code comes from whoever made the link, and the
  page is on the course's host. So `embed.html` is served with
  `Content-Security-Policy: sandbox allow-scripts allow-popups
  allow-popups-to-escape-sandbox allow-downloads; frame-ancestors
  <the host's list>; …` (§7): it runs in an **opaque origin** however it
  is opened (iframe or plain link), with no localStorage, IndexedDB, Cache
  Storage, service worker or cookies - none of the learner's progress,
  workshop files, connected folder or offline copy (the experiment showed
  code reading the progress without it). No `allow-same-origin`, no
  `allow-top-navigation`, no `allow-forms`. `frame-ancestors` lets only
  the host's list frame it - https://idogawa.com unless the host says
  otherwise (not www., not http); a link opens it anywhere.
- **Who may frame it is the host's setting**, not the code's, like the
  runtimes under `html/assets/`: `EMBED_FRAME_ANCESTORS` (environment, or
  that line of the checkout's `.env`, which is gitignored), origins
  separated by spaces or commas. `tools/after_deploy.sh` runs
  `tools/embed_frame_ancestors.rb`, which checks the list
  (`tools/frame_ancestors.rb`: `https://` with at least one dot, an
  optional port or `*.` wildcard over two labels or more; for development
  `http://localhost`, `http://127.0.0.1`, `http://*.test`; no `*`, no
  paths, quotes or other schemes, so a typo can neither open the cells to
  every site nor break the header) and writes
  `nginx/embed-frame-ancestors.inc` (gitignored) with one line, `set
  $chunky_embed_frame_ancestors "…";`. `nginx/default.conf` sets the
  default (https://idogawa.com) at the server level and then includes
  `embed-frame-ancestors*.inc` - a glob, so a host without the file is
  fine, and not `*.conf`, which conf.d's own include would put at the http
  level. When the file changed, `after_deploy.sh` reloads nginx after `nginx
  -t`. A refused list changes nothing (the old file stays) and is a
  warning in the hook's log. Adding a blog: put its origin into `.env`,
  then `sh tools/after_deploy.sh` (or wait for the next deploy).
  `tools/dev_server.rb`'s `FRAME_ANCESTORS` takes the same format and is
  checked the same way. The rest of the policy is hardening: scripts, styles, fonts,
  media and connections from its own host only (`'unsafe-eval'`: the js
  gem calls `JS.eval` while it boots; `'wasm-unsafe-eval'` for ruby.wasm).
  As the frame's origin is opaque, every file it loads from the course's
  host is cross-origin: static files carry `Access-Control-Allow-Origin:
  *` (§7). And if the header ever goes missing (`self.origin` is not
  `"null"`), `embed-frame.js` runs nothing and says so
  (`ui.embedNoSandbox`) - the optional server (§7a) serves the file
  without it, so there the cell only says that.
- **No bridges for the embed.** A page in an opaque origin sends **no
  Referer** (Referrer Policy: "if document's origin is opaque, no
  referrer"; checked in Chromium), so its requests to `/rubygems/` and
  `/proxy/ruby-lang/` look like any other site's sandboxed frame and are
  refused (§7). Gems come from the course's cache (`data-gems="chunky_png"`
  works), `Net::HTTP` and gems outside the cache do not. Letting them
  through would mean allowing `Origin: null` without a Referer - every
  sandboxed frame on every site.
- **Not here (yet)**: three.js (`ensureThree` is a stub), Python/PyCall
  and SQLite/Sequel (their `ensure*` from index.html), exercise checks,
  live runs, ⏯. Each is a copy of existing code, not new design.
- **Costs**: an IronRuby cell adds about 20 MB (.NET, the same files as
  the lesson's, cached per site as below) and a .NET runtime in a worker
  per iframe. Every iframe is its own ruby.wasm VM (about 1 s of compile and
  boot and tens of MB); Chrome partitions the HTTP cache by top-level
  site, so a reader with the course cached downloads the 10 MB once more
  per blog. `load=click` for a page with many cells.
- Not in the offline copy (`tools/offline_files.rb` leaves `embed*` out).
- Tests: `test/embed_test.mjs` against the dev server started with
  `FRAME_ANCESTORS="http://blog.test:*"` - a made-up blog (blog.test, a
  server in the test) embeds cells from course.test: the code, the opaque
  origin, ▶ by keyboard (result, focus, what is read out), the height,
  chunky_png from the cache, `load=click`/`visible`, the course's storage
  out of reach, a plain link, the bridge refused, evil.test not allowed to
  frame it, the page without its header running nothing, and an IronRuby
  cell (`data-engine="ironruby"`: no .NET before ▶, then `System::DateTime`,
  a QRCoder PNG and `RUBY_ENGINE` in the opaque origin, a second run in
  the same worker; needs `html/assets/ironruby/`), and at 375px long lines
  that wrap: ▶ keeps its place when the editor takes over, a click before
  the editor has loaded runs the cell, `estimateHeight` within a row.

## 6l. ruby2d: the gem's own Ruby, its C extension in Ruby

Lesson `ruby2d` runs [ruby2d](https://www.ruby2d.com) 1.0.0 programs as they are
(the try-it tutorial on ruby2d.com uses the same API). The gem is Ruby -
`Window`, events, `Renderable`, `Color`, every shape, `Text`, the DSL -
around a C extension on SDL3 (`Ruby2D::Ext`, ~90 functions), which a
browser cannot load.

- **Its Ruby, unchanged**: `tools/vendor_ruby2d.rb` downloads the .gem,
  checks it against the SHA-256 rubygems.org lists, and joins 27 of its
  `lib/ruby2d/*.rb` - in the order its `ruby2d/core.rb` requires them -
  into `html/assets/ruby2d/ruby2d.rb` (~200 KB), with its LICENSE.md.
  Left out: the CLI and `cli/colorize.rb` (it adds `#bold`, `#error` … to
  every String of the page), sprites, sprite sheets, tilesets, the pixel
  canvas, bitmap text, buttons. A new ruby2d: bump `VERSION`, rerun, run
  `test/ruby2d_test.rb` and the lesson.
- **`html/ruby2d.rb`** is what the page adds: `Ruby2D::Ext` in Ruby - every
  draw call of a frame appends a command (`["q", 4 corners, rgba]`,
  `["c", x, y, r, sectors, rgba]`, `["x", text, ...]`, the list is at its
  top) that game.js paints; a Text's size comes from the page's canvas
  (`Ruby2D.measure__`, `chunkyCanvasTextWidth`; height 1.26 em, the gem's
  Outfit), drawn in Atkinson Hyperlegible Next. Images and `Audio` exist
  (the gem's classes) but `Ext.image_create`/`audio_load` raise
  `Ruby2D::Error` "not on this page" in the lesson's language
  (`Ruby2D.lang__`), and so do the left-out classes and any other `Ext`
  function (`method_missing`); `Font.default` need not exist on disk.
  Per-corner colours (`color: ["red", "yellow", "lime", "blue"]`) are
  drawn as 8 × 8 pieces of the blended colour; a polygon's are averaged.
- **`show` does not block.** The gem's CRuby `show` runs `tick until
  @close`. Here `Window#show` hands a `Page::Runner` to
  `Ruby2D.on_show__` (main.rb: `add_game`) and returns; the cell ends and
  `mount_game` mounts it like a `show_game` (§6). game.js calls
  `Runner#step(now, events)` every animation frame at most 60 a second
  (`next`; `set fps_cap: 30` halves it) with the events since the last:
  `k:left`/`u:left` (keys by SDL's scancode names, lowercased, from
  `e.code` - physical keys, as SDL gives them), `d:x,y,left`/`p:...`
  (mouse buttons), `m:x,y,dx,dy` (one move a frame), `w:dx,dy`. A step is
  the gem's tick: the events (`key_callback`, `mouse_callback`, which also
  fire per-object `on(:click)`), a held event for every key and button
  still down (SDL reports them every frame), `update_callback` (dt from
  the page's game clock, `Ext.now`), the scene (`render_objects`,
  `Window.frames` + 1). Its answer: `{"bg", "c": [commands], "next",
  "log", "over", "error"}`; the whole scene every frame. Code after `show`
  runs before the first frame - on a computer it runs after the window
  closed. `close` ends the frames (`over`; no restart: ▶ runs the cell
  again); the gem's web build ignores `close`, its desktop build quits.
- **One window per program**: the gem allows one (`DSL.window`,
  `Window.shown?`). Each cell run is a program: `run_cell` calls
  `Ruby2D.reset__`. Windows of other cells keep running, so while a
  frame runs `DSL.window` is that window (`Runner#current`) - a
  `Circle.new` in an `update` lands in its own window.
- **`require "ruby2d"`** is a shim in main.rb (like `processing`, §6h):
  the first fetches both files (sync XHR, untraced, library time; the
  offline copy preloads them) and evaluates them; then `Ruby2D.mix__`
  does what the gem's `ruby2d.rb` does with `include Ruby2D` and `extend
  Ruby2D::DSL`, in a way that can be undone: Ruby2D's constants set on
  Object, the DSL's methods as singleton methods of main. **All lessons
  share one Ruby**, so `sync_state` (another lesson, a reset) calls
  `unmix__` and forgets the shim ran (`BrowserGems.loaded`), and the next
  `require "ruby2d"` mixes again; a top-level constant of the same name
  that another lesson's gem left behind (text-table's `Text`, §6o) is put
  aside meanwhile. `require "ruby2d/core"` loads without
  mixing, as in the gem. A learner's own `include Ruby2D` at the top level
  stays, as it would in any program.
- **Checks** get `games` as for Snake: `Runner#fresh` replays the cell's
  code (`source`, set by `run_cell`) in a binding of its own
  (`Ruby2D.replay__`: `TopLevel.binding`, `chunky.rb`), output dropped,
  under the check's time limit - so the window below the cell keeps its
  state. A check drives the copy with `press(key, frames:)`, `click(x,
  y)`, `move_mouse`, `tick(n)`, `advance(seconds)` and reads `objects`
  (the scene, the gem's own shape objects), `width`, `height`, `over?`.
  The replay sees no locals of earlier cells: exercise cells must stand
  alone (every cell of the lesson does). The lesson's check holds → and
  ← until Chunky must have reached both edges.
- **Speed**: a frame of the keys demo costs ~3-4 ms with the guard on
  (Chrome, headless); the first `require` ~0.3-0.5 s.
- **Tests**: `test/ruby2d_test.rb` (CRuby, no page), `check_harness.rb`
  (the same shim through `SHIMS_DIR`; `unmix_ruby2d` before every
  lesson), `browser_test.mjs` (the canvas's pixels, keys and the mouse via
  the log, error with line, time limit, `close`, a sprite refused, the
  exercise, the next lesson unmixed). The real gem was not run here: it
  needs SDL3 with SDL3_mixer, which Debian 13 does not package; the
  lesson's programs are checked against the gem's own Ruby instead.

## 6m. Other Rubies, and a lesson on PicoRuby

Lesson `rubies` (`rubies`) is plain CRuby: what an implementation is,
`RUBY_ENGINE`/`RUBY_PLATFORM` (`wasm32-wasi`, no YJIT in the browser),
JRuby, TruffleRuby, mruby, mruby/c, PicoRuby, IronRuby (with a link to
[Largo/ironruby](https://github.com/Largo/ironruby), the author's fork for
Ruby 4.0 on .NET), RubyMotion, DragonRuby and the rest, and an exercise
that maps engine names. Its version numbers were checked on 2026-10-06 -
JRuby 10.1 targets Ruby 4.0, TruffleRuby 40.0.0 is Ruby 4.0.2, mruby 4.0.0
(2026-04-20) has build configurations for Emscripten and WASI, IronRuby
4.0.1 (2026-10-02) runs on .NET 8 and 10, Artichoke's repository is
archived - and go stale with the next releases, in three languages.

Lesson `picoruby` (`picoruby`, `"engine": "picoruby"`) runs its cells and its IRB
on **PicoRuby.wasm** instead of CRuby:

- **Nothing new to download.** It is the shell's runtime
  (`html/assets/picoruby/`, 0.9 MB gzipped, cached by then), a second
  instance - not in the page's window and not on its thread. PicoRuby keeps
  its JavaScript references and handlers in globals
  (`globalThis.picorubyRefs`, `picorubyEventHandlers`,
  `picorubyGenericCallbacks`), which two instances in one window would
  share; and it counts its time slices in ticks that only JavaScript
  advances, so `loop {}` never returns from `_mrb_run_step_status` - it
  would freeze the page. So it runs in a module **Web Worker**, which the
  page can end.
- `picoruby_lab.js` (the page): `ensurePicoRuby` (the shell calls it when
  the lesson opens, `Course#picoruby?`), `chunkyPicoRuby.run / irb /
  reset`, one request at a time, the time limits (a live run 1 s, ▶ and an
  IRB line 10 s), the answers as `chunky:picoruby` events.
  `picoruby_worker.js` boots the runtime (~0.3 s) and, per request, turns
  PicoRuby's scheduler itself (the tick and `_mrb_run_step_status`, what
  `init.iife.js` does on timers) until `picoruby_lab.rb` has answered.
  That file is a PicoRuby Task: it takes requests (`PicoLab.take`) and runs
  each in a `Sandbox` (picoruby-sandbox, what PicoRuby's own IRB uses) - one
  for the cells, one per IRB. Not `register_callback` blocks: a Sandbox
  starts a Task, and PicoRuby refuses the Task API inside a callback
  JavaScript calls synchronously ("Cannot use asynchronous Task API during
  synchronous execution").
- **A notebook**: a Sandbox compiles the next code with the local variables
  of its last run (picoruby-sandbox's `result` rebuilds the scope). The code
  is wrapped as in PicoRuby's IRB, `begin; _ = (code\n); rescue Exception
  => _; end; _`, so `_` is the last answer in cells and IRB alike, and an
  exception comes back as the value: its class, its message and the line
  from its backtrace. What the run printed comes from `Module.print`
  (the "Exception in task: ..." lines the Task machinery adds dropped; a
  marker line flushes a `print` without a newline, which Emscripten holds
  back otherwise).
- **The kernel's side** (`main.rb`, `picoruby_cells.rb`): `run_cell` hands
  the code over (`start_picoruby_run`) and returns `:pending`, so
  `finish_cell_run` leaves `ran` to `picoruby_answer`, which writes the
  output as `run_cell` does for CRuby (`show_picoruby_run`) and checks the
  exercise. Code that does not parse never goes out: CRuby's Prism says why
  and where (`RubyVM::InstructionSequence.compile`) - PicoRuby parses with
  Prism too, but its compiler answers only `false` - and the friendly
  explanation applies. A runtime error becomes CRuby's exception of the same
  name (`NoMethodError`, `RangeError`, ...) at `chunky.rb:<line>`, so the
  explanations and the line mark work; one CRuby lacks is a
  `PicoRubyCells::Error`. A check's `result` is a `PicoRubyCells::Value`,
  equal to an object with the same `inspect` (`result == {"a" => 1}`
  works, `{"a" => 1} == result` does not); `nil`, `true`, `false` come as
  themselves. The IRB is `show_irb`'s widget with `pico: true` in its
  session: Prism decides "unfinished" (`INCOMPLETE_RE`, as for CRuby), the
  line goes to the worker, the answer is appended when it comes.
- **Past the time limit** the worker is ended and a new one started: every
  variable of the cells and the IRBs is gone, and the message says so
  (`picoStopped`, `picoRestarted`; a live run says `liveStopped` first). A
  new page or a reset drops the sessions (`sync_state`) - or the whole
  worker, when a run is still going, so it does not hold up the new page's
  runs - and answers for an earlier page are ignored (`seq`).
- PicoRuby is not CRuby, and the lesson says so: `RUBY_ENGINE` is
  `"mruby"` (PicoRuby 4 runs on mruby's VM; `PICORUBY_VERSION` is its own),
  no `sum`/`tally`/`sort_by`/`group_by`/`zip`/`each_slice`, no `Struct`,
  `Set` or blockless enumerators, 64-bit integers that raise `RangeError`;
  but `Task`, `sleep_ms`, JSON, YAML, Markdown and SQLite3. An unknown name
  says "undefined method 'x' for Class". `gets` answers nil (the worker has
  no `window.prompt`, which PicoRuby's would wait for). A Task that is not
  joined keeps running whenever the scheduler turns - in later runs.
- Not in the workshop, the embedded cell or ⏯. Tests:
  `test/check_harness.rb` runs the exercise under CRuby with the result
  handed over as a `Value` (the demos need PicoRuby and are skipped);
  `test/picoruby_test.mjs` the rest, in a browser.
- The seven hardware lessons after `spinel` run on this worker too, with a
  simulated Pico 2 W and a bench below the cell: §6r.

## 6r. The Pico bench: hardware lessons (`pico-blink` to `pico-deploy`)

Eight lessons in the section "Ruby auf dem Pico" / "Ruby on a Pico" /
"PicoでRuby", after `spinel`: `pico-blink` (GPIO, the onboard LED, Task,
an IRB on the board), `pico-sensors` (button, pull-up, ADC, the chip's
thermometer, I2C and the BME280), `pico-robot` (PWM, buzzer, the Waveshare
PicoGo with IR sensors and sonar; after its exercise the PicoGo's four
WS2812 LEDs, PIO), `pico-epaper` (SPI, the Waveshare
2.13" e-paper, a camera picture in black and white), `pico-lcd` (the
Waveshare Pico-LCD-1.14: ST7789 over SPI, RGB565, joystick and keys, the
backlight, the Pico-RGB-LED matrix), `pico-wifi` (CYW43,
`Net::HTTP` to rubygems and Open-Meteo, chunked bodies, a dashboard),
`pico-ble` (BLE::UART, a CRuby laptop cell), `pico-deploy` (boards, R2P2,
prremote). Lesson `picoruby` ends with a cell pointing to `pico-blink`.
The plan they follow, with its research, is in `tmp/pico-research/` of the
branch's worktree (not in git); this section is what was built.

**The hardware is Ruby, in the lesson's worker.** The lessons are
`"engine": "picoruby"` (§6m) with `"pico": {"board": "pico2w"}`, so cells
run on PicoRuby.wasm 4.0.3. The API classes (`GPIO`, `PWM`, `ADC`, `I2C`,
`SPI`, `PIO`, `CYW43`, `Net::HTTP`) are **PicoRuby's own mrblib, vendored
unchanged** (`html/pico_sim/vendor/`, `tools/vendor_picoruby_mrblib.rb
--check` ties them to the wasm's version). Only their C primitives are
written anew, in Ruby, against a simulated world (`pico_sim/prims.rb`,
following the 4.0.3 C sources); BLE, the camera and the sonar are
stand-ins (`stand_ins/`). The devices - pins, the e-paper's SSD16xx
controller with its RAM, the BME280 with its calibration registers, the
PicoGo's kinematics and IR cones, the radio, Wi-Fi with canned HTTP - are
plain Ruby too (`devices/`, `world.rb`). The **same files run under CRuby**
in `test/pico_harness.rb` (host `test/pico_cruby_host.rb`: a virtual clock,
Tasks as Fibers), so a check behaves the same on the page and in the test.
Load order: `pico_sim/manifest.txt`; the worker writes the files to `/sim`
on the first run with a board.

**The worker** (`picoruby_worker_core.js`, hosted by
`picoruby_worker.js`) turns PicoRuby's scheduler in 16 ms batches and
yields between them, so inputs from the page (`{kind: "input"}`) reach a
running loop, and output (`chunky:picoruby-progress`) and bench snapshots
stream out while it runs. A busy loop without `sleep_ms` still sees inputs:
every simulated input read calls `PicoSim.breathe`, and so do GPIO writes
and PWM changes (`breathe_out`). Each run's `inputs` replace the worker's
whole set (a key the page dropped must not linger: a BLE line already seen
came back in the next run). No SharedArrayBuffer
(nginx sends no COOP/COEP). HTTP from `Net::HTTP` is a sync XHR from the
worker: rubygems through the `/rubygems` bridge, other https directly
(Open-Meteo has CORS), and when that fails the canned answer from
`assets/data/pico/http/` (the bench says "canned").

**The run model.** ▶ on a board cell is "flash and reset": pins, PWM,
motors, the robot's pose and the BLE link start over; the e-paper keeps its
picture (it is non-volatile), the notebook variables stay. Board cells get
60 s (an IRB line below one 30 s, its output streams too) - but a run
that gives the worker's event loop no turn for 10 s (`while true; puts; end`,
the worker posts `{alive}` every 500 ms otherwise) is stopped as on a
timeout (`QUIET` in picoruby_lab.js). The bench's **■ Stop** is the
Pico's reset: the worker is ended as on a timeout, the cell keeps what it
printed and says "The Pico was reset" plus `picoRestarted`. An IRB below a
board cell (`show_irb` in the cell) uses the cells' session, so `led` from
the cell is there, and its lines do not reset the board. The lessons are
`"live": false`.

**The bench** (`html/pico_board.js`, plain JS like `game.js`): one per
board cell, in the cell's `#pico-slot-<idx>`. It draws the worker's
snapshots and sends the controls' inputs back.

- **Before any run** every board cell shows a *static preview*
  (`previews()`: the shell calls `window.picoBoardPreviews` once the lesson
  is drawn, and pico_board.js calls it itself when it loads later): the
  cell's parts and wires from `window.LESSONS` (the bridge's lesson and
  language, without the bench script), pins idle, the robot at its start,
  the e-paper with the picture the panel keeps (or blank), the badge
  "○ idle – ▶ Run starts it" (`boardIdle`), ■ Stop disabled. Built one per
  animation frame; nothing goes to the worker until ▶. main.rb's first
  `sync_state` (Ruby has just booted) does not `unmount` them - that used
  to rebuild every bench ~2 s after load, closing an open USB panel and
  stopping a webcam; a later page or reset does (pico_extras_test checks
  that no `.pico-bench` is removed at boot).
- **▶ makes that cell's bench the live one** (`mount`, built anew only if
  the cell's parts differ); the cell that was live goes back to its idle
  preview - the Pico runs the new cell's program now. Only the live bench
  takes snapshots, speaks, sounds and has a working Stop; `debug()` is the
  live bench (null before the first ▶), `benches()` lists them all.
- **One world for the page:** the inputs (`values`) are shared - a slider,
  the button or the arena's box set on any bench shows on every bench and
  goes with the next run, so a learner can set the light before ▶. A new
  e-paper frame shows on every e-paper bench (one panel).
- `unmount` (a new lesson, a language switch, the lesson's reset; main.rb's
  `sync_state`, which comes after the shell drew the new page) drops every
  bench, the inputs and the panel's picture, then builds the new page's
  previews. Each bench keeps its own arena geometry (`b.arena`) and resize
  observer, so a narrow and a wide bench can sit on one page.
An SVG Pico 2 W (landscape, 40 labelled pads with tooltips naming each
pin's functions, the pin state as a coloured ring), a breadboard with the
cell's parts and jumper wires, cards for parts without pins (the PicoGo
arena with draggable box and bacon, the camera, Wi-Fi's HTTP log, the
laptop's BLE terminal), and real HTML controls below: ■ Stop, sound
(muted by default), the button (pointer, Space, Enter), sliders (light,
room temperature, the BME280's T/RH/p), the picture chooser and "Use my
webcam", "access point off", the laptop's line form. A control the bench script drives follows
its value and is locked (🤖). A polite live region says changes at most
every 1.5 s; the SVG's `<desc>` follows the state. Dark-mode tokens for the
bench only (the site has no dark theme). Parts (`board.parts`), wiring
fixed per part: `led15`, `button14`, `light26`, `temp`, `buzzer16`,
`envsensor` (I2C0 on GP20/21), `epd213` (SPI1, GP8-13), `picogo`
(GP2-4, 14-22, 26 - not with `envsensor`), `lcd114` (SPI1 GP8-12, the
backlight GP13, keys GP15/17, joystick GP2/3/16/18/20 - not with `epd213`
or `picogo`: one display at a time), `rgbled` (GP6), `camera`, `wifi`,
`laptop`. The linter refuses unknown parts and two parts on one pin; a
bench script may `press` GP14 (`button14`) and the LCD's seven keys. API, for tests too:
`chunkyPicoBoard.previews/mount/receive/inputs/input/sendLine/ble/started/
reset/unmount/debug/benches/webcam` (the head of the file).

**PIO and WS2812** (DESIGN N2). How PicoRuby really drives a WS2812 on
an RP2040/RP2350: not RMT (`picoruby-rmt` and `picoruby-adafruit_sk6812`
have an ESP32 port only) but **PIO** - `picoruby-pio`, in R2P2's builds for
the Pico boards, whose assembler `PIO.asm { out :x, 1, side: 0, delay: 2 ...
}` is pure Ruby. Both of its mrblib files are vendored (`vendor/pio.rb`,
`pio_state_machine.rb`); `prims.rb` is the C half of 4.0.3
(`PIO::StateMachine.init` with its 23 arguments, `start`, `put_buffer`,
`put_nonblocking`, `tx_level`, `drain_tx`, `freq`/`freq=`, the IOErrors
"Invalid PIO number", "Invalid state machine number", "No space in PIO
instruction memory" - 32 slots per block). `devices/pio.rb`: a state
machine is **not** run cycle by cycle; when its words arrive, its program
has been run once by a small interpreter on an all-ones and an all-zeros
word (OUT, JMP with its conditions, SET, MOV, PULL, side-set with delay,
wrap), which yields the high time and period of a 1 and a 0 on the
side-set (or OUT/SET) pin, at clk_sys / divider (150 MHz on a Pico 2). The
words then become bits (`out_shift_threshold` of each, from the top when
`out_shift_right: false`). `devices/ws2812.rb` decodes them as the chips:
high 150-550 ns a 0, 550 ns-5 us a 1 (sim choice, the datasheet's middle),
shorter is not seen - a state machine left at the default 125 MHz makes
pulses of 16/56 ns, the LEDs show nothing and the bench says so (`ws2812
too_fast GP22 56 16` in the log, worded by pico_board.js); each LED takes
24 bits G-R-B, a line low > 50 us (the end of the burst, or 50 us of world
time after it) latches. A stopped state machine's FIFO fills and the ninth
`put_buffer` word waits for ever, as on the chip (`pio stall put` in the
log). The colours outlast the Pico's reset (World#epd_store, the chips have
power) until `clear`. On top runs the **community gem
[ksbmyk/picoruby-ws2812](https://github.com/ksbmyk/picoruby-ws2812)**
(MIT, commit 6f0b6d2, a RuntimeGem): `html/pico/lib/ws2812.rb`, unchanged
(SHA-256 in `test/pico_sim_test.rb`), a read-only tab of its cells, one copy
for all languages (like `font5x7.rb`); its `require 'rmt'` fails and
`RMT.new` raises NameError, so it takes its PIO path, as on a Pico. The
PicoGo's four LEDs are on GP22 (Waveshare's `ws2812.py`), LED 0 front left
then clockwise (sim choice); the Pico-RGB-LED's 160 on GP6 (Waveshare's
demo; GP7 and GP22 are solder options), LED 0 top left, row-major - the
demo's pattern only reads upright that way. Checks: `board.leds(pin)` -
`colors`, `rgb(i)`, `lit`, `frames`, `note`, `timing` ([T1H, T0H] ns).

**The Pico-LCD-1.14** (DESIGN N1, `devices/st7789.rb`, part `lcd114`): an
ST7789VW as its datasheet has it - commands with DC low while CS is low,
CASET/RASET windows, RAMWR (and RAMWRC) streaming RGB565 high byte first
(COLMOD x6: RGB666), MADCTL: MV exchanges rows and columns, then MX
mirrors the 240 columns and MY the 320 rows (this order makes Waveshare's
landscape `0x70` with its 40/53 offsets and portrait `0x00` with 52/40
land on the same glass, columns 52..186 and rows 40..279 of the RAM; it
also matches Adafruit's 1.14" offsets), BGR, INVON/INVOFF (the IPS glass
shows colours inverted without INVON, as both vendors' init code says),
sleep in/out, display on/off, SWRESET and RST low (back to sleep, display
off; the RAM stays). Sim choice: the glass is drawn so that `0x70` reads
upright. The backlight is GP13's duty (a GPIO high is 100 %). The RAM
survives the Pico's reset (World#epd_store; after power-up: seeded noise);
the backlight pin does not, so after ■ Stop the glass is dark. Keys: A
GP15, B GP17, joystick up 2, centre 3, left 16, down 18, right 20 (V2,
Waveshare's `Pico-LCD-1.14.py`), to GND: inputs `pin<n>` = "1" pressed,
`PULL_UP` needed. The page gets `lcd` posts of the changed rectangle at
most every 33 ms, "x,y,w,h|<4 hex digits a pixel>" in glass coordinates
(the first after a part is attached is the whole glass, so a new page's
copy is complete); `SPI#write` with one String hands it on as it is (a
part says `takes_string?`), no 64 800-element Array. The driver tab
`st7789.rb` (de/en/ja comments) keeps no buffer (a screen is 64 800 bytes):
`fill`, `fill_rect` (clipped; one window, CS low, then one `SPI#write` per
row - at most 480 bytes: a whole screen at once would be 64 800 bytes that
`SPI#write` mallocs a second copy of, ~130 KB against R2P2's 184 KB heap on
an RP2040; `test_lcd_fill_streams_rows_of_at_most_480_bytes`), `pixel`, `rect`, `text(str, x, y, color, bg:, scale:)` (one
window per character), `backlight(percent)`, `ST7789.rgb(r, g, b)`. Checks:
`board.lcd` - `on?`, `visible?` (and a backlight), `inverted?`,
`backlight`, `color(x, y)` (RGB565 in the RAM), `rgb(x, y)` (as the glass
shows it), `count(c)`, `background`, `text?(str, scales = 1..5)` (ink = not
the background), `madctl`, `writes`, `unknown`. PicoRuby's
`JSON.generate` escapes a String char by char - a second for the LCD's
129 600 hex digits - so `World#summary_json` puts big hex in after it
(`raw_mark`; the e-paper's frame too).

**The webcam** (opt-in, DESIGN N4): "📷 Use my webcam" on the camera card
calls `getUserMedia` on the page (video only, 320×240 asked for); every
250 ms the frame is cut to 4:3, scaled to 160×120, turned grey (Rec. 601
luma) and handed to the worker as a binary PGM in hex - input
`camera.frame`, with `camera` = `"webcam"` - and the card shows it as a
viewfinder (`.is-live`). `stand_ins/camera.rb` takes that frame, or the
drawn "chunky" while none has come; a capture logs `camera webcam`. The
drawn pictures stay the default and the fallback: no `isSecureContext` /
`mediaDevices` (plain http on another host), no permission, no camera -
the note under the button says so (`boardWebcamNo`) and nothing changes.
The stream stops on a second click, when a drawn picture is chosen, when
its track ends, and with the page (`unmount`; a permission answer that
comes after the page went, or after a drawn picture was chosen while the
browser asked, stops its stream at once). Frames go to the worker only
while it runs something (`chunkyPicoRuby.busy()`; each run and IRB line
takes the newest frame with its inputs anyway), and only to the worker; pico-epaper's camera text says it is optional and stays in the
browser. 127.0.0.1, localhost and https are secure contexts; a plain-http
address such as `http://88.99.151.170:8011` is not - there the button only
says why not.

**A real Pico** (opt-in, DESIGN N6; `html/pico_real.js`, loaded by
index.html's `ensurePicoBoard` before pico_board.js, which calls
`chunkyPicoReal.attach(figure, bench, t)` for every bench it builds). Two
folded `<details>` under the controls, on the page's main thread:

- **🔌 A real Pico (USB)** on every bench: Web Serial to a Pico running
  R2P2. `requestPort` filtered to R2P2's USB vendor 0x16C0 (a box lists
  every port), opened at 115200 (meaningless for USB CDC; the Web
  Terminal's default). One connection for the page, shown in every open
  panel. `Term` is as much VT100 as R2P2's line editor uses (CR, LF as
  CRLF like the Web Terminal's `convertEol`, BS, CUU/CUD/CUF/CUB/CNL/CPL/
  CHA/CUP, ED, EL, SU/SD, SGR and ?25 ignored, OSC skipped, 24 x 80, 400
  lines above) and **answers the editor's queries** (ESC[5n -> ESC[0n,
  ESC[6n -> the cursor; unanswered, each query waits 500 ms, and a shell
  that got no answer at boot takes the terminal as dumb). East-Asian wide
  characters and emoji take two columns, as in xterm.js (the cursor report
  depends on it). A line field types (+ CR), Ctrl-C - both disabled (and
  their handlers return) while a cell is sent: a byte inside a PicoModem
  frame breaks its CRC. An unplug or read error releases the reader and
  writer and closes the port (`Link#gone`), so Connect works again.
  **Send this cell** (`Link#sendCell`): Ctrl-C, Ctrl-D (leaves irb; only
  prints ^D at the shell), wait for `$> ` on the cursor's line (else irb's
  prompt -> Ctrl-D again, else Ctrl-C, else Enter); then per file one
  **PicoModem** session - capture raw bytes, Ctrl-B, skip to the ACK, wait
  200 ms, FILE_WRITE (size + path), FILE_ACK, CHUNKs of 480 each answered
  by CHUNK_ACK, DONE_ACK with the CRC-32 compared; writes in 32-byte pieces
  20 ms apart; 5 s per answer; ABORT if it fails inside the session - then
  wait for the shell's "[PicoModem] write <path>" and the prompt (the
  editor drops what came before it); the tabs to `/lib/<name>`, the code to
  `/home/chunky.rb` (or `/home/app.rb`, a box: R2P2 starts it at power-up),
  then the path + CR typed, which runs it as a job. With tabs, the main file
  starts with `["/lib/x.rb"].each { |f| $LOADED_FEATURES.delete(f) }; `
  in front of its first line (own line only before `=begin`), so R2P2's
  error line numbers are the editor's (R2P2's require remembers the full path; the simulator clears its
  features per run too); a `show_irb` line (the page's) becomes a comment.
  Every one of these facts is cited by file and line in pico_real.js's head
  and in `tmp/pico-research/PROGRESS.md` (PicoRuby 4.0.3: shell.rb,
  editor.rb, io-console.rb, picomodem.rb, crc.c, require.rb, sandbox.rb,
  machine.c, usb_descriptors.c; picoruby.org's `pages/r2p2/terminal.rb`;
  master's `tools/picomodem.rb`).
- **📶 A real Pico 2 W (Bluetooth)** on benches with the `laptop`: Web
  Bluetooth, `requestDevice({filters: [{services: [NUS]}]})` (BLE::UART
  advertises its 128-bit service UUID), RX ...0002 written without response
  in 20-byte pieces, TX ...0003 notifications put together into lines.
  While it is connected `chunkyPicoBoard.ble()` reports it (`real: true`,
  its advertised name), so `require "ble"`'s `BLE::Adapter#devices` in the
  CRuby cell finds it; `sendLine` goes to it instead of the simulator;
  each line it sends is one `chunky:pico-ble` event (`realBle`) and shows
  on every laptop's screen. Not PicoRuby.wasm's `JS::BLE::UART`: the cells'
  PicoRuby is in a worker, which has no Web Bluetooth. Disconnect says
  "Not connected" (`BleLink#close` sets `closing`, so its own
  `gattserverdisconnected` is not "went away"); `onGone(link)` is ignored
  for a link that is no longer the current one; a failed GATT setup
  (service, characteristic, notify) disconnects.
- **Degrades**: not `isSecureContext` (plain http such as
  `http://88.99.151.170:8011`) -> a note naming https and localhost; no
  `navigator.serial` / `.bluetooth` (Firefox, Safari) -> a note naming the
  browsers that have it; Android (Chrome 138+ has `navigator.serial`, over
  Bluetooth only) -> the same note (`why: "phone"`). No button then. The panels' strings are
  `boardReal*` (de/en/ja; `chunkyPicoReal.lib.EN` is the English fallback,
  kept equal to `ui.en` by the test). pico-deploy's last cell explains it
  all to the learner (and the safety: only a device picked in the
  browser's chooser, only while the tab is open), pico-ble's Web Bluetooth
  item points to it.
- **Untested on hardware.** The tests: `node test/pico_real_test.mjs`
  (CRC vectors, frames, Term, `Link` against `test/pico_real_fakes.js`'s
  FakeR2P2 and against PicoModem's own device code - `test/vendor/
  picomodem.rb`, 4.0.3 unchanged, SHA-256 checked, run under CRuby by
  `test/pico_real_device.rb` with stdin/stdout as the port -, BleLink
  against a FakeBluetooth) and `test/pico_real_ui_test.mjs` (the panels
  per capability in de/en/ja, connect, Send with and without tabs, irb,
  app.rb, unplugging, disconnect; Bluetooth with the CRuby cell; with the
  fakes injected by `addInitScript`). Open on hardware: whether Chrome's
  Web Serial needs DTR set for TinyUSB to send (the Web Terminal does not
  set it), whether 32-byte pieces are needed on the RP2350, whether
  `$LOADED_FEATURES` is shared between the shell's jobs, whether the shell
  is the first of the 3 CDC ports in every OS's list (pico-deploy says
  "normally the first - try the next if no `$>` comes").

**The bench script** (`"bench"` on a cell) applies inputs at fixed times
in the Ruby world - presses, slider values, BLE lines, the arena's layout,
Wi-Fi off - on the page and in the harness alike, so an exercise with input
parts is deterministic. **Checks** get `board`, a `PicoRubyCells::Board`
built from the world's summary that the worker returns with every answer:
`writes`, `level_at(pin, ms)`, `pulses`, `gaps`, `pwm`, `buzz`, `onboard`,
`i2c`, `epd.refreshes / frame.black?(x, y) / black_count / text?("Hi")`
(the 5×7 font), `robot.hit? / gap_cm / traveled_cm`, `http`,
`http_json(host)`, `wifi_connected?`, `ble.rx / tx / lines`. Keep
`refreshes >= 1` in e-paper checks: the frame survives runs, so a demo's
picture must never satisfy an exercise.

**Tabs** (more files in one cell, `tabs` in §3): the shell renders a WAI-
ARIA tab list (`View.cell_html`; arrow keys move, 🔒 on read-only tabs),
`initCell` with a read-only flag, `setCellTabSrc` fetches `src` tabs,
`getCellTabs` hands all of them to the run. The worker writes them to
`/lib/<name>` with `$LOAD_PATH = ["/lib"]`, as R2P2 does, and clears their
`$LOADED_FEATURES` per run; an error in a tab comes back as `name.rb:line`
and marks the line in that tab (`markCellTabLine`). An editable tab is
saved under `Store.tab_key` (the cell's key + `~name`, §6a) and restored by
the lesson's reset. The drivers live in `html/pico/lib/<lang>/`, one copy
per language with translated comments; the linter requires the code to be
equal across languages modulo comments.

**The laptop's side** (lesson `pico-ble`): a cell with `"engine":
"cruby"` runs on the kernel. `require "ble"` loads `html/pico_laptop.rb`
(a `BrowserGems` shim): the blockless subset of the `ble` gem 1.0.0 -
`BLE::Adapter` (`devices` lists the Pico while a cell of the lesson runs
`BLE::UART#start`, from `chunkyPicoBoard.ble()`), `Device#connect`,
`#[]=(svc, char, value, raw:)` (→ `sendLine`), `#subscribe { |bytes| }`,
and `DBus::Main` / `DBus::SystemBus.instance` with a `run` that returns
at once. The page calls the kept blocks on each `chunky:pico-ble` event
(`ChunkyApp#pico_laptop_notify`) and appends what they print to that
cell's output. `pico[nus, rx, raw: true] = v` does not parse since Ruby
3.4 (no keywords in an index assignment), so the lesson writes
`pico.[]=(nus, rx, v, raw: true)` and says why. A line the laptop sent is
not sent again to the next run (`mount` drops `ble.line`).

**Facts from PicoRuby 4.0.3's C that differ from its docs** (the lessons
follow the C; re-check on an update): `ADC#read` returns volts (0..3.3),
like `read_voltage`; `CYW43.connect_timeout`'s timeout is in seconds and a
failure raises `CYW43::ConnectTimeout`; `Net::HTTP.get_response` returns
the `Net::HTTP` object (use `Net::HTTP.new(host, 443)`, `use_ssl = true`,
`get(path)`), and a chunked body comes through undecoded; a button pin
without `PULL_UP` reads 0 (the pads start with the pull-down on);
`PWM#duty` clamps to 100. PicoRuby's compiler dies on a big nested array
literal - `font5x7.rb` is a hex heredoc for that reason. A tab's first
line must not contain `Encoding: x` (CRuby reads it as a magic comment in
the harness).

**Simulation choices, not facts** - the lessons call them "in this
simulation": robot speed (a quarter turn ≈ 390 ms at speed 50) and IR
range (≈ 12 cm), the ADC noise (±2 LSB), the Wi-Fi access point and its
address, chunk sizes, the camera (PicoRuby has no camera driver; the
pictures are our own drawings), error messages the C source has no literal
for, the WS2812's 550 ns threshold, the PicoGo's LED order, which way the
LCD's glass sits in its controller's RAM, and that PIO is measured, not
run. **Nothing has been tried on a real Pico** yet (the ST7789 driver,
the WS2812 gem and the page's USB and Bluetooth links included): the drivers follow the
datasheets and Waveshare's demos and are tested in the simulator only. A
hidden browser tab throttles timers, which stretches `sleep_ms`; the
checks' tolerances are wide, the harness is exact.

**How to add a part:** a device class in `pico_sim/devices/` (its `state`
for the bench, its summary for `board`; `flush` for what is still on
its way when the run ends, `on_pio` for a PIO pin), registered in `PARTS` with its
pins; the pins in `test/pico_lint.rb`'s `PART_PINS` (and `INPUT_PARTS` if a learner can change it); its drawing, wiring and
controls in `pico_board.js` (`PARTS`, `buildControls`, `render`), ui
strings `board*` in all three languages (main.rb hands every `board*` key
to the bench; then `tools/build_embed_ui.rb`); a `Board` method if checks
need it; a case in `test/pico_sim_test.rb`, one demo cell in
`tmp/pico-lessons/make_bench.rb` for `pico_bench_shots.mjs`.

Tests: `ruby test/pico_sim_test.rb` (the simulator under CRuby),
`ruby test/pico_harness.rb [--demos]` (the exercises; check_harness.rb
delegates to it), `ruby test/pico_laptop_test.rb`, `node
test/pico_wasm_test.mjs` (probes, parts and every demo cell on real
PicoRuby.wasm, ~2 min), and against a dev server `node
test/pico_lessons_test.mjs [de] [en] [ja]` (every lesson in a browser,
~2 min per language; `SHOTS=dir` saves screenshots),
`node test/pico_real_test.mjs` and `test/pico_real_ui_test.mjs` (a real Pico,
above), `test/pico_board_test.mjs` and `test/pico_bench_shots.mjs` (on the lesson
files in `tmp/pico-lessons/`; the shots include the LCD with a key held,
the matrix and the PicoGo's LEDs, also narrow and dark), `test/pico_extras_test.mjs` (pico-deploy's
tables at 360 px and desktop, the static previews, the webcam with
Chromium's fake camera and its fallbacks; `SHOTS=dir`). Lesson files are written by generators
there (`gen_group1.rb` .. `gen_group3.rb`) and put into lessons.js by
`tmp/insert_pico.js`, their SOLUTIONS by `tmp/insert_solutions.rb`.

## 6s. IronRuby: .NET in the page (lesson `ironruby`)

Lesson `ironruby` (`"engine": "ironruby"`, `"live": false`, after
`picoruby`) runs its cells on **IronRuby 4.0** - Ruby written in C#, on
the DLR - from the `wasm` branch of
[Largo/ironruby](https://github.com/Largo/ironruby): .NET 10's browser-wasm
runtime (Mono, AOT-compiled), Prism compiled to WebAssembly, IronRuby's
standard library in a zip. What the lesson shows off is .NET interop: QRCoder
(NuGet, MIT) makes a QR code as PNG bytes, the `module_matrix` drawn with
`puts` and as SVG in bacon colours, a Swiss QR-bill (nested C# classes,
static factories, enums, `System::Decimal`, `nil` for `null`),
`System::Numerics::Complex` with C# operators (a Mandelbrot in text), and
Markdig (NuGet, BSD-2-Clause) with `using_clr_extensions`. The exercise:
`qr_svg(text, cell = 6)`, one `<rect>` per dark module.

- **Not in git.** `tools/vendor_ironruby.rb` puts the bundle (105 files,
  70 MB, 20 MB as the `.gz` copies it writes) and the two NuGet DLLs into
  `html/assets/ironruby/` (gitignored), every file checked against the
  SHA-256s in `tools/ironruby.json`; the nupkgs come from nuget.org, checked
  too. Stock the host once with `ruby tools/vendor_ironruby.rb --from
  <ironruby checkout>/wasm/dist` (built from the commit the JSON names:
  `wasm/build.sh`, AOT, ~8 min); that keeps the bundle in `.cache/ironruby/`,
  from which `tools/after_deploy.sh` reruns it (a no-op while current). A
  new IronRuby build: `--pin --from DIR`, set `"commit"`, rerun with
  `--from`. It writes `MANIFEST.json` (the sizes the progress bar counts),
  `NOTICE.md`, `IRONRUBY_VERSION.txt` and `licenses/` (from
  `tools/ironruby-licenses/`, in git). `--check` says whether it is the
  pinned one.
- **nginx**: `location ^~ /assets/ironruby/` - `Cache-Control: no-cache`
  (.NET's file names carry no hash, so a cached `dotnet.native.wasm` must
  not meet a newer `dotnet.js`; unchanged files are a 304), the types
  (`.wasm`, `.dll`, `.zip`), and `gzip_static` sends the `.gz` copies. The
  official nginx image has no brotli, so the dist's `.br` files are not
  copied.
- **The worker** (`ironruby_worker.js`, a module Worker started by
  `ironruby_lab.js`'s `ensureIronRuby` when the lesson opens -
  `Course#ironruby?` in the shell; no other lesson loads a byte of it):
  imports `assets/ironruby/ironruby.js` (the bundle's `bootIronRuby`, which
  sets `dotnetSidecar` so dotnet.js boots inside a worker), loads
  `nuget/QRCoder.dll`, writes `ironruby_lab.rb` to
  `/ironruby/lib/lab_display.rb` and requires it (no cell file name, so a
  cell's line numbers are its own), then `reset` (no locals). Markdig.dll
  loads the first time a cell (or a cell above it) names `Markdig`. The
  progress bar: `fetch` is wrapped and counts the decoded bytes of the
  manifest's files as they arrive - a PerformanceObserver only heard of
  them after .NET's start, which holds the thread. At 99 % the status line
  says "IronRuby is starting" (about 2 s of .NET and the `ruby4.rb`
  prelude). Measured on the dev box: 20.4 MB over the wire, ready 3.4 s
  after the lesson opened with an empty cache; cells 100-560 ms.
- **One binding**, as CRuby's: IronRuby's `run` keeps the top-level locals,
  so the kernel (`start_ironruby_run` in `main.rb`) sends the cells above
  that have not run in the worker yet along (`EarlierCells`, as the JRuby
  lesson does), and they run first, quietly. `chunkyIronRuby.reset` (a new
  page, ↺) sends `fresh` (`ir.reset()`: the locals go, methods and
  constants stay - the "already initialized constant" warnings of a cell
  run again are filtered out of its output).
- **Answers** come as `chunky:ironruby` events and are shown by
  `show_picoruby_run` (values as `PicoRubyCells::Value`, errors as CRuby's
  class of that name, CRuby's Prism explains a syntax error before the
  code goes out). The pictures: `show_png` / `show_svg` / `show_html` in
  IronRuby print `\u0001LAB:<kind>:<base64>` lines; `IronRubyCells.split`
  (`ironruby_cells.rb`) takes them out of the output and shows them below
  it (PNG at its own size, SVG, HTML in an `<iframe sandbox="">`). Output
  with `█` gets `.qr-art` (line-height 1, black on white: it scans).
- **The check has two halves**: the exercise cell's `"probe"` is IronRuby
  code the worker runs right after the learner's (it calls `qr_svg`, as a
  lambda so it leaves no locals); its inspect reaches the CRuby `"check"`
  as the local `probe`. The check wants `[true, true, ...]` (an `<svg>`
  whose `<rect>`s with an `x` sit exactly on the dark modules QRCoder
  makes for "Chunky Bacon" - 328 of them, at the cell size the svg's
  `width` implies; a background rect without `x` is fine, a rect for every
  module or for the light ones is not) and `module_matrix`/`ModuleMatrix`
  and `CreateQrCode`/`QRCodeGenerator` in the code.
- **Stopping**: 30 s per run, and ■ Stop in the cell's output while it runs;
  both end the worker and start a new one at once (cached: about 1.5 s),
  and the message says the variables are gone.
- **Gotchas the lesson teaches** (IronRuby, not wasm): enum values are
  methods (`ECCLevel.Q`, not `ECCLevel::Q`); a snake_case name with a
  two-letter word does not round-trip (`create_qr_code` -> `CreateQRCode`,
  but C# says `CreateQrCode`), use the C# spelling; Ruby has its own
  `Complex`, so .NET's gets a constant (`NetComplex`); C# extension methods
  need `using_clr_extensions`.
- **Found on the way, for IronRuby upstream** (not blocking):
  `RubyUtils.TryUnmangleName` should round-trip the names `methods`
  lists (`create_qr_code` is listed and is a NoMethodError);
  `gen.CreateQrCode(bill)` with a `SwissQrCode` payload came out
  ISO-8859-1 and version 10, although the payload asks for UTF-8 and level M
  - possibly IronRuby picking another overload; the lesson passes
  `CreateQrCode(payload, bill.ecc_level, true)` (UTF-8, verified with
  qr_reader); once any code runs `refine Object` every call is ~50x slower
  (not used here); the `wasm` branch is not built by IronRuby's CI.
- Offline mode (§6c) does not include the runtime: offline, the lesson
  says IronRuby could not be loaded. Not in the workshop or the embed.
- **Deploy to chunkybacon.idogawa.com**: the Hetzner hook rsyncs
  `html/assets/ironruby/` there after `html/assets/spinel/`
  (`publish_ironruby`; a failure leaves the retry marker, like Spinel's).
  The host's `.cache/ironruby/` was stocked once with `--from` on
  2026-10-17. Never run the vendor tool on the Linode.
- Tests: `test/check_harness.rb` runs every cell above the exercise, the
  starter and both solutions on the real bundle under Node
  (`test/ironruby_node.mjs`, ~3 s per language; skipped when
  `html/assets/ironruby/` is missing); `test/ironruby_test.mjs` the rest in
  a browser (boot and its bar, every cell's output and pictures, the
  exercise, a cell run first, ■ Stop, a new page).

## 6z. TruffleRuby: a JIT in a real Linux (lesson `truffleruby`)

Lesson `truffleruby` (`"engine": "truffleruby"`, `"live": false`, after
`ruboto`) runs its cells on **TruffleRuby 40.1** - GraalVM's Ruby, with the
Graal JIT compiler - inside a real **Linux**: [unkernel](https://github.com/pithings/unkernel)
compiles Linux 7 to WebAssembly and emulates an aarch64 CPU for its
programs (kwemu, with its own JIT to wasm). TruffleRuby there is the
unmodified `linux-aarch64` native standalone release. What the lesson shows:
Linux underneath (`/proc/version`, `uname -m` → aarch64, files in `/tmp`,
`spawn` and `Process.pid`), the JIT making `fib(20)` go from ~400 ms to
~2 ms within some 20-30 rounds (the rounds just before get *slower*: the
compiler shares the one emulated CPU), `fib(25)` staying compiled, blocks vs
`while` (both compiled, `while` far ahead), deoptimization (`add` hot on
Integers, then a String). The exercise: `collatz_steps` and
`longest_collatz(10_000)` (probe `[111, 0, [6171, 261]]`).

- **Not in git.** `tools/vendor_truffleruby.rb` fetches the pins of
  `tools/truffleruby.json` into `.cache/truffleruby/` (the npm package
  `unkernel`, TruffleRuby's aarch64 tarball, four Debian 13 arm64 packages
  from snapshot.debian.org for glibc + the C.utf8 locale - unkernel's base
  system is busybox, TruffleRuby needs glibc), builds the disk image with
  `mkfs.erofs` (zstd; `-T0 --all-root` and a fixed UUID make it
  **reproducible**, and its SHA-256 is pinned too) and puts into
  `html/assets/truffleruby/`: `unkernel-<version>/` (the SDK's browser
  files, `.gz` copies of `.wasm`/`.mjs`), `truffleruby-<sha16>.erofs`,
  `MANIFEST.json` (names those two, and `boot_bytes` for the bar),
  `NOTICE.md`, `licenses/`. Needs erofs-utils on the deploy host (installed
  on the Hetzner box 2026-12-07). A new TruffleRuby or unkernel: change the
  pins, `--pin` (rebuilds and pins the image), commit. `--check`;
  `--harness` fetches the same release for x86_64 for the harness.
- **nginx**: `location ^~ /assets/truffleruby/` sends the versioned files
  `immutable` for a year (the image is read by range requests - blocks of
  an old image must never meet a new one, hence the hash in the name), only
  `MANIFEST.json` is `no-cache`. Range requests pass Traefik on the Linode
  unchanged (checked).
- **Several CPUs, isolation on demand** (2026-12-07): shared memory needs a
  cross-origin isolated page, but isolating the whole course breaks the
  JRuby lesson's Swing bonus (CheerpJ loads its own cross-origin frame,
  cjrtnc.leaningtech.com/…/c.html, which sends no COEP: blocked). So only
  a course page loaded with `?coi=1` gets `COOP: same-origin` + `COEP:
  credentialless` (nginx maps `$chunky_coop`/`$chunky_coep` on
  `$arg_coi:$uri`; Roda `page` with `?coi=1` or for the permalink
  `/xx/truffleruby` itself); every script always carries COEP (a worker in an
  isolated page needs it, elsewhere it does nothing), `/assets/truffleruby/`
  too. `truffleruby_lab.js#isolate`: opening the lesson in an unisolated
  page loads it once more with `?coi=1` (sessionStorage `chunkyCoiTried`
  stops a loop where that does not help - Safari ignores `credentialless` -
  and in frames it never tries). `jruby_lab.js`: the Swing button in an
  isolated page reloads without `coi` and starts the bonus there
  (sessionStorage `chunkySwingStart`). The worker boots unkernel inline with
  `cpus: min(4, cores - 1)` when `crossOriginIsolated` (SMP kernel, a Worker
  per CPU), else 1; the status line shows the count. Headless Chromium:
  JIT cell 8.2 s → 1.1-1.6 s (Graal compiles on another CPU), threads cell
  ~3.4 of 4 cores busy. Browser suites with the *whole* site isolated failed
  only as they do on the unisolated live site (plus the Swing bonus, hence
  on demand). It needs JSPI (current Chrome, Edge, Firefox, Safari;
  `checkSupport()` - otherwise the status line says TruffleRuby could not
  be loaded).
- **Live displays**: `show_live(title, rows:, stats:, final:)` in the guest
  (truffleruby_kernel.rb) writes a `live` field at once (at most 10/s, a
  hand-rolled JSON - the json gem takes seconds to load there); the worker
  forwards it, `truffleruby_lab.js` draws a card (stats as chips, a bar per
  row; on screens under 30rem the label goes above its bar; everything
  escaped) into the running cell's output and passes the last one with the
  answer (`detail.live`), which main.rb keeps (`shown:`, only if it starts
  with the card's own div). Helpers on top, in the page's language (RUN
  carries it: `RUN <n> <lang>`): `show_rounds(title, times)` (JIT cell) and
  `watch(title, labels, progress, of:) { work }` (threads cell: runs the
  block in a thread, draws a bar per job and one per CPU from /proc/stat
  every 0.5 s - faster polling cost the threads visibly - and returns the
  seconds). They exist only on this page; the offweb box says how to run
  the demo without them.
- **CRuby against TruffleRuby, live** (2026-12-08): a second image,
  `cruby-<sha>.erofs` (tools/vendor_truffleruby.rb `build_cruby_image`:
  `/usr/local` of the pinned arm64 Docker image `ruby:4.0-slim` - same
  Debian 13 glibc as the TruffleRuby image - plus libz/libgmp/libcrypt/
  libyaml/libffi/libssl/libcrypto in `deps/`; needs docker on the deploy
  host, only to pull and export; reproducible, SHA pinned), attached as
  `/dev/wdb` and mounted at `/usr/local` (read only when used). `ruby` on
  PATH is TruffleRuby's - use `/usr/local/bin/ruby`; the kernel's `RUBIES`
  names both (check_harness points them at the native ones). Kernel helper
  `race(script, rubies:, labels:, of:)` runs the script with each Ruby in
  turn (each gets every CPU), reads its "@ n1 n2 …" progress lines and
  shows a card per Ruby (`show_live` slots): the cores *that* Ruby uses -
  its own /proc/<pid>/stat time, not /proc/stat (the page's TruffleRuby
  compiles alongside and made CRuby look like 2.5 cores) - and a bar per
  job. Two races in the lesson: Benoit's demo in small (4 threads
  JSON.parse + 4 ERB via def_method, 40 iterations) - **CRuby wins here**,
  ~5-6 s at 0.9 cores vs TruffleRuby ~19-21 s at 2.4 cores (warm-up with an
  emulated compiler, C-ext upcalls, Serial GC; warmed up CRuby is still
  ~3.5x faster in the emulator), the prose says why and quotes the talk's
  6.5 cores on Oracle GraalVM; and 4 threads of fib(24) x 20 - TruffleRuby
  ~3.5 s vs CRuby ~13 s. Live frames of the cells above (run first) are
  ignored until the cell's own `begin`.
- **Blocks cell (each vs while), after Benoit Daloze's feedback on X
  (2026-12-08, gist eregon/3793b847844743abcf52cfdb90507590)**: once fully
  compiled `(1..n).sum { }` is as fast as the `while` loop (natively 2224 vs
  2237 i/s for n = 1M; warm in < 1 s, compiling squares_each with inlining
  ~44 ms; the browser is ~15-40x slower). The cell (n = 200_000) runs until
  both are within ±20 % three rounds in a row, at most 40 s
  (`show_pair` live card), ~15 s in headless Chromium; the old version (15 s,
  later 10 s) stopped before and the prose wrongly said `while` wins.
- **Time limit per cell**: the kernel writes `begin` when the cell itself
  starts (after the cells above); the lab then restarts its 60 s timer.
  The cells above get 240 s together (a phone is slow); stopped while they
  ran, the answer has `phase: earlier` and says so (ui
  `truffleStoppedEarlier`). Found on a phone: running the threads cell
  first hit the old 60 s limit inside the cells above.
- **Races are three-way since the fact check (PR #56)**: `RUBIES` = CRuby,
  CRuby + `--yjit` (YJIT works under unkernel, the arm64 build has it) and
  TruffleRuby; commands are Arrays. The summary names the fastest against
  each other Ruby (`faster_than` / `tie` under 10 %). In the browser YJIT
  and TruffleRuby are about even on the compute race; the prose gives the
  native numbers (docs/facts/truffleruby.md, tools/bench/). Every number in
  the lesson has a ledger row there - see .claude/skills/fair-claims.
- **The threads cell measures "processors at once"** = the job threads' own
  CPU time (`CLOCK_THREAD_CPUTIME_ID`) / wall time - not a sequential vs
  parallel wall-clock race: in the emulator the JIT compiler keeps working
  in the background (one job thread: it gets half the CPU; four: a fifth),
  which made "one after another" look slow even on one CPU (1.4-1.9x on 1
  CPU!). Measured (headless Chromium): 4 CPUs ~1.7-2.2, 1 CPU ~0.7, also
  when the cell runs first on a fresh page. Allocation-heavy jobs (JSON,
  ERB) barely scale here - the Community edition's Serial GC stops every
  thread - so the cell computes (fib(27) x 20 per job, one Array slot per
  job: a shared Hash made it worse). Separate processes in the same guest
  scale 3.1x, TruffleRuby threads ~2x: the emulator's cost of shared-memory
  threads.
- **The worker** boots unkernel's base system with the image as `/dev/wda`
  (no distro: Debian would add 13 MB), mounts it at `/tr`, links
  `/lib/ld-linux-aarch64.so.1` to `/tr/glibc/`, writes
  `truffleruby_kernel.rb` to `/root/kernel.rb` and starts it with
  `vm.spawn` on pipes (`LD_LIBRARY_PATH`, `LOCPATH`, `LANG=C.UTF-8`).
  **One TruffleRuby process** for all cells, so compiled code survives from
  cell to cell. Its protocol (stdin: `RUN <n>` + length-prefixed blocks:
  the earlier cells, the cell, the probe; `FRESH`; stdout: `key size\n
  bytes` fields up to `END`): see the kernel's header. Output (puts, warn,
  a `system`'s child) goes to a file, fds 1 and 2 pointing there during the
  cell. Measured on the dev box: ready 2.5 s after the lesson opened (74 MB
  decoded, of it ~4.8 MB gzipped kernel), the fib cell ~8 s, the exercise
  ~4 s.
- **■ Stop / 60 s limit = Ctrl-C** (`Subprocess.kill("SIGINT")`): the cell
  ends with Interrupt, *the variables stay* (unlike IronRuby). Only when no
  answer comes within 5 s is the worker ended and a new one started
  (`restarted`: the variables are gone). TruffleRuby itself dying (e.g. out
  of guest memory, 1 GiB) restarts the process in the same Linux.
- **main.rb**: `truffleruby?`, `start_truffleruby_run`, `truffleruby_answer`,
  `show_truffleruby_run` mirror IronRuby's (§6s): cells above go along
  (`EarlierCells`), answers come as `chunky:truffleruby` events and are
  shown by `show_picoruby_run`; the exercise's `"probe"` runs in
  TruffleRuby, its inspect is the CRuby check's `probe`.
- **Tests**: `test/check_harness.rb` runs every demo cell, the starter,
  `TRUFFLERUBY_WRONG` and the solutions on a *native x86_64* TruffleRuby of
  the same release through the same `truffleruby_kernel.rb` (skipped
  without `--harness`'s download; the 15 s blocks cell makes it ~90 s for
  all five languages); `test/truffleruby_test.mjs` the lesson in a browser
  (boot and bar, every cell's output, the JIT really getting faster, the
  exercise, syntax/runtime errors, a cell run first, ■ Stop keeping the
  variables, no worker for other lessons).
- Not offline (§6c) and not in the embed (§6k). The deploy hook publishes
  `html/assets/truffleruby/` to the Linode (`publish_truffleruby`; skipped
  while the directory does not exist). The live checkout's
  `.cache/truffleruby/` was stocked on 2026-12-07.
- **Threads** (after deoptimization): a small version of Benoit Daloze's
  Helvetic Ruby 2026 demo (slides on eregon.me; the demo's code is not
  published, slide 17 has its skeleton) - in the page 4 fib jobs in 4
  threads (see "processors at once" above; the talk's JSON/ERB jobs scale
  badly under the Community edition's Serial GC, and the prose says so).
  The prose gives warmed-up
  measurements from the 8-core Hetzner box (/tmp/par/bench2.rb, 10 s steady
  state after 5 s warm-up, ERB compiled into a method with def_method):
  8 threads ERB, pages/s - CRuby 4.0 256 (1 core), TruffleRuby 40.1.1
  Community 529 (4.5 cores), Oracle GraalVM edition 1038 (7.8 cores);
  1 thread: CRuby 248, Community 195, Oracle 295. JSON.parse (C ext) runs
  in parallel but stays slower than CRuby (Community 51/s vs 101/s at 8
  threads). The browser runs the Community edition (license).
- Honest numbers: everything is emulated - an interpreted `fib(20)` round
  is ~400 ms here, a few ms on a laptop; the lesson says so and shows the
  ratio, not absolute speed.

## 6n. Spinel: a compiler in the page (lesson `spinel`)

[Spinel](https://github.com/matz/spinel) is Matz's ahead-of-time compiler:
whole-program type inference, C out, a C compiler for the rest. Lesson `spinel`
runs all of it in the learner's tab, as WebAssembly:

```
cell: plain Ruby ("spinel": true)       (main.rb wraps it: spinel(code) -> spinel.rb)
  CRuby runs the program here first: ChunkySpinel.oracle, its output captured
  -> what the check reads (result.output), and what the page compares with
  -> chunkySpinelMount(id, ...)           (shell/spinel.rb, the page: PicoRuby)
       spinel/boot.js?role=compiler (PicoRuby in a worker, one for the page):
         spinel.wasm -c --print-build  /work/main.rb -> /work/main.c   ~10-300 ms
         clang (@yowasp/clang)  main.c + libspinel_rt.a -> main.wasm   ~2-4 s
       spinel/boot.js?role=run (one per run, stopped after 10 s): main.wasm  ms
```

- **Not in git.** `html/assets/spinel/` is built by `tools/build_spinel.rb`
  and gitignored. It is pinned by `tools/spinel.json` (the Spinel commit, the
  prism gem it parses with, the `@yowasp/clang` version and its sha512) and
  stamped with a hash of the pins and the tool: the deploy runs it every
  time (`tools/after_deploy.sh`, §1) and it does nothing while the stamp in
  `html/assets/spinel/manifest.json` is current; `--check` says whether it
  is. A new Spinel: `ruby tools/build_spinel.rb --update` writes the newest
  commit of matz/spinel into `tools/spinel.json` and builds it; test the
  lesson (`BASE=... node test/spinel_test.mjs`, in a browser, or by hand), then the
  page), commit `tools/spinel.json`, push - the host builds the same.
- **The build** needs Ruby (3.3+) and the network - no C compiler, no Node.
  clang is `@yowasp/clang`, the very LLVM the page runs: its
  `gen/llvm.core.wasm` is a WASI preview 1 command (every LLVM tool in one,
  the tool's name the first argument), which the tool runs through the
  `wasmtime` gem (pinned in `tools/spinel.json`; installed into
  `.cache/spinel/gems` when it is missing, prebuilt for Linux, macOS and
  Windows on Ruby 3.3-4.0). Its 75 MB are compiled once (~35 s) and kept as
  a `.cwasm`. clang's driver cannot start processes in WASI, so it is asked
  for its plan (`-###`) and each step runs as a tool of its own, as
  YoWASP's own `runClang` does. The tree clang sees as `/` is
  `.cache/spinel/fs/` (Spinel's sources, patched, prism, clang's resources
  at `/usr`). wasmtime holds Ruby's GVL while wasm runs, so the compiles
  run in child processes of the tool (`--worker`, fed one job at a time
  over a pipe; `--jobs N` or `SPINEL_JOBS`, default cores - 1, at most 8):
  a compile is 0.1-0.2 s there, about a fifth of what the same clang takes
  under Node, and the objects are byte for byte the same. Everything
  is fetched by version and checked (codeload tarball of the commit, the
  prism gem from rubygems.org as `make deps` takes it, the npm tarball
  against its sha512) and kept in `.cache/spinel/` with every compiled
  object, keyed by its source, its command line, the Spinel commit and the
  page's headers (below; an object depends on headers its source does not
  hash, so a new commit recompiles everything); objects no longer used are
  deleted after a build. A rebuild after a change of the tool alone takes
  seconds, a new Spinel commit a few minutes (ed262c0: 147 files, 5.5
  minutes on 7 workers). The Makefile is read for its lists (`SPINEL_OBJ`,
  `SP_PARSE_COMMON_OBJ`, `RT_MEMBERS`, `RE_SRC`, `BUNDLED_NATIVE_OBJS`,
  `PRISM_FLAGS`, `PRISM_EXCL`) and `mk/wasm.mk` for which packages get a
  `_wasi.o` (its `BUNDLED_NATIVE_WASI_OBJS` filter: not openssl, ffi, pty),
  so a file Spinel adds is picked up; a flag it adds is not. The flags
  mirror the Makefile's rules (compiler: `-Werror=return-type
  -Werror=implicit-function-declaration -Isrc -Ibuild/csrc` + prism's
  include; parser objects also `PRISM_FLAGS`; `inline_rbs.c` built as
  `inline_rbs_no_rbs.o`, there being no vendor/rbs) and `mk/wasm.mk`'s
  `WASI_CFLAGS` (`make wasm-rt`, Spinel's own WASI build: the runtime only,
  never the compiler) - compare with those when one breaks.
  `lib/spinel_rt_responds_generated.h` (sp_poly_cold.c's respond_to?
  tables) is generated as the Makefile does, by running Spinel's
  `tools/gen_respond_to_tables.rb` with the host Ruby (needs the prism
  gem, default since Ruby 3.3; under a second) in the unpacked tree; it is
  in spinel-files.tar too. `build/csrc/sp_rt_names.h` follows the
  Makefile's grep (the generated header included, `cext` left out).
- **What the build makes**, in `html/assets/spinel/<stamp>/` (a folder per
  build: nginx lets browsers cache .wasm/.tar files heuristically, so new
  contents get a new address; `manifest.json` beside it, revalidated like
  all .json, names the current one; the previous folder stays for open
  tabs): `spinel.wasm` (the compiler: src/, libprism, the regexp engine,
  20.3 MB, 5.0 MB gzipped at ed262c0 - 9.6/2.3 MB at 9d197f2),
  `spinel-files.tar` (what it and clang read: `builtins/`, `packages/*.rb`,
  `lib/` headers, the runtime archive `lib/wasm32-wasi/libspinel_rt.a`
  (4.5 MB), the bundled packages' `*_wasi.o`; 9.4 MB, 2.5 MB gz), `clang/`
  (YoWASP's bundle.js and LLVM as WebAssembly, 75 MB, 22.6 MB gz;
  `llvm-resources.tar` cut down to the wasm32-wasip1 C sysroot, 1 MB gz):
  about 31 MB gzipped in all (the lesson's "about 27 MB" was 9d197f2's).
  Each file over 256 KB has its `.gz` for gzip_static.
- **What the tool adds for wasm32**: Spinel builds only its runtime for
  WASI, and against the wasi-sdk (34); the page builds the compiler too,
  against YoWASP's older wasi-libc. So:
  - for the compiler, `build/csrc/wasi/` (first on its include path):
    `spawn.h` (`PAGE_SPAWN_H`; wasi-libc has none, main.c and unit_cache.c
    include it) and a `stdlib.h` that declares `mkdtemp`
    (`PAGE_STDLIB_H`; -Werror=implicit-function-declaration), with
    `system`/`mkdtemp`/`posix_spawn*` stubs answering ENOSYS
    (`PAGE_HOST_C`; called only to drive cc or run a program, which the
    page never asks of it);
  - `lib/wasi/sp_page.h` (`PAGE_H`), force-included into the runtime and
    every program (`-include`): `flockfile`/`funlockfile`/`ftrylockfile`
    as nothing (wasi-libc declares them only for its threaded build; one
    thread here), `F_DUPFD_CLOEXEC` (6, as in wasi-sdk 34) and prototypes
    for `pipe`/`dup`/`dup2`, which `lib/wasi/sp_page.c` (`PAGE_C`, in the
    runtime archive beside Spinel's own `sp_wasi.c`) defines as ENOSYS -
    the wasi-sdk's libc has them, YoWASP's not, and sp_fiber.o (linked
    into every program) calls them;
  - `PATCHES`, source fixes as [file, anchor, text], is empty since
    ed262c0: the one it had (a prototype for `emit_int_flt_rel`) went when
    Spinel declared it and turned on -Werror=implicit-function-declaration.
    A patch whose anchor is gone stops the build; one Spinel made
    unnecessary is skipped.
  The compiler and every program link with `--fatal-warnings`, so a
  signature mismatch is a build error, not a trap in the lesson. At
  ed262c0 a whole-archive link of the runtime still leaves `fchown`,
  `getpgid`, `pause` and `setsid` undefined (not in the wasi-sdk's libc
  either: Spinel's gap) - a program that reaches them fails to link.
- **The page's half is Ruby, on PicoRuby.wasm** - the widgets on the page
  and the compiler in workers:
  - `shell/spinel.rb` (in the shell's manifest): `SpinelUI` draws the
    widgets into the element the kernel names
    (`chunkySpinelMount(id, source, output, error, ms)`,
    `chunkySpinelIrb(id)` - plain strings, the shell's rule), starts the
    compiler's worker when the lesson opens (`preload`, from `App`'s
    render) and a worker per run, stopped by a Task after `RUN_LIMIT`
    (10 s). Everything is callbacks on `sync: true` listeners; nothing
    suspends in a handler. `SpinelSession` is IRB (below), plain Ruby.
  - `spinel/boot.js`, the one JavaScript file: PicoRuby.wasm in a worker
    (`?role=compiler` | `run`), the role's files from `spinel/manifest.txt`
    joined into one task as `shell/loader.js` does, init.iife.js's
    scheduler, and `self.importModule(url)` - Ruby has no `import()`, and
    clang's `bundle.js` is an ES module.
  - `spinel/wasi.rb`: a WASI preview 1 host on a filesystem in memory
    (copy-on-write; files, stdio, clocks, random, exit; ENOSYS otherwise).
    The bytes stay JavaScript's Uint8Arrays - a Ruby String would end at
    the first NUL on its way to JavaScript; Ruby keeps the references.
    The imports are Ruby callbacks, registered once per worker; the
    module calls them synchronously inside the Ruby call that started it
    (PicoRuby re-enters fine). `proc_exit` notes the code and returns: the
    module traps right after (wasi-libc's `_Exit`), and the trap arrives
    in Ruby as a `RuntimeError`, which `SpinelWasi.run` takes for the end.
    64-bit arguments arrive as BigInts (`Number()` makes them Integers),
    64-bit results are written as two 32-bit halves.
  - `spinel/toolchain.rb`: `SpinelToolchain` loads the three parts
    (synchronous XMLHttpRequest in the worker: PicoRuby's own fetch
    answers Ruby strings, not bytes), runs spinel.wasm with
    `--target=wasm32-wasi --cc=clang -c --print-build`, and gives what
    `--print-build` listed to clang (`runClang`, a promise awaited in a
    Task), the `..` taken out of its paths (YoWASP's filesystem has none).
    `SpinelBuild` is the plain-Ruby part (`test/spinel_build_test.rb`).
  - `spinel/compiler_worker.rb` serves `load`, `build` and `parse` one
    after the other from one Task; `spinel/run_worker.rb` runs one module
    and sends its output as it is printed.
  - Measured in Chromium: PicoRuby boots in a worker in ~70-80 ms, a
    callback from JavaScript into Ruby costs ~4 µs, a DataView call from
    Ruby ~1 µs; a WASI call is a few µs, far below what clang takes.
    PicoRuby keeps every callback argument in `picorubyRefs` for good,
    which a run worker (gone after its run) never notices; the compiler's
    worker grows by some KB per build.
  - The programs need WebAssembly exception handling with exnref
    (setjmp/longjmp: Ruby's raise), which current Chrome, Firefox and
    Safari have.
- **Limits a learner meets**: `Integer` is 32-bit on wasm32 (`RangeError`
  past 2**31 - 1); no Thread (refused), Fiber (compiles, then
  `FiberError: failed to allocate fiber stack`), `Enumerator#next`; no
  `gets` (stdin is empty); a program runs at most 10 s (`RUN_LIMIT`,
  shell/spinel.rb); what an AOT compiler cannot do (eval of a String,
  `define_method` with a computed name, `ObjectSpace`, ...) is refused
  with the line, and the widget then shows what CRuby made of the code.
  (`method_missing` was refused up to 9d197f2; since ed262c0 Spinel
  dispatches to it where its analysis knows the receiver.)
  `docs/limitations.md` in Spinel's repository is the full list.
  Integers overflow fast at 32 bits: `x += 1 while true` is a `RangeError`
  within milliseconds, not an endless loop. CRuby's run of the program on ▶
  is left out of ▶'s time limit (`own_paths(file, oracle: false)` in
  main.rb: its TracePoints would make fib several times slower - the time
  beside Spinel's would be wrong): an endless loop
  in a cell freezes the tab there, before Spinel sees it; in IRB, which is
  Spinel's alone, it is stopped after 10 s.
- **IRB** (`show_spinel_irb`, `SpinelSession` in shell/spinel.rb): a
  compiled program has no eval, so each input is compiled *with all
  accepted inputs before it* into a program of its own and run from the
  start; the output before a marker (`\u0001`) is the earlier lines' again
  and is dropped, after the second marker (`\u0002`) comes `p` of the
  input's value (a `def` answers its name, `class`/`module` nil - decided
  by the input's first line, since `^` means a line's start in CRuby and
  the input's in PicoRuby, whose regexps are JavaScript's; anything else
  is wrapped in parentheses - no new scope, so a local it assigns stays the
  program's). A line that is refused or raises is not kept. Whether an
  input is complete is Spinel's own parser's answer (`spinel --dump-ast`,
  1-2 ms; "unexpected end-of-input" or "meets end of file": wait for the
  next line; since ed262c0 it prints Prism's report - "main.rb:1: syntax
  errors found", the line, a caret with the message - which
  `SpinelBuild.first_syntax_error` turns back into one `(irb):1:6: ...`
  line), so `def` ... `end` waits like IRB and a syntax error shows
  without a compile - no CRuby involved (the bridge's rule: CRuby never
  runs inside a PicoRuby handler). Earlier lines run again on every line:
  `rand`, `Time.now` or a slow loop in the history show it. A line takes
  1.5-2 s, nearly all of it clang.
- **Offline**: not part of the offline copy (`tools/offline_files.rb` lists
  only files git knows), and the lesson says so when the toolchain cannot
  be fetched (`spinelOffline`).
- **Ideas not done**: a precompiled header of `spinel_rt.h` for clang
  (about half of a compile is parsing it, by a rough measurement); caching
  the module of an unchanged program; `gets` through a prompt.

## 6n2. Fluxpinel: an interpreter on Spinel's runtime (lesson `fluxpinel`)

[Fluxpinel](https://github.com/matz/spinel/tree/master/fluxpinel) (HASUMI
Hitoshi; since 2026-12-07 the directory `fluxpinel/` of Spinel's
repository, hasumikin/fluxpinel is archived) is a tree-walking Ruby
interpreter over Prism's AST that uses Spinel's runtime for values, heap,
GC and exceptions - `eval`, `define_method` with computed names,
`method_missing`, plugins. Lesson `fluxpinel` (right after `spinel`,
`"fluxpinel": true`) runs every cell on it in the page, CRuby beside it:

```
cell: plain Ruby ("fluxpinel": true)     (main.rb: fluxpinel(code) -> spinel.rb)
  CRuby runs it first (ChunkySpinel.oracle, engine :fluxpinel): result.output, the check's
  -> chunkyFluxpinelMount(id, source, output, error, ms)   (shell/spinel.rb, SpinelUI#mount_flux)
       spinel/boot.js?role=run (a worker per run, stopped after 10 s):
         manifest.json -> <stamp>/fluxpinel.wasm (compiled there, sync XHR) and
         fluxpinel-files.tar at /flux/, the code at /work/main.rb
         -> {type: "loaded", ms, version}; `ruby /work/main.rb`; stdout streamed  ~35 ms
```

- **The build** is part of Spinel's (`tools/build_spinel.rb` requires
  `tools/build_fluxpinel.rb`; the stamp hashes both, `--check` covers both,
  `current_stamp` wants spinel.wasm and fluxpinel.wasm). Same pin, the
  Spinel commit in `tools/spinel.json`. It is a **native + wasm build**:
  1. native, with the host's git, cc, make and Ruby (the Hetzner host has
     them, so has the ruby:4.0 image): a git checkout of the commit in
     `.cache/spinel/fluxpinel/spinel/` (GitHub's tarball has no
     `fluxpinel/`: `.gitattributes` export-ignore), `make lib/libspinel_rt.a`
     (~20 s), then in `fluxpinel/` `make FFI=0 THREADS=0` of the generated
     files main.c includes: `bop_gen_out.c` (bop_gen, a C program),
     `off.flags` (tools/bop_report.rb compiles and links every wrapper
     against the native runtime and turns off what fails), `prelude.inc`,
     `responds.inc`, `gem_dirs.h`; `tools/engine_flags.rb` gives
     RUBY_VERSION & co. from Spinel's source. ~30 s, skipped while
     `build/page.key` (commit + patches) matches. ~240 MB in `.cache`.
  2. wasm, in the same clang worker pool as Spinel's objects (cached the
     same way, `objects/fx-*.o`): `fx/src/main.c` (the whole interpreter,
     one translation unit) with the Makefile's flags for FFI=0 THREADS=0,
     INT_OVERFLOW=PROMOTE (Bignums as in CRuby), `FX_*_DIR` = `/flux/...`,
     no `FX_KIT_CONF` (no cc in the page: `xpin build` says "no build
     kit"); all of prism without `PRISM_FLAGS` (Fluxpinel uses the
     serializer the page's Spinel leaves out); `FX_PAGE_H` (POSIX
     constants wasi-libc lacks), `TERMIOS_H`, `STUBS_C` (tcgetattr ...,
     crypt, getpgid/getpgrp/getsid/setsid/pause: ENOTTY/ENOSYS); linked
     with the page's `libspinel_rt.a`, `--fatal-warnings`.
  Output beside spinel.wasm: `fluxpinel.wasm` (3.5 MB, 1.1 MB gz),
  `fluxpinel-files.tar` (Fluxpinel's `lib/`, Spinel's `builtins/` and
  `packages/*/**/*.rb` without tests; 2.2 MB, 0.5 MB gz),
  `LICENSE-fluxpinel.txt`; NOTICE.md has a row. The first build of
  Fluxpinel here took about a minute and a half with Spinel's objects
  cached; a rebuild after a change of the tools alone takes seconds.
- **The upstream bug** (`BuildFluxpinel::PATCHES`, anchored, skipped once
  upstream has the replacement, an error when the anchor is gone): at
  ed262c0 `make THREADS=0` does not compile - `fx_lock_slice` and its call
  in `fx_poll` (src/fx_tu.c), `fx_sig_defaults_threaded()` (src/fiber.c)
  and the signal-watch thread in src/walk.c use the threaded runtime's
  locks and threads outside `#ifdef SP_THREADS`. The patch puts them
  inside. Not reported upstream yet.
- **The page** reuses Spinel's run worker: `run_worker.rb` takes `{flux:
  true, source}`, fetches the manifest (revalidated), the module and the tar
  (cached by the browser: a stamp folder never changes), compiles the
  module synchronously (a worker may), mounts the tar, posts `loaded`, runs.
  `SpinelUI#run(job, alive, out, loaded)` is shared with Spinel's runs
  (a `{"wasm", "stdin"}` job there). The widget (`mount_flux`, `flux_ran`):
  two steps (load ~65-100 ms with a warm cache, run), stdout streamed, a
  non-zero exit shows stderr (Fluxpinel's own message: `main.rb:1:in
  'Object#greet': ...`), stderr with exit 0 under `ui.fluxStderr`, then
  `compare` (CRuby's output, as for Spinel). Strings `ui.flux*`. The
  shell does not start Spinel's compiler for this lesson (`app.rb`).
  wasi.rb change it needed: `path_readlink` answers ENOENT for a path
  that does not exist (EINVAL only for one that does) - wasi-libc's
  `realpath()` took EINVAL for "a file" and Fluxpinel's `require` then
  "found" `/flux/lib/<name>.rb` before looking in the packages.
- **Limits**: no threads (THREADS=0), no FFI: a package with C (`json`,
  `set`, `date`, `strscan`, `stringio`, `digest`, ...) stops the program
  with "unsupported native_lib/native_func in a build with no FFI" (exit
  2, not rescuable); pure-Ruby ones (`optparse`, `csv`, `erb`'s module,
  `forwardable`, `logger`, `uri`, `pathname`, `rexml`) load. ERB templates
  with tags need eval in Spinel's erb package (NotImplementedError) - not
  in the lesson. `RUBY_ENGINE` is "spinel" (the first cell shows CRuby
  differing on purpose). 10 s limit as for Spinel.
- **Numbers in the lesson**: HASUMI's (part 2, README) labelled as his;
  ours from `ruby tools/bench/fluxpinel_logq.rb WORKDIR` (clones the pinned
  commit, `make deps` + `make host` for logq as its README says - with
  threads and FFI, needs libffi-dev - a 1M-line log from gen.rb, 7 runs
  each pinned to one core, outputs compared). Ledger:
  `docs/facts/fluxpinel.md`. After a Spinel update: rebuild, rerun
  `test/fluxpinel_test.mjs`, the bench, and re-read the README's numbers.
- **Lesson source**: `html/lessons.js` as always; the lesson was generated
  by a node script (byte-identical roundtrip) and is edited like any other
  now.
- Tests: `BASE=... LANGS=de,en,ja,fr,it node test/fluxpinel_test.mjs`
  (every demo cell's output and CRuby's verdict, an exception, the 10 s
  stop, `require` of a pure-Ruby and a C library, the exercise; 404s of
  files not in git are ignored), `test/check_harness.rb` (the exercise).

## 6w. Funicular: web apps on PicoRuby (lesson `funicular`)

[Funicular](https://github.com/picoruby/funicular) (HASUMI Hitoshi) is an
SPA framework for PicoRuby.wasm: components with `initialize_state`,
`render` in a bareword tag DSL (`div`, `p`, `button` ...), `patch` to
change state, a virtual DOM that a Differ compares and a Patcher applies.
The course's PicoRuby.wasm (4.0.3, §6m) already has it compiled in, so the
lesson needs no new download. Each cell is a whole app that ends in
`Funicular.start(Klass, container: "app")`; `"funicular": true` makes
main.rb run it as `funicular(code, binding)` (`ChunkyFunicular.cell_source`,
`funicular_lesson?`), in two places:

- **CRuby, headless** (`html/funicular_cells.rb`): on the first run the
  kernel fetches Funicular's own Ruby, `html/funicular/vendor/*.rb`
  (~400 KB; `tools/vendor_funicular.rb`: unchanged copies of the mrblib at
  the commit PicoRuby 4.0.3 pins as its submodule, 86bb29b), and loads it
  the way Funicular's SSR does (`Funicular.server = true`: no DOM). The
  cell's code runs in the lesson's binding with the cell's file name, so a
  SyntaxError or NameError is explained with its line like anywhere else;
  `Funicular.start` is recorded (a prepended `StartHook`) and the component
  rendered once, so an error in `render` shows up before any preview. The
  answer is a `ChunkyFunicular::App`; `result.mount` is a `Headless`
  component - `text`, `html`, `state`, `click("Next")`, `type("input",
  "x")`, `submit`, `key`, `elements` - whose `patch` re-renders the tree
  (child components expanded and kept by position). That is what a check
  uses. A run first removes the components the code defines
  (`forget_components`), so a deleted method does not live on in CRuby.
  `JS::Object` is stubbed only where it is missing (plain CRuby in tests).
- **The page** (`html/funicular_frame.js`, `mount_funicular`): an iframe
  (srcdoc, same origin) with a fresh PicoRuby (`assets/picoruby/init.iife.js`,
  cached) and the cell's code as its `text/picoruby` script - a second
  instance in its own window, so its globals never meet the shell's. A
  MutationObserver on `#app` turns every patch into an entry of the log
  below the app ("Update 2: text ×2 – 7 nodes left alone": texts counted by
  element, attributes only when their value changed, elements added and
  removed) and red frames on an overlay layer (never classes on the app's
  elements: the patcher owns those). `puts` and PicoRuby's errors are shown
  under the log (the iframe's console, forwarded). ↻ restarts the app;
  the checkbox turns the frames off. Strings: `ui.funicular*`.

Not in the workshop, the embedded cell (it says `funicularMissing`) or ⏯;
the cells above do not run first (each app stands alone). Live runs are
on: a pause in typing starts the preview anew. Trap: the iframe shares the
page's thread, so an endless loop in a click handler would freeze the page
(one in `render` or `initialize_state` is caught by CRuby's time limit
first). Tests: `ruby test/funicular_test.rb` (the headless side),
`test/check_harness.rb` (the exercise, five languages), and
`node test/funicular_test.mjs` (every demo in a browser, the log's counts,
keyed vs. unkeyed delete, errors, the exercise in de and en).

## 6x. Expert: Ruby under the microscope (lessons `mikro-parser` to `mikro-gc`)

Ten lessons at the end of the course (their own sidebar section) on how
CRuby works inside: Prism's tokens and tree, YARV instructions, the VM
stack and its frames, blocks/closures and the ep chain, VALUE words and
heap slots, object shapes and the inline caches that use them, method lookup, the YJIT and ZJIT compilers, mark and sweep. The idea and the phrase come
from the book *Ruby Under a Microscope* by Pat Shaughnessy (No Starch
Press, 2013); the first and last lesson link it and say plainly that the
book is his and the lessons are not by him nor connected to it.

**Every fact is from this Ruby.** The page's CRuby is 4.0.0 for wasm32
(`RUBY_DESCRIPTION`), and wasm32 differs from the 64-bit laptop most texts
assume: no flonum (`USE_FLONUM` 0: `nil` is 0x02, `true` 0x06, every Float
is a heap object), Fixnums up to 2**30 - 1, slot sizes 24/48/96/192/384,
`RHASH_AR_TABLE_MAX_SIZE` = `SIZEOF_VALUE` = 4 (a Hash switches to an
st_table at 5 entries, not 9), the longest embedded String 367 bytes, a 24-byte slot embeds three instance variables. Each
was run on the page's own `ruby+stdlib.wasm` (in Node through
`@ruby/wasm-wasi`'s `RubyVM.instantiateModule`) and read in the source at
tag v4.0.0; the lessons' "🔬 In the source" boxes (`.msc-source`) link
those lines. A check that depends on the platform computes its expected
value instead of hard-coding it (`mikro-values`), so the harness passes on
a 64-bit CRuby too. After a ruby.wasm update: run `node
test/microscope_test.mjs` and re-read the numbers in the prose.

- `html/microscope.rb` (kernel, CRuby, at boot): `show_tokens`, `show_ast`
  (Prism → SVG), `show_value` (the VALUE word bit by bit), `show_slots`,
  `show_bars`, all through `show_image`; `show_lookup` (one picture per
  class in the chain, `search_method0`'s order) and `show_gc` (BFS over
  `ObjectSpace.reachable_objects_from`, which runs the GC's own
  `rb_gc_mark_children`) as step-through pictures; and `show_yarv`.
- **`Microscope::Yarv`, the simulator behind `show_yarv`**: compiles the
  code with `RubyVM::InstructionSequence.compile`, reads `to_a` and executes
  the instructions with insns.def's semantics (some 60: put*, get/setlocal
  with levels, branches, `opt_case_dispatch` as a real hash lookup,
  `opt_new`, `definemethod`, `send`, `invokeblock`, the `opt_*` calls ...),
  recording before each instruction the control frames (locals, the three
  env slots, operands, a block's ep to the env it reads - "on the heap"
  once that frame has left), the line and a sentence ([key, args], ui
  `msc` + Key). A method written in C is called for real (with a
  `cfunc` frame shown while it runs a block of the cell); a method the code
  defines is a real method whose body runs the simulator. At the end the
  same code runs in Ruby itself (`ISeq#eval`, output discarded) and the last
  step says whether the results agree. Unsupported instructions
  (`defineclass`, `invokesuper`, `throw`, splats ...) end the stepping with
  a note; the lessons only use code it covers. Capped at 700 steps.
- `html/shell/microscope.rb` (the shell, PicoRuby): draws the step-through
  views. `mount_microscope` (main.rb) makes `<div id="msc-N">` and calls
  `chunkyMicroscope(id, kind, json)`; the shell has JavaScript parse the
  JSON (`JSG.w.JSON.parse` - never in PicoRuby, §2a) and reads the fields
  of the step it shows. ⏮ ◀ slider ▶ ⏭ and ⏵ (a Task with `sleep_ms`).
  Strings: `ui.msc*` (the pictures' strings are Ruby format strings, the
  views' fill `%s` in order).

- **`mikro-shapes`** reads shapes from `ObjectSpace.dump` (`"shape_id"`,
  `"embedded"`, `"slot_size"`, `"too_complex_shape"`) and
  `RubyVM.stat(:next_shape_id)`; both work in the page. The dump prints only
  the node in the global shape tree (`shape_id & SHAPE_ID_OFFSET_MASK`,
  objspace_dump.c); the real id also carries the slot size (heap index) and
  frozen/object_id/too-complex flags (shape.h). Shape ids depend on what ran
  before, so the prose never states a number but 0 (the root) and 1 (the
  root plus object_id, a hidden field since 4.0), and the check compares
  only equality: the model's nodes against real objects made with
  `Class.new.new` (a fresh class each, so no class reaches
  `SHAPE_MAX_VARIATIONS` = 8 and turns too complex). Cells: a Dot's dump;
  shared shapes across classes, another order, 0 new shapes for 1000 Dots;
  slot size from `def initialize`'s ivar count (`rb_estimate_iv_count`,
  first object 48 bytes) against a class that learns it (first object 24
  bytes and extended, the second 48 and embedded); `getinstancevariable
  :@weight, <is:0>` and a model of the one-entry inline cache fed real shape
  ids (conditional ivars: 10 misses; uniform: 1 miss, 9 hits); a class
  whose objects branch at the root: seven shapes, the eighth variation
  prints the performance warning (captured with `$stderr = $stdout`, since
  the page does not show stderr), then too complex. Exercise: the model's
  `transition` (shared nodes) and `index_of` (walk up, `shape_get_iv_index`).
  After a Ruby update: re-read `SHAPE_MAX_VARIATIONS`, the warning text and
  the slot capacities.

- **`mikro-yjit`** (before `mikro-zjit`) has no YJIT either
  (`defined?(RubyVM::YJIT)` is nil on wasm32). Its cells model YJIT's lazy
  basic block versioning on this Ruby's real YARV: `yarv_body` (the ISeq's
  `to_a` as `{pc => insn}`, labels resolved to pcs, local indexes to names),
  `block_at` (a block runs from a pc to the next branchif/branchunless/jump/
  leave - not cut at jump targets, as `gen_single_block` does), a tiny
  interpreter (`yarv_step`, `interpret`), and `TinyYjit`, which compiles a
  block the first time it is reached, once per type context (`{local =>
  Integer}`), with guards placed by peeking at the live locals, a side exit
  into the interpreter at the failing pc, and versions in `@versions[pc][ctx]`.
  The exercise `CappedYjit#version_for` adds `--yjit-max-versions` (4): the
  4th version of a block becomes the generic context `{}`
  (`limit_block_versions`). The pcs in the prose (blocks 0/24/9/31, the guard
  at 27; `drift`'s loop block 15) were read on both 4.0.0 wasm32 and 4.0.1
  x86-64; after a Ruby update re-run the cells and re-read them. Thresholds
  (30, 120 above 40,000 ISeqs, max_versions 4) are from `yjit/src/options.rs`
  v4.0.0. The offweb box's `--yjit-log` output (index 9 several times,
  `index: 27, chain_depth: 1`) was checked with a local 4.0.1 +YJIT.

- **`mikro-zjit`** has no ZJIT to show: the page's wasm32 CRuby is built
  without one (`defined?(RubyVM::ZJIT)` is nil, no `zjit_*` instructions;
  ZJIT writes x86-64/arm64 code). Its cells are small Ruby models of each
  step instead, on this Ruby's real YARV: a TracePoint counting calls and
  noting parameter classes (vm.c `zjit_compile`: profiling from call 25,
  compiling at 30, `options.rs`), YARV → SSA HIR with `SendWithoutBlock`,
  a hand-specialized HIR with `GuardType`/`FixnumMult` and a side exit back
  to the method, and the exercise `specialize` - `try_inline_fixnum_op`
  with `likely_a`/`coerce_to` in `cruby_methods.rs`/`hir.rs`. The HIR in the
  prose is copied from ZJIT's own `opt_tests.rs` (v4.0.0). After a Ruby
  update, re-read the thresholds and the pass list (`Function::optimize`).

Tests: `test/check_harness.rb` (the ten exercises; it loads
microscope.rb), `node test/microscope_test.mjs` (every cell of the ten
lessons on ruby.wasm, each YARV view stepped to its end and agreeing with
Ruby, the pictures, the solutions; LANGS=de,en,ja).

## 6y. AI with RubyLLM (lessons `llm-chat` to `llm-rag`)

Four labs in their own sidebar section (after the Pico bench) on the
[RubyLLM](https://rubyllm.com) gem, 2.2.3 from the cache: `llm-chat`
(`RubyLLM.chat`, `ask`, instructions, the message history, streaming,
tokens and cost), `llm-tools` (`RubyLLM::Tool`, the tool loop, parallel
calls, `before_tool_call`/`after_tool_result`, `RubyLLM::Agent`),
`llm-schema` (Schematist schemas, `with_schema`, `.parsed`, enums, an
agent with a schema, Minitest with `RubyLLM::TestHelper#stub_replies`) and
`llm-rag` (`RubyLLM.embed`, cosine similarity, answering from the closest
note).

**No real model, no key: Chunky Mini.** `require "chunky_llm"` (a shim in
`main.rb` that fetches and evals `html/chunky_llm.rb`) registers a
provider `:chunky` with two models, `chunky-mini` and `chunky-embed`, and
makes them RubyLLM's defaults. It sits *below* RubyLLM: a Faraday adapter
(`config.faraday_adapter = :chunky`) answers requests to
`https://chunky.invalid/v1` in OpenAI's Chat Completions format (JSON or
SSE when streaming, with usage), and passes every other host on to
Net::HTTP. So everything above it - Chat, Message, Tool, Agent, the tool
loop, schemas, streaming chunks, token counts, `cost` from the model
registry - is the real gem. The registry is a small JSON written to
`Dir.tmpdir` and given to `Provider.register(..., models:)`.

The "model" is rules (`ChunkyLLM` in the same file), English and German
only (ja/fr/it run the English code): it remembers a name from the chat,
does arithmetic, follows a few instructions (short, pirate, upper case,
emoji), answers from notes in its instructions when they look like notes
(RAG), picks a tool whose name/description shares words with the
question, fills the tool's or schema's parameters from quoted text, names,
places, numbers and a small concept table (enums by concept, a fallback
"other"/"normal"), and embeds text as 64 numbers that put related words
(return/refund, ship/delivery ...) near each other. `llm-chat` says what
it is and shows the `RubyLLM.configure` with an API key that a real
provider needs on your own machine.
When a lesson needs a new kind of answer, teach `ChunkyLLM.answer` /
`fill_value` and add the case to the harness; keep it plain Ruby (the
check harness loads it under CRuby: `test/check_harness.rb`'s shim).

Gem-loading fixes it needed: `net-http` joined `BrowserGems::DEFAULT_GEMS`
and `build_gem_cache.rb`'s `BUILTIN` (faraday-net_http depends on the
net-http gem, whose real Net::HTTP would replace the page's shim:
"superclass mismatch for class HTTP"), and `main.rb` requires
`rubygems/requirement` (faraday-multipart asks for `Gem::Requirement`).

Timing (probed in the browser): installing from the cache ~1.3 s,
`require "ruby_llm"` ~4 s, the first `ask` ~3 s (the model registry
loads), later calls under 0.2 s.

## 6o. SciRuby: Daru, statistics, Rubyvis, networkx.rb (lessons `daru` to `networkx`)

Three side trips with gems of [SciRuby](https://github.com/SciRuby), right
after Rumale: Daru data frames (30); the binomial and normal distributions
with `distribution`, an integral with `integration`, a minimum with
`minimization` and charts drawn by [Rubyvis](https://github.com/clbustos/rubyvis)
(31); shortest paths with networkx.rb on a Swiss rail map, drawn by Rubyvis
too (32). All pure Ruby, all in the cache (daru, packable, distribution,
prime, minimization, integration, text-table, networkx, rb_heap, rubyvis,
ostruct; 2.1 MB), each loading in well under a second in Chrome. Left out:
statsample (2017; prawn-svg's `File.exists?` stops it on Ruby 3.2+), NMatrix
and rb-gsl (C), nyaplot, daru-view and gnuplotrb (notebook or gnuplot
plotting), IRuby (a Jupyter kernel - the course is its own notebook).

- **Old gems, new Ruby.** They `require` matrix, prime, ostruct, rexml, csv
  and bigdecimal without naming them as dependencies: bundled gems now, not
  default ones. `EXTRA_DEPS` in `tools/build_gem_cache.rb` puts them into the
  manifest (daru: matrix; distribution: prime; rubyvis: ostruct and rexml);
  csv and bigdecimal(-pure) come through `auto_install_feature`. prime in
  turn names forwardable and singleton, default gems of the image:
  `BrowserGems::DEFAULT_GEMS` counts them as built in (no rubygems.org, so
  offline works), `BUILTIN` in the cache builder leaves them out, and the
  linter reads that list. (A first try asked `builtin?` - a `require` - for
  every gem missing from the cache: that loads gems as a side effect, and
  gems_harness caught ruby_pptx pulling in a native Nokogiri.)
- **Daru tables.** A cell whose result is a `Daru::DataFrame` or
  `Daru::Vector` shows a table (`daru_result_html` in main.rb, styled as
  pandas' `.py-table`, with a caption like `Daru::DataFrame(7x3)`): the index
  down the left, the first 30 rows, Floats to six places, everything
  escaped - Daru's own `to_html` (for IRuby) is not. Its inspect would be cut
  at the arrow's 200 characters.
- **`Daru::DataFrame.from_csv` opens its file with `Kernel#open`**, which
  the virtual filesystem did not serve, so a CSV a cell had just written
  with `File.write` was not found. `sandbox_sim.rb` now answers `Kernel#open`
  for reading a relative path that only the store has, with a StringIO.
  `from_csv(path, headers: true)` is broken on Ruby 3 (a Hash passed
  positionally to `CSV.parse`), so the lesson uses plain `from_csv`, whose
  column names are Strings, and says so.
- **Charts: `show_image` takes SVG** - its text, a file with it, or anything
  with `to_svg` (a Rubyvis panel: rendered first, so a cell need not call
  `render`) - and `alt:`, the picture's alt text. The gem's `show_image`
  does the same (`chunky-image-N.svg`), and so does check_harness's stub.
  Rubyvis draws a 15-bar histogram in about 40 ms in Chrome.
- **Rubyvis and Nokogiri.** Rubyvis writes its SVG with Nokogiri when
  `require "nokogiri"` works, with REXML otherwise. In the browser that
  probe would install nokogiri-pure from the cache - seconds, for a chart;
  a `POST_INSTALL_PATCHES` entry makes `Rubyvis.has_nokogiri?` answer
  whether Nokogiri is loaded already (and keep the answer, as the gem keeps
  its own). Rubyvis also reopens `Nokogiri::XML::Node` for its own use, so
  that constant exists after it; nokogiri-pure loads over it all the same
  (gems_harness installs them in that order).
- **text-table and ruby2d.** minimization and integration require
  text-table, which defines a top-level `Text` module - and the kernel keeps
  it for every later lesson, where ruby2d's `Text.new` then failed (the
  check harness found it in lesson `ruby2d`). `Ruby2D.mix__` now puts a top-level
  constant of the same name aside while ruby2d is mixed in and back on
  `unmix__` (ruby2d_test). On a computer the two gems would clash in one
  program too; here they only meet because all lessons share one Ruby.
- **Exercises**: grams per snack with `group_by` (30), at least 5 sixes in
  20 throws with `Binomial.cdf` (31), Chunky's fastest way through the wood
  with Dijkstra - the way with more stops wins (32).
- **Tests**: check_harness (cells and solutions), gems_harness (distribution
  from the cache alone, Rubyvis on REXML, a Daru group), ruby2d_test (the
  `Text` put aside), browser_test (a table, a CSV from `File.write`, the
  histogram and the curve, the map's orange way, the three exercises).

## 6p. The cells above: ▶ runs them first

All cells of a lesson share one binding (§3), so a cell needs what the cells
above it made - variables, methods, classes, required gems. A learner who
opened a lesson and ran its fourth cell first got a NameError for each of
them: on 2026-10-16, run alone, later cells failed in two dozen lessons
(arrays, methoden, klassen, html, http, three, pptx, pdf, jpeg, rumale,
daru, statistik, networkx, scarpe, tty, musik, tl-collections, tl-classes,
tl-formats; Sequel and the Python lessons alike). `show_shoes` loading
lacci itself (§6) was the first case of it, fixed for Shoes alone.

- **What runs first**: `EarlierCells.before` (`earlier_cells.rb`): the code
  cells above that have not run in this binding with the code their editors
  show now, top to bottom. "Ran" means run for real - ▶, ⏯ or as one of
  these - without an error; `ChunkyApp`'s `@ran` (index => code) keeps it,
  and `fresh_binding` empties it. `run_cell` calls `run_earlier` before it
  watches the cell's files (▶) or inside the time limit (a live run).
- **Quietly** (`run_quietly`): what they print goes nowhere, the `RUN_LISTS`
  are nil so the helpers collect nothing (no picture, widget, download), a
  sketch, a ruby2d window and matplotlib's board are reset after each, no
  check runs. Their own outputs stay as they were; the cell's output, run
  time and "too slow for live runs" are its own (`finish_cell_run`
  subtracts their time). What they write stays (▶), but is not offered
  under the cell: they run before its `FileWatch.snapshot`, and their file
  databases are saved after them.
- **On the page**: `chunky:ran` brings `before`, `failed` and `waiting`
  (cell indices). `App#show_earlier` puts "Ran cells 1–3 above first." at
  the top of the cell's output (`.cell-earlier`, a live run's too), and
  `announce_run` says it first in `#runStatus`, in words ("cells 1 to 3":
  `cellRangeSpoken`); `brief_output` leaves the note out. Strings:
  `ranFirstOne/Many`, `ranFirstFailedOne/Many`, `cellsWaitingOne/Many`,
  `cellRange`, `cellRangeSpoken`, `cellListSep`, `liveNeedsEarlier`.

What was decided:

- **The exercise, still holding its starter**, is left out (`starter?`,
  blank lines and indentation aside): nothing of the learner's is in it, a
  starter is meant to fail, and demo cells never use the exercise's names.
  With the learner's code in it, it runs like any cell (its check does
  not). Today the exercise is every lesson's last code cell, so this only
  matters for a demo cell put below one - `check_harness.rb` runs such a
  cell first on a fresh page.
- **A cell that fails on purpose** (`"raises": "NameError"` in lessons.js:
  the error-messages lesson, a few demos of what goes wrong) is left out
  too while it holds the lesson's code: it would fail on every ▶ below it,
  and nothing below needs it. `check_harness.rb` still runs it in its place
  and checks that it raises exactly that error.
- **A cell above that fails**: the others still run, and so does the cell
  - one broken cell above should not stop a cell that does not need it.
  The note names it ("Cell 2 failed – its ▶ shows why."); it is not
  recorded, so it runs again next time.
- **Side effects**: ▶ runs the cells above for real, only quietly:
  `install_gem` installs (as their own ▶ would), files are written,
  `sleep` is virtual anyway; `show_irb`, `show_browser`, `show_shoes`,
  `show_three`, `show_game`, `turtle`, `show_audio` show nothing - their
  widgets come with their own ▶ - and a Processing sketch never starts.
  `show_shoes` still loads lacci, so the binding gets what the cell below
  needs. A cell above with an endless loop stops after ▶'s limit, as its
  own ▶ would (§6b); the cell below then runs.
- **Live runs** rehearse the cells above together with the cell: one time
  limit for all, their files taken back, nothing recorded - so every live
  run of the cell rehearses them again until a ▶, and their time counts as
  the cell's (a heavy rehearsal pauses the cell's live runs, §6b). A
  rehearsal installs no gem for them, not even a cached one
  (`EarlierCells::NoInstalls` around `BrowserGems.install`; what the image
  has built in passes): installing and loading Rumale froze the typing for
  ten seconds. When one of them wants a gem, the web, a new Python module
  or a change to a database opened before (`AutoRun::NeedsRun`), the
  rehearsal stops and the cell runs alone, as before there were cells above
  to run, with "Cells 1–5 above have not run yet – ▶ runs them first." -
  a cell that installs its own gem (the Sinatra exercise) still works live.
  When they take up the second (`Stopped`), the run ends with
  `liveNeedsEarlier` (outcome `needs`) and the cell's live runs pause.
- **A reset, another lesson, a language switch**: a fresh binding, nothing
  has run. **A cell edited after it ran** counts as not run: its new code
  runs - only it, not the cells below it that ran with its old code (as in
  a notebook; a reset starts from the top). A live run of the edited cell
  does not count: it was a rehearsal.
- **Not here**: the workshop (one program, run from scratch), a PicoRuby
  lesson (its cells run in a worker and stand alone), the Spinel lesson
  (each cell a program of its own), the embedded cell (one cell).
- **Limits**: top-level methods and constants outlive a binding (§3), and a
  reset does not take them back. In the Sequel lesson `class Entry <
  Sequel::Model(:entries)` keeps the model of the first database after a
  reset (the count below is one short), and fails with "superclass
  mismatch" after tl-classes defined another `Entry` - with or without the
  cells above, run in order. A cell above that is not idempotent (an
  insert) inserts again when it runs again, as with its own ▶.
- **Tests**: `earlier_cells_test.rb` (the choice), `check_harness.rb` (the
  cells before the exercise are the ones `EarlierCells` picks on a fresh
  page; each lesson alone in a fresh process ran top to bottom on
  2026-10-16), the shell's `app_test.rb` (the note, the words, Japanese,
  live). In the browser by hand (built-in browser, dev server, 2026-10-16):
  a later cell first in arrays, variablen, methoden, klassen, gems, html,
  sinatra, roda, http, three, pptx, pdf, jpeg, pycall, matplotlib, rumale,
  daru, statistik, networkx, sequel, scarpe, tty, processing, faker, erb,
  musik, snake, ruby2d and the timelog lessons; an edit, a reset, ⏯, live
  runs (rehearsed, a gem left for ▶, the time limit), the PicoRuby lesson
  and the workshop unchanged. Not yet in `browser_test.mjs`/`live_test.mjs`.

## 6v. 💡 Hints: a nudge, the hint, a solution

An exercise's help comes in steps, so nobody is stuck and nobody is handed
the answer at once (`App#reveal_hint`, `View.hint_html`, lessons.js
`hints`/`hint`/`solution`, §3):

- **💡 Tipp**, at the left of the exercise's toolbar, shows one step per
  click: the cell's `hints` (lighter: where to start, which method), then
  its `hint` (the detailed one, nearly the solution), then - the button now
  reads "💡 Lösung zeigen" - the `solution`, with a button that puts it into
  the editor ("In die Zelle übernehmen"; the learner runs it with ▶, the
  keyboard lands on ▶). When everything is out the button says so and is
  disabled.
- **A failed check** (`App#failed_words`, docs/PEDAGOGY.md P14 and P15)
  says one of three things, and uses up as little of the ladder as it can:
  - the editor still holds the cell's starter (a first click on ▶): "In
    der Zelle steht noch nichts von dir …" (`ui.starterComment` for a
    starter of comment lines, `ui.starterSame` for one with code to
    change) - no hint, however often;
  - the lesson has words for this attempt - the exercise's `feedback`
    (§3): `main.rb`'s `check_exercise` asks `ExerciseFeedback.text` after a
    failed check, in the cell's binding, and hands the text to the shell
    as `bridge.ran`'s last argument (`chunky:ran`'s `feedback`). Chunky
    says it (`View.feedback_html`) and points at 💡 (`ui.hintAsk`); no
    hint is used up;
  - otherwise the first nudge (the first of `hints`), once - Chunky says
    it and it stays in the panel. Every further step is the learner's to
    ask for: later failed checks say "noch nicht ganz richtig" and where
    the next hint is (`ui.hintAsk`). Chunky's bubble stands at the end of
    the lesson - below the bonus, off the screen of most exercises - so
    whatever a failed check says is also put below the cell's output
    (`App#say_at_cell`, `.cell-said`; not the nudge, which the cell's hint
    panel shows; the next run writes the output anew, and the spoken
    announcement leaves it out, the verdict says it). The
    exercises that `check_harness.rb` can run on CRuby carry `feedback`, main
    and bonus (2026-12-24); the Python lessons, `sequel`, `erb`, `pdf`,
    `qr-rechnung`, the other Rubies'
    (`picoruby`, `ironruby`, `jruby`, `ruboto`, `truffleruby`, `fluxpinel`)
    and the Pico part have none yet.
    An exercise without `hints` shows
    nothing by itself - its `hint` is nearly the solution. With every
    hint out, Chunky points at "Lösung zeigen"; a failed check never
    shows the solution.
  Until 2026-12 every failed check revealed the next step, so two
  unrelated mistakes (the first being ▶ on the starter) used up both.
- **An error** in the exercise reveals nothing (the explanation below the
  cell is the help) - Chunky points at 💡.
- The steps collect in `#cell-hints-<idx>`, a live region named "Tipps zur
  Aufgabe", so a screen reader hears each one. Nothing is persisted: a new
  visit, and "Lektion zurücksetzen", start without hints (`reset_hints`).
- Tests: `test/shell/app_test.rb` ("hints"), `first_run_test.mjs` (starter,
  feedback through the real kernel, the nudge once), `exercise_feedback_test.rb`,
  `check_harness.rb` (every `feedback` entry is the answer to a wrong
  one, `FEEDBACK_WRONG`; a sample written `[code, k]` must be answered by
  entry k), `lint_lessons.rb` (`feedback-*`: shape, number,
  conditions as en's, placeholders, they parse), `browser_test.mjs` ("💡 hints",
  and it runs the browser-only lessons' solutions), `rails_test.mjs` (the
  Rails lessons' cells offer the very solution it runs),
  `rails_feedback_test.mjs` (the `feedback` of the six Rails and Active
  Record lessons only a browser runs, wrong answer by wrong answer), `check_harness.rb`
  (every other `solution` is one of its SOLUTIONS), `lint_lessons.rb`
  (`hints` count and code spans per language, Japanese hints casual,
  `solution` parses).

## 7a. The optional server: permalinks and a backend

The course is a static site and stays one: without `server/` lessons live at
`/#methoden`. `server/app.rb` (Roda, run by Puma) adds what a static host
cannot:

- **Permalinks**: `/`, `/de`, `/de/methoden`, `/de/werkstatt` answer with
  `index.html`, plus `<base href="/">` (relative URLs keep pointing at the
  site's root) and `<meta name="chunky-permalinks" content="/">`. For a
  lesson also `<html lang>`, its title, its first paragraph as description
  and `og:` tags, a canonical link and `hreflang` alternates - what search
  engines and link previews read. Unknown languages and lessons are 404.
  The course comes from `html/lessons.js` itself (`server/course.rb`),
  parsed again when the file changes.
- **The page side**: `shell/bridge.js` reads the meta tag
  (`ChunkyBridge.permalinks`, the base path) and takes the language from the
  path; `shell/router.rb` builds links and addresses either way - `#id` or
  `/lang/id` - with `history.pushState`, back/forward through `popstate`,
  an old `/#methoden` link turned into `/de/methoden`, a language switch
  into `/en/methoden`. main.rb points `JS::RequireRemote` at
  `document.baseURI`: it would resolve `require_relative` against
  `location.href`, i.e. under `/de/`.
- **Backend code** goes under `/api` (`/api/lessons`: ids and titles as
  JSON; `/api/mcp`: the MCP server, §7b).
- **Files** come from `html/` as they are (Roda's `public` plugin, the
  `.gz` copies of the wasm runtimes, `Cache-Control: no-cache`), text
  compressed by `Rack::Deflater`; the rubygems and ruby-lang bridges are
  the same as nginx's (hardcoded hosts, GET/HEAD, two path shapes on
  rubygems) - without nginx's cache and rate limit.

Locally: `cd server && bundle install && bundle exec puma -b
tcp://127.0.0.1:8012 config.ru`, then `test/permalink_test.mjs` against it
(`ruby test/server_test.rb` needs no port).

On the host: `docker compose --profile server up -d` starts it beside nginx
(port 8012 on localhost, `ruby:4.0`, gems in the `serverbundle` volume).
nginx keeps the files and the bridges and hands the page's addresses over -
inside the `server` block of `nginx/default.conf` (with a variable, nginx
starts even when the server does not run; those addresses are then 502):

```nginx
location ~ ^/((de|en|ja)(/[^/]*)?)?$ {
    resolver 127.0.0.11 ipv6=off valid=30s;
    set $chunky_server http://chunkybacon-server:9292;
    proxy_pass $chunky_server;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-Proto $scheme;
}
location ^~ /api/ { ... the same ... }
```

The host's own reverse proxy must pass `X-Forwarded-Proto` through, or the
canonical links say `http`. A new language in `lessons.js` needs its code
in that regex.

## 7c. The landing page and the ways into a lesson

`html/welcome.html` is `/`; the course is `/learn`. Three readers, three
ways in - all of them one click, none of them needs the course loaded:

- **A first visit:** the hero's primary button starts the course at its
  first lesson (`#start`, `learn#hallo`).
- **A returning learner:** `welcome.js` reads `chunky_done` and
  `chunky_current` (§6a) and shows *Continue learning / 4. Strings – working
  with text* (`#continue`) on a line of its own, with the course's bar and
  "3 of 143 done" below (`#soFar`); `#start` steps back to a ghost
  button. The lesson to go on with is the one last opened - or, if
  that one is done, the next that is not (`resumeAt`). A visitor who only
  opened the first lesson and finished nothing still gets `#start` alone
  (before, any `chunky_*` key, even the language, showed a bare "Continue").
  Coming back with the browser's back button draws it again (`pageshow`).
  A small inline script right below `#soFar` unhides the two from the same
  keys before the first paint, so the facts below do not jump when
  `welcome.js` (deferred) names the lesson; `welcome.js` has the last word.
  (What is left: on a phone a long title wraps onto a second line when it
  arrives - CLS 0.03-0.045 at 390 px in the language whose title is too
  long for one line (0.045 for `tl-collections` in Japanese), 0.004 where
  it fits.)
- **Someone after a topic:** the finder (`#lektionen`, in the curriculum
  section, the hero's *Find a lesson*): every part of the course as a
  `<details>` with its lessons as links (number badges, ticks for what is
  done, as in the sidebar), and a search over the numbered titles in the
  page's language. A part's name finds all of it ("pico"), as
  `View.nav_match?` does in the course. Enter opens the first lesson found,
  Escape empties the field; the count is a `role="status"` line.
  Full-width letters count as plain ones (NFKC: "Ｒａｉｌｓ" from a Japanese
  keyboard; the course's index does the same, §3). A finished lesson's tick
  is CSS, so its link ends in `<span class="sr-only"> (done)</span>`
  (`navLessonDone`), as in the course. The search is kept in `history.state` (`remember`), so back
  from a lesson shows what was found; `pages.js` keeps that state when it
  writes `?lang=`. **A new anchor on this page** (`#lektionen` is one) must
  be added to the list in `welcome.html`'s first script: every other hash
  is taken for an old link to a lesson and sent on to the course.

**The language before the first paint.** The page is German in the HTML
(`<html lang="de">`: what a search engine and a browser without JavaScript
read; `assets/pages.css` shows the `[data-l]` texts by `<html lang>`), and
`pages.js` is deferred - it used to run after the first paint, so an
English, Japanese, French or Italian reader saw German for a moment and
then everything below the headline moved (CLS 0.03-0.04 on a desktop for
fr/it, 0.03-0.15 on a phone for all four). Now a small script in the
`<head>` sets `<html lang>` before any text is parsed: `?lang=`, else
`chunky_lang`, else the browser's languages, else German - **the same
choice as `pages.js`' `pick`; change both** (`pages.js` still runs, sets the
title and the links, and has the last word; `test/jump_test.mjs` checks the
head script alone, with `pages.js` kept away). It hides nothing, so a
browser without JavaScript or with the script blocked shows the German
page at once. The legal pages have no such script (two languages, short
pages). Two `<link rel="preload">` fetch the fonts of the first screen
(Outfit, Atkinson Hyperlegible Next, latin) with the style sheets: with
`font-display: swap` a late font re-wraps the headline and the lead (0.03
for English at 1280 px, 0.015 for German on a phone); on a slow line the
fonts can still come after the first paint. Measured with a
`PerformanceObserver` for `layout-shift`, deferred scripts held back
300-400 ms; after: 0.0001 on a desktop, 0 on a phone, in all five languages
for a first visit. In Chromium's phone emulation every entry has
`hadRecentInput: true` - a measurement that skips those reads 0 whatever
the page does.

**A returning learner's "Continue"** names the lesson, and a long title
takes two or three lines on a phone: filled in by the deferred `welcome.js`
it pushed everything below it down (CLS 0.05-0.06 at 390 px in all five
languages with the scripts 800-900 ms late; with fast scripts nothing is
painted in between and the measurement reads 0). So for this learner only
(`chunky_done` or `chunky_current` set) an inline script in the hero
`document.write`s `lesson-index.js` and `welcome.js` as parser-blocking
scripts before the buttons; `welcome.js`, run that early (no `#finderList`
yet), only hands over `window.chunkyDrawResume`, which a second inline
script calls once the buttons exist - the title is there at the first
paint. `welcome.js` then runs again, deferred, as for everyone. The price:
this learner's hero waits for the two files (~50 KB, cached from the first
visit). A first visitor gets neither script early. After: CLS 0 in all five
languages, scripts at once or 900 ms late (`test/phone_a11y_test.mjs`).

**Fallback fonts with the web fonts' measures**
(`assets/fonts/fonts.css`, end): `"Outfit Fallback"`, `"Atkinson
Hyperlegible Next Fallback"` and `"... Mono Fallback"` are `local()` Arial
(Liberation Sans, Arimo) and Menlo (DejaVu Sans Mono) with `size-adjust`,
`ascent-override` and `descent-override`, named right after the web font in
the stacks of `app.css` and `pages.css`. Until a late web font arrives the
text has nearly its width, so the swap re-wraps little. Measured in
Chromium on Linux (Liberation Sans / DejaVu Sans Mono; the stack without
the fallbacks ends in Inter there), fonts 1.5 s late, returning learner:
landing page at 360-430 px in five languages, mean CLS 0.033 -> 0.002,
worst 0.26 -> 0.015; a lesson at 390 px 0.06 -> 0.0003 (mean). That is
not "no shift anywhere": the fallback's width is right to about 1%, and a
paragraph whose line is full to the last word still breaks anew. A second
measurement (`hallo`, `rechnen`, `strings` in en and de at 390 px, new
visitor): mean 0.124 -> 0.028, five of six at 0.0004 or less, and the
English `hallo` 0.32 -> 0.17 (one paragraph, six lines become five). Over
eight lessons in en/de/fr/it at 390 and 1280 px, 10 of 664 paragraphs take a
different number of lines with the fallback; 98.5% is the `size-adjust`
with the fewest (97% 34, 98% 19, 99% 12). **Not
measured on a real phone**: iOS has Arial; Android has none of the four
`local()` fonts.
Lesson paragraphs are capped in `em`, not `ch` (`.lessonText p`): a `ch` is
the "0" of the font that is there, and with the fallback the paragraphs
were 100 px narrower until the web font came.

**For Android: a second fallback on Roboto** (2026-12-16; `"Outfit
Fallback Roboto"`, `"Atkinson Hyperlegible Next Fallback Roboto"`, after
the Arial ones in the stacks, so only a device without Arial reaches
them). Roboto's regular is 99.8% of Atkinson's width, but its bold is
5.8%, its italic 2.6% and its bold italic 8.8% narrower, so each face has
its own `size-adjust`. Measured in Chromium on Linux against the Roboto
files of `@fontsource/roboto` 5.3.1 (the text of the first eight lessons
in en/de/fr/it), and tried in a Chromium whose fontconfig has only Roboto,
DejaVu Sans Mono and the emoji font: of 768 paragraphs and headings (eight
lessons, en/de/fr/it, 390 and 1280 px) 17 took a different height without
it, 12 with it. **No Android device was tried**: whether Chrome there
finds the bold and italic faces under `local("Roboto Bold")` ... is not
known (a face it does not find goes on to the system font, as before),
and code has no such fallback (Android's monospace was not measured).
The Arial fallback's `size-adjust` was tried again at 98.2, 98.5 and
98.8%: 11, 10 and 10 of 768 - it cannot do better than about 1.3%.

**So the course does not rely on the fallbacks** (2026-12-16). `index.html`
preloads the four fonts of a lesson's first screen (Atkinson Hyperlegible
Next and its italic, Outfit, Atkinson Hyperlegible Mono, latin; 122 KB
together): before,
they were asked for when the loading screen was drawn - after `lessons.js`,
which holds the parser for megabytes. And `shell/loader.js` starts the
shell when they are there, or after 1.5 s (`FONT_WAIT`), or at once when
one cannot be had (offline, blocked): the lesson is drawn in its fonts and
nothing breaks anew. Measured, new visitor, `hallo` at 390x844 with every
font request held back 1.5 s, de/en/ja/fr/it: before 0.0002 / 0.169 /
0 / 0.0006 / 0.0005, after 0 / 0.0009 / 0.0009 / 0.0009 / 0 (what is left
is the loading screen's own line); `rechnen` and `strings` the same, 0 to
0.0009. A font later than the wait swaps in as before (4 s late: the
English `hallo` 0.169 again, and the loading screen stayed 1.5 s longer).
On a line that is slow as a whole (Chromium's throttle at 4000, 1500 and
600 kbit/s) the fonts were there before the lesson even without the wait:
0.0009. The time to the first lesson on a fast line did not change (median
of 7 cold loads 1154 ms, before 1119 ms). `test/phone_a11y_test.mjs`
checks it in five languages with the fonts 1 s late.

**The masthead while Ruby loads.** `#kernelStatus` ("Loading Ruby ...")
was a third line of the masthead and took 20-25 px with it when it went:
CLS 0.012-0.014 at 1280 px in the five languages, 0.023 at 820 px. Now it
stands where the subtitle is: both lie in one cell of a grid
(`header .headerText`), and the subtitle is `visibility: hidden` while
`<body>` has `kernel-loading` or `kernel-failed` (`App#kernel_status`), so
the cell is as tall with the status as without. After: 0 at 1280, 820 and
390 px (`test/phone_a11y_test.mjs` compares the masthead's height while
`ruby+stdlib.wasm` is held back and after).

That alone left the widths where the masthead is too narrow for a subtitle
(`@container (max-width: 600px)`: it is `display: none` there) - a window
of 521 to about 670 px and, with the lessons open beside it, 822 to about
934 px. There the status was the only thing in the cell and took two or
three lines, 16-40 px that went when Ruby was up (CLS 0.013-0.025, found
by a review on 2026-12-16 with a sweep of every 7th width from 521 to
1500 px in five languages, index open and closed). One line fits beside
the fox without making the masthead taller, so while Ruby loads the status
is one line there, cut with an ellipsis ("Chargement de Ruby ... (...");
the failure text is not cut. After: the masthead is as tall loading as
ready at all 140 widths, five languages, both states of the index; the
title alone still moves a few pixels when the status goes (0.0004). The
test has 880 and 560 px for it. Below 521 px no status is shown at all
(`header p { display: none }`), as before.

**The italic is a first-screen font too** (same review). The first version
preloaded and waited for three fonts, not the italic of Atkinson
Hyperlegible Next: `hallo` names its buttons in italics, and at 1000 px
the English `hallo` moved by 0.012 (Italian 0.0065) on a fast local line,
no request held back - the italic was asked for when the lesson was drawn
and broke one paragraph anew. With it in both lists: 0 at 390, 820, 1000
and 1280 px, the first six lessons, five languages, fonts 0.8 s late (120
loads, none at 0.001 or more). The test has the English `hallo` at 1000 px
for it; it needs the italic out of the preload AND out of the loader's
list to fail.

**The landmarks' names** (`<nav aria-label>` twice, the language buttons'
group) were German in every language. They carry `data-aria-<lang>`, and
`pages.js` (`set`) writes the page's language into `aria-label`; the legal
pages have two languages, the landing page five.

The curriculum's six cards (`#lehrplan .grid`) are the six parts of the
course **in the course's order** - Basics, Side trips, Pico, AI, timelog,
Expert - as the finder below them and the course's index have them (the two
"main path" courses keep their red edge, `.card.main`);
`test/server_test.rb` checks the order and the counts against `lessons.js`.

Where the titles come from: `html/lesson-index.js` (`window.CHUNKY_INDEX`,
~40 KB), written by `tools/build_lesson_index.rb` from `lessons.js` - ids,
titles and slugs per language, the sections, and the ui strings `navSearch`,
`navNone`, `navDone`, `navFound`, `navLessonDone`. **It goes stale** when a title, a slug, a
section, the order of the lessons or one of those strings changes: rerun the
tool (`--check` in the test run; `test/server_test.rb` checks it too).

Links: `welcome.js` writes `learn#<id>`; `pages.js` (`relink`,
`window.chunkyPages.relink`) turns every `a[data-href]`/`a[href^="learn"]`
into `learn?lang=en#id` on a static host, or into the permalink where the
server announced them - the path from `#chunky-paths` (the links in the
HTML) or built from the lesson's slug in `lesson-index.js` (the finder's).
`pages.js` fires `chunky-lang` on `document` when the language buttons
change it; `welcome.js` draws again. `server/app.rb` (`finder_html`) puts
the finder into the page in German, as permalinks with `data-href`, so a
search engine reads a link to every lesson; without the server and without
JavaScript the finder is a link into the course.

In the course (`shell/`): below every lesson `View.pager_html` draws
*← Previous / 1. Hello, World!*, *All lessons* and *Next → / 3. Variables*
(`#lessonPager`; real links, a plain click is `App#nav_click`'s). *All
lessons* and the **`/` key** (`App#open_index`; not while typing in an
editor or a field, `typing?`) bring up the index - the sidebar if it was put
away, the drawer on a phone - with the keyboard in its search field. The
window's click handler that closes the drawer skips `.pager-all`: the same
click has just opened it. `test/jump_test.mjs` walks all of this in a
browser, on a static host and (`PERMALINKS=1`) against the server.

## 7b. The MCP server (`/api/mcp`)

`server/mcp.rb` makes the course a [Model Context Protocol](https://modelcontextprotocol.io)
server for AI assistants, on the official Ruby SDK (gem `mcp`, in
`server/Gemfile`). Mounted in `server/app.rb` at `/api/mcp`, so on the
Linode Traefik's existing `/api/` route reaches it - no proxy change; on
:8011 here there is no server, so no MCP either. Connect:
`claude mcp add --transport http letsruby https://letsruby.com/api/mcp`.

- **Read-only, stateless**: the transport runs `stateless: true,
  enable_json_response: true` - one POST, one JSON answer, no session, no
  SSE; nothing is stored and nothing runs on the server (code goes out as
  a run link). It reads `html/lessons.js` through `Course.cached` (parsed
  again when the file changes), so a new lesson is there without a restart.
- **Tools** (all `readOnlyHint`): `search_lessons` (a word score over
  title/slug/id and the lesson's text, in the language asked and English),
  `list_lessons` (by `section`), `get_lesson` (Markdown: lessons.js's HTML
  converted; exercises show only their starter, never `solution`),
  `get_exercise` (the task: the `<div class='task'>` of the text cell above;
  starter; how many hint levels), `get_hint` (the ladder `hints` + `hint`,
  one level per call; `reveal_solution` gives `solution` - the tool's
  description and the server's `instructions` tell the model to use it
  only when the learner asks), `make_run_link` (an `embed.html#code=` link,
  deflate-raw + base64url as `embed.js` reads it - CRuby only, gems limited
  to gem-name characters, 16 KB of code at most), `cheatsheet` (lessons.js's
  `cheatsheet`: doc links per topic, Japanese ones for `ja`). A lesson is
  named by id, a permalink word in any language, its number or its title.
- **Resource template** `letsruby://lesson/{lang}/{id}` (the same Markdown)
  and a **prompt** `ruby_tutor(topic, lang)`.
- **Host check** (the SDK's DNS-rebinding protection): `MCP_ALLOWED_HOSTS`
  (comma-separated), else `PUBLIC_ORIGIN`'s host and letsruby.com - another
  `Host` is 403. Any `Origin` may call (no cookies, nothing private).
  Bodies over 64 KB are 413. No rate limit of its own: Traefik sends
  `/api/` to Puma directly, past nginx's limits; every call is in-memory
  work on lessons.js.
- Links point at `PUBLIC_ORIGIN` (https://letsruby.com when unset).
- **Discovery** (MCP SEP-2127, "Final" since 2026-10; the spec has *no*
  `<link rel>`): `html/.well-known/ai-catalog.json` (static, nginx sends it
  as `application/ai-catalog+json` with CORS; hardcodes
  https://letsruby.com) lists the **Server Card** at
  `GET /api/mcp/server-card` (`LetsRubyMCP.server_card`: `$schema` v1,
  `name` com.letsruby/course, the streamable-http remote and the SDK's
  protocol versions; `application/mcp-server-card+json`, CORS,
  `max-age=3600`, ETag/304 - validated against the extension's
  `schema.json`). For agents that only read pages: `html/llms.txt`, and
  index.html/welcome.html carry `<link rel="alternate"
  type="application/mcp-server-card+json">` and one to llms.txt - a hint,
  not a standard. Neither file is in the offline copy.
- **Tests**: `cd server && bundle exec ruby ../test/mcp_test.rb` (MockRequest:
  initialize, the lists, every tool, a run link decoded back, the resource,
  the prompt, a foreign host refused).

## 8. Tests and a private dev copy

```sh
cd test
node make_lessons_json.js      # test/lessons.json
ruby check_harness.rb          # every lesson but the browser-only ones x 3 languages, starter fails, solutions pass (HARNESS_ONLY=id,id: those)
ruby lint_lessons.rb           # lessons.js content: de/en/ja/fr/it parity, references, Japanese rules, Prism, gems, counts
ruby lint_lessons_test.rb      # the linter's fault-injection tests
ruby gems_harness.rb           # installer, sinatra/roda, nokogiri, bigdecimal, errors
ruby shell/run.rb              # the shell under Minitest, with PicoRuby portability scans
ruby autorun_test.rb           # live runs: runnable?, the time limit, rescue-proof
ruby earlier_cells_test.rb     # which cells above ▶ runs first (§6p)
ruby exercise_feedback_test.rb # an exercise's "feedback" (§6v)
ruby knobs_test.rb             # knobs and playgrounds: values found, ranges, "alone" (§6b2)
ruby sim_thread_test.rb       # the browser's threads (SimThread): sleep, Mutex, Queue, deadlock (§5)
ruby ansi_test.rb              # terminal colours in a cell's output
ruby game_test.rb              # show_game headless: the lesson's Snake, restart, check copies
ruby ruby2d_test.rb            # ruby2d headless: frames, draw commands, keys, mouse, replayed copies, mixing, lesson `ruby2d`'s cells
ruby step_recorder_test.rb     # ⏯'s recorder: steps, frames, hidden locals, caps, the stepper lessons' cells
ruby friendly_errors_harness.rb --summary   # 92 beginner mistakes explained by the expected rule, de/en/ja
ruby friendly_errors_robustness.rb          # explain never raises, never leaves a %{...}
ruby ../tools/offline_files.rb --check   # the offline copy's file list is current
# the browser tests: BASE is the site's root (default http://127.0.0.1:8011/, the dev server), the course is BASE + learn;
# Playwright from somewhere else: PLAYWRIGHT_PATH=/path/to/node_modules/playwright/index.mjs (test/playwright.mjs, below)
BASE=http://127.0.0.1:8011/ node browser_test.mjs   # Playwright, ~5 min
node progress_test.mjs                   # progress file, workshop, a connected folder, saves that fail, a full storage (§6a), ~1 min
node language_test.mjs                   # which language a visitor gets (§3), ~30 s
node live_test.mjs                       # live runs (§6b), ~3 min
node knobs_test.mjs                      # knobs and playgrounds (§6b2), ~30 s
node boot_failure_test.mjs               # what the page says when a runtime does not load, ~30 s
BASE=http://127.0.0.1:8011/ node offline_test.mjs   # offline mode (§6c), ~1 min
ruby dev_server_test.rb                  # the bridge rule and the embed's headers, dev server and nginx alike (§7)
ruby ../tools/build_embed_ui.rb --check  # html/embed-ui.js has the current ui strings
ruby ../tools/build_lesson_index.rb --check  # html/lesson-index.js is lessons.js's table of contents (§7c)
BASE=http://127.0.0.1:8011/ node jump_test.mjs   # the ways into a lesson: landing page, finder, pager, "/" (§7c), ~1 min;
                                                 # BASE=http://127.0.0.1:8012/ PERMALINKS=1 against the server
BASE=http://127.0.0.1:8011/ node phone_a11y_test.mjs  # phone: "Continue" shifts nothing, the lessons' button covers no text;
                                                 # the landing page's landmarks in five languages; a lesson with late
                                                 # fonts and the masthead while Ruby loads shift nothing (§7c), ~1 min
ruby ../tools/build_spinel.rb --check   # html/assets/spinel/ is the pinned build (§6n); MISSING in a checkout
                                        # that never built it (it is not in git), STALE when the pins moved on
BASE=http://127.0.0.1:8011/ node spinel_test.mjs   # lesson `spinel` in a browser: the cells, IRB, the exercise, ~2 min (§6n)
BASE=http://127.0.0.1:8011/ LANGS=en,de node fluxpinel_test.mjs   # lesson `fluxpinel` on fluxpinel.wasm, ~1 min a language (§6n2)
ruby spinel_rb_test.rb                   # spinel.rb: the CRuby run, the shell's ui strings (§6n)
ruby spinel_build_test.rb                # the plain Ruby of the compiler worker: --print-build, clang's line, IRB's verdict
# with the dev server started as FRAME_ANCESTORS="http://blog.test:*" ruby tools/dev_server.rb:
BASE=http://127.0.0.1:8011/ node embed_test.mjs     # the embedded cell (§6k), ~1 min
BASE=http://127.0.0.1:8011/ node picoruby_test.mjs  # the PicoRuby lesson (§6m), ~30 s
BASE=http://127.0.0.1:8011/ node funicular_test.mjs # the Funicular lesson's previews (§6w), ~1 min
BASE=http://127.0.0.1:8011/ node microscope_test.mjs # the expert lessons mikro-* (§6x), a few minutes
ruby funicular_test.rb                   # funicular_cells.rb: headless mount, clicks, typing (§6w)
ruby ../tools/vendor_funicular.rb --check           # html/funicular/vendor/ is the pinned Funicular mrblib
BASE=http://127.0.0.1:8011/ node jruby_test.mjs     # the JRuby lesson (§6t), ~2 min with the CheerpJ bonus
BASE=http://127.0.0.1:8011/ node ruboto_test.mjs    # the Ruboto lesson's phone (§6u), ~2 min
node ruboto_sim_test.mjs                            # the simulated Android's lifecycle rules, ~1 min
ruby ../tools/vendor_ruboto.rb --check              # html/ruboto_sim/vendor/ is Ruboto's pinned Ruby
ruby ../tools/vendor_picoruby.rb --check            # the PicoRuby runtime is what PICORUBY_VERSION.txt records
ruby pico_sim_test.rb                    # the Pico simulator under CRuby (§6r)
ruby pico_harness.rb --demos             # the Pico exercises (check_harness.rb runs it too), demo cells as a smoke test
ruby pico_laptop_test.rb                 # pico_laptop.rb, pico-ble's laptop cell
node pico_wasm_test.mjs                  # probes + every Pico demo cell on real PicoRuby.wasm, ~2 min
ruby ../tools/vendor_picoruby_mrblib.rb --check  # the vendored mrblib is unchanged
BASE=http://127.0.0.1:8011/ node pico_lessons_test.mjs de en ja   # the Pico lessons in a browser, ~2 min per language
BASE=http://127.0.0.1:8011/ node ironruby_test.mjs  # the IronRuby lesson (§6s), ~1 min; needs html/assets/ironruby/
ruby ../tools/vendor_ironruby.rb --check            # html/assets/ironruby/ is the pinned IronRuby bundle
BASE=http://127.0.0.1:8011/ node truffleruby_test.mjs  # the TruffleRuby lesson (§6z), ~1 min; needs html/assets/truffleruby/
ruby ../tools/vendor_truffleruby.rb --check            # html/assets/truffleruby/ is the pinned unkernel + image
ruby ../tools/vendor_truffleruby.rb --harness          # the x86_64 TruffleRuby check_harness.rb runs the lesson on
```

The CRuby harnesses exercise the real `browser_gems.rb` with `File.read`
fetchers and a temp `BrowserGems.root`. They use native nokogiri-pure /
bigdecimal under CRuby; force the pure BigDecimal with
`BIGDECIMAL_PURE=1 RUBYLIB=/path/to/bigdecimal-pure/lib`.
The browser tests (`test/*.mjs`) take the site as `BASE` - its root, with
the slash, by default the dev server's `http://127.0.0.1:8011/`, so
`node test/progress_test.mjs` is enough beside `ruby tools/dev_server.rb`.
`/` is the landing page (§7c): a test that wants the course opens
`BASE` + `learn` (its `COURSE`), never `BASE` alone, which would wait for
`#app` on the landing page until it times out. `permalink_test.mjs` wants
the server (port 8012), `offline_test.mjs` and `jump_test.mjs` take either.

Playwright is imported in one place, `test/playwright.mjs`, which every
`test/*.mjs` that opens a browser imports from (`import { chromium } from './playwright.mjs'`).
It takes the first of: `PLAYWRIGHT_PATH` (the entry file,
`.../node_modules/playwright/index.mjs` or `index.js`), `PLAYWRIGHT_DIR`
(the package's folder), `/usr/local/lib/node_modules/playwright/index.mjs`
(a global install, what the tests named before), the package `playwright`
as Node resolves it from `test/`. So on a machine with it elsewhere:
`PLAYWRIGHT_PATH=/opt/node-tools/node_modules/playwright/index.js node test/jump_test.mjs`.
`tools/measure_load.mjs` and `tools/render_social_cards.mjs` still name the
global path. `browser_test.mjs` needs a server with the proxy (a plain
`python -m http.server` fails the 4 proxy-dependent checks).

**CI** (`.github/workflows/test.yml`, on every pull request and push to
`main`, Ruby 3.3, read-only token, no secrets): the checks without a
browser - `lint_lessons.rb`, the `--check` of `build_lesson_index.rb`,
`build_embed_ui.rb`, `offline_files.rb` and `lesson_slugs.rb`,
`server_test.rb` and `mcp_test.rb` with the server's bundle,
`shell/run.rb`, `lint_lessons_test.rb` and the unit tests `ansi`,
`autorun`, `dev_server`, `earlier_cells`, `exercise_feedback`, `funicular`, `game`, `knobs`,
`lesson_slugs`, `microscope_rb`, `object_graph`, `pico_laptop`, `pico_sim`, `ruby2d`,
`sandbox_sim`, `sim_thread`, `spinel_build`, `spinel_rb`, `step_recorder`,
`turtle` (`*_test.rb`). Not in it: the `*.mjs` (a browser), the
harnesses (`check_harness.rb`, `gems_harness.rb`, `pico_harness.rb`,
`friendly_errors_*.rb`) and the `vendor_*.rb --check` of runtimes git does
not have. A new browser-free test file goes into the workflow's list by
hand. `browser.yml` beside it runs six
of the `*.mjs` in Chromium (`phone_a11y`, `first_run`, `endless_loop`, `jump`,
`progress`, `language`) on every pull request; the merge does not wait for it. `step_recorder_test.rb` skips its `it` case below Ruby 3.4.
The steps outside `server/` run plain `ruby`, so the workflow installs the
two gems they need and a fresh Ruby 3.3 lacks: `webrick`
(`tools/dev_server.rb`, for `dev_server_test.rb`) and `prism` 1.9.0 - with
the 0.19 that Ruby 3.3 ships, `shell/run.rb` (the portability scans) and
`lint_lessons_test.rb` fail and `lint_lessons.rb` reports 6 warnings
instead of 11, without an error.

Because `html/` is live, develop risky changes in a worktree served by a
throwaway nginx on localhost:

```sh
git worktree add -b my-change ../chunkybacon-dev main
docker network create chunkybacon-dev
docker run -d --name chunkybacon-dev --network chunkybacon-dev -p 127.0.0.1:18011:80 \
  -v $PWD/../chunkybacon-dev/html:/usr/share/nginx/html:ro \
  -v $PWD/../chunkybacon-dev/nginx:/etc/nginx/conf.d:ro nginx:latest
BASE=http://127.0.0.1:18011/ node test/browser_test.mjs
# then: git merge --ff-only, push (the host deploys it), remove container + worktree
```

A quick way to run arbitrary Ruby in a cell from Node (used for the gem
probes): set a demo cell's code with `window.cellEditors[idx].setValue(code)`,
click `.run-cell[data-idx=idx]` (with `noWaitAfter`, the page freezes) and
read `#cell-out-<idx>`.

## 9. Updating ruby.wasm

`ruby tools/update_ruby_wasm.rb` fetches the latest `@ruby/4.0-wasm-wasi`
npm package, installs `browser.script.iife.js` + `ruby+stdlib.wasm` into
`html/`, patches the loader's hardcoded jsDelivr URL to our host and rewrites
`ruby+stdlib.wasm.gz` (`tools/compress_assets.rb`). After
an update re-check: `io/wait` still absent (else the net/http shim loses),
`csv`/`benchmark` still not bundled (they auto-install from the cache),
Minitest, and the nokogiri load (deep-AST stack limits differ per build;
nokogiri-pure's CI has a wasm job for this).

## 9a. Vendored runtimes: each has a tool

The page loads its runtimes and libraries from its own server, and a push
to `main` is the deploy (§1) - so what it loads is in the repository. Each
part is written by a tool that downloads a pinned version from its
registry, checks it against the registry's checksum before unpacking, and
is rerun to update it:

| What | Where | Size | Tool | Check |
|---|---|---|---|---|
| CRuby (ruby.wasm) | `html/ruby+stdlib.wasm` | 32 MB (10 MB .gz) | `tools/update_ruby_wasm.rb` | `tools/compress_assets.rb --check` |
| PicoRuby.wasm | `html/assets/picoruby/` | 2 MB (0.9 MB .gz) | `tools/vendor_picoruby.rb [version]` | `tools/vendor_picoruby.rb --check` |
| Pyodide + packages | `html/assets/pyodide/` | 56 MB | `tools/vendor_pyodide.rb` | SHA-256 per wheel |
| sql.js | `html/assets/sqljs/` | 1 MB | `tools/vendor_sqljs.rb` | |
| Herb's parser | `html/assets/herb/` | 2 MB | `tools/vendor_herb.rb` | |
| ruby2d's Ruby | `html/assets/ruby2d/` | 0.2 MB | `tools/vendor_ruby2d.rb` | SHA-256 from rubygems.org |
| IronRuby (.NET 10 wasm) + QRCoder, Markdig | `html/assets/ironruby/` (not in git, §6s) | 70 MB (20 MB .gz) | `tools/vendor_ironruby.rb` | `tools/vendor_ironruby.rb --check` |
| unkernel (Linux as wasm) + TruffleRuby disk image | `html/assets/truffleruby/` (not in git, §6z) | 97 MB (about 65 MB over the wire for a start) | `tools/vendor_truffleruby.rb` | `tools/vendor_truffleruby.rb --check` |
| the gem cache | `html/gems/cache/` | 11 MB | `tools/build_gem_cache.rb` | |
| TeaVM JRuby + USGS data (not in git) | `html/assets/jruby/` | 37 MB (7 MB over the wire) | `tools/vendor_jruby.rb` | `tools/vendor_jruby.rb --check` |
| the Swing bonus's jars (not in git) | `html/assets/jruby-swing/` | 38 MB (ranges, ~20 MB fetched) | `tools/vendor_jruby_swing.rb` | `tools/vendor_jruby_swing.rb --check` |
| Ruboto's Ruby (the Ruboto lesson's phone, §6u) | `html/ruboto_sim/vendor/` | 15 KB | `tools/vendor_ruboto.rb` | `tools/vendor_ruboto.rb --check` |

Afterwards `tools/compress_assets.rb` (the `.gz` copies) and
`tools/offline_files.rb` (the offline copy's list). The PicoRuby lesson
(§6m) added no file to this: it runs a second instance of the shell's
runtime. Re-running `tools/vendor_picoruby.rb` for the pinned version
writes the same bytes; only `PICORUBY_VERSION.txt` and `NOTICE.md` are its
own record.

Leaving these out of git and generating them on the host would keep the
repository smaller (Pyodide is most of it), but needs a build step on
every deploy and the network on the host - and history keeps every
version committed so far either way. Worth it only together with a change
to how the host deploys; until then, update a runtime only when there is a
reason to, since every version stays in the history.

## 10. Related repositories

- [nokogiri-pure](https://github.com/Largo/nokogiri-pure) - differential
  tests against native Nokogiri; `wasm/test.sh` runs loofah &
  rails-html-sanitizer under ruby.wasm and diffs against native output.
- [bigdecimal-pure](https://github.com/Largo/bigdecimal-pure) - no NaN/
  Infinity, no `BigDecimal.limit/mode`; `BigMath` via Float.
- [ruby_pptx](https://github.com/Largo/ruby_pptx) - REXML backend
  (`RUBY_PPTX_XML_BACKEND`) is what runs here; lesson `pptx`.
- [BrowserRubyKoans](https://github.com/Largo/BrowserRubyKoans) - the
  original foundation (koans.idogawa.com), linked as the follow-up course.
- [three-rb](https://github.com/lef237/three-rb), [lacci / scarpe](https://github.com/scarpe-team/scarpe)
  - lessons `three` and `scarpe`.
- [Prawn](https://github.com/prawnpdf/prawn), [HexaPDF](https://hexapdf.gettalong.org/)
  (AGPL-3.0 or commercial) - lesson `pdf`.

## 10a. The companion gem (`gem/`)

`chunky_bacon` (named by the RubyGems guide: two words, underscore, module
`ChunkyBacon`) takes the course to the learner's computer. Pure Ruby, no
dependencies, Ruby >= 3.1. Code MIT; the fox drawing (`lib/chunky_bacon/fox.txt`,
read by `fox.rb`) CC BY-SA 4.0 like the course's other content
(`LICENSE-ASSETS`) - any further asset goes into a file of its own and under
that license too. Contact in the gemspecs: web@idogawa.com.

- `require "chunky_bacon"` defines the notebook helpers as private Kernel
  methods - same names, arguments and defaults as `main.rb`'s. What the page
  showed below a cell becomes a file in the program's folder
  (`ChunkyBacon.output_dir`), opened in the system viewer
  (`ChunkyBacon::Opener`; `CHUNKYBACON_OPEN=0` turns that off). Status lines
  go to stderr. `show_browser` runs `ChunkyBacon::Server`, a tiny HTTP server
  on 127.0.0.1, and keeps the program alive after its last line until
  Ctrl+C. `show_three`/`show_shoes`/`show_game` raise `ChunkyBacon::NotHere` with what
  to do instead. When `main.rb` changes a helper, change the gem's too.
  `show_objects` comes from `lib/chunky_bacon/object_graph.rb`, a copy of
  `html/object_graph.rb` (`test/object_graph_test.rb` fails when they
  differ); its SVG goes through the gem's `show_image` as
  `chunky-image-N.svg`. `turtle { }` likewise, from
  `lib/chunky_bacon/turtle.rb` (`test/turtle_test.rb`), an animated SVG.
  `show_audio` saves `chunky-sound-N.wav` (samples written as 16-bit mono)
  and opens it; a path opens that file.
- Under ruby.wasm (`ChunkyBacon.browser?`) the gem leaves the page's helpers
  alone and only adds the fox. Lesson `gems` opens with
  `install_gem "chunky_bacon"` + `ChunkyBacon.shout`, from the gem cache
  (`html/gems/cache/chunky_bacon-0.1.0.gem`, the published file - same SHA-256
  as on rubygems.org; first in `tools/build_gem_cache.rb`'s list, so its chip
  leads the gems panel). A new release does not need a new cached copy unless
  the lesson uses something new.
- `chunkybacon` (exe): the fox; `chunkybacon run [FILE]` = a child Ruby with
  `-r chunky_bacon`, the terminal as stdin, its exit status.
- `gem/chunkybacon` and `gem/chunky-bacon` are aliases (like `rubyllm` for
  `ruby_llm`): each depends on `chunky_bacon >= 0.1` and requires it, and
  needs no new release when `chunky_bacon` gets one. They keep the other
  spellings from going to someone else.
- Tests: `cd gem/chunky_bacon && rake test` (Minitest; the CLI tests run the
  real command in a temp folder).
- Releasing: bump `lib/chunky_bacon/version.rb` and the CHANGELOG, commit,
  then push a tag `chunky_bacon-v<version>`. `.github/workflows/release.yaml`
  tests, checks the tag against `version.rb`, builds all three gems and
  pushes them by **trusted publishing** (rubygems.org trusts that workflow
  file in this repo with the `rubygems` environment; no API key exists - the
  environment name is part of each gem's trusted-publisher entry on
  rubygems.org, so rename both or neither). It
  pushes `chunky_bacon` first and skips versions already on rubygems.org, so
  the aliases stay at 0.1.0 until their own version is bumped. The workflow
  can also be started from the Actions tab.

## 10b. The look: the 2 CV palette and _why's foxes

The page borrows the design language of Citroën's 2 CV Concept (Paris, 2026),
redrawn - no Citroën logo, wordmark or typeface. The tokens are at the top of
`html/assets/app.css`:

- **One warm field, one dark cap.** `--cap` (#1e2229) for the masthead, the
  code editors and the footer; Infra Red (`--infra`, #ee3f24) only for big
  fields and lines, never for text (white on it is 3.9:1). Links and Run use
  `--bacon` (#bd2d00, 5.2:1 on the page).
- **Cream means pressable.** Every button is a `--bakelite` pill with an ink
  outline; Run is the one deep-red action.
- **Light is a line.** The current lesson has an Infra Red edge; a focused or
  running cell lights both side edges in `--glow`.
- **Tasks are cane mustard** (`--fat`, `--mustard`); the footer sits under a
  strip of the seats' tartan.
- **Type:** Outfit (self-hosted, `fonts.css`) for headings, the masthead and
  buttons; Atkinson stays for reading and code; Shantell Sans for the foxes'
  bubbles.

The foxes are why the lucky stiff's, from the chunky bacon strip in chapter 3
of the poignant guide (CC BY-SA 2.5, as poignantguide.net states). They have
no names - "chunky bacon" is what they shout, so the welcome bubble says "one
of the foxes from why's guide", never "I'm Chunky Bacon". The files in
`html/assets/why-foxes/`: `chunky-bacon.svg` (both foxes shout, an animated SVG
that holds still under prefers-reduced-motion: the loading screen and a
passed exercise), `fox-tall.svg` (the masthead and the speech bubble),
`fox-head.svg` (favicon, the running Run button), `fox-small.svg`. The
social cards (`docs/social/card.html`) put `chunky-bacon.svg` inline, held
still with both balloons out, and credit it in their footer. A passed
exercise swaps the bubble's fox for the shouting pair; `cheer_again` in
`shell/app.rb` gives the SVG a fresh `#n` fragment so it plays again.

To rebuild them: `tools/why_foxes/trace.py` splits the panel into parts
(`spec-4c.json`: boxes per part, a `grab` box for the "k" drawn into a balloon
line) and traces each with potracer; `build.py` writes the SVGs. They need a
venv with `potracer numpy pillow scipy`:

    python3 tools/why_foxes/trace.py the.foxes-4c.png 4c.json 11 9 275 233 tools/why_foxes/spec-4c.json
    python3 tools/why_foxes/build.py 4c.json /tmp/fox-layers html/assets/why-foxes

## 11. Open ends

Current work in progress has its own file: `docs/OPEN_WORK.md`.

- `NATIVE_GEMS` is a hand-kept list; a gem not on it still gets downloaded
  before its `extconf.rb` is noticed (cheap, but the message arrives late).
- The gem still shows the original Chunky drawing (so do the embed and
  show_letter's envelope); the page and the social cards show _why's
  foxes (§10b).
