# Fact ledger: lesson `fluxpinel`

Checked 2026-12-08. Versions: Spinel and Fluxpinel at matz/spinel
ed262c0 (2026-12-08, `tools/spinel.json`; Fluxpinel `VERSION` 1), the
page's build of them (`tools/build_spinel.rb` + `tools/build_fluxpinel.rb`,
FFI=0 THREADS=0, wasm32-wasi); CRuby 4.0.10 on the Hetzner box (Intel Xeon
E3-1275 v5, 8 cores, Debian 13, Linux 6.12). Sources:

- README = `fluxpinel/README.md` at ed262c0
  (https://github.com/matz/spinel/blob/ed262c0091b7e8e075fe81fa404194f46df0343f/fluxpinel/README.md)
- limitations = `docs/limitations.md` at ed262c0
- Part 1 = HASUMI Hitoshi, "ダイナミックSpinel(1) eval編", hasumikin.com,
  2026-10-24 (https://hasumikin.com/2026/10/24/fluxpinel-1.html)
- Part 2 = HASUMI Hitoshi, "ダイナミックSpinel(2) DSLプラグイン編",
  hasumikin.com, 2026-10-24 (https://hasumikin.com/2026/10/24/fluxpinel-2.html)
- native = a native Spinel/Fluxpinel built from ed262c0 on the box
  (`make` in the checkout; Fluxpinel `make FFI=0 THREADS=0`, the page's
  configuration)
- bench = `ruby tools/bench/fluxpinel_logq.rb WORKDIR` (raw output below)
- page = `node test/fluxpinel_test.mjs` (Chromium, the lesson's cells on
  fluxpinel.wasm)

Rules: `.claude/skills/fair-claims`. Cell numbers are the lesson's (all
five languages have the same cells and the same claims).

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, en) | Verdict | Source / measurement | Fix |
|---|------------------|---------|----------------------|-----|
| 1 | Spinel refuses `eval` of a String and `define_method` with a computed name (0) | ✅ | limitations L54, L60; native ed262c0: "unsupported eval of a runtime string is not supported by AOT compilation", "Module#define_method with a non-literal name is not supported; use a literal Symbol or String" (cells 5 and 7 of this lesson, as separate files) |  |
| 2 | "a Ruby implementation with two engines on one runtime": an interpreter that runs all of the program from its source, and Spinel, which compiles a part AOT (0) | ✅ | README L3-8 (quoted) |  |
| 3 | The interpreter walks Prism's syntax tree, no bytecode; value representation, heap, GC, exceptions and many built-in methods are Spinel's runtime's (0) | ✅ | Part 1, "アーキテクチャ": "FluxpinelはPrismのASTを直接たどるインタプリタ（tree-walking interpreter）です。バイトコードにはしません。" / "値の表現、ヒープ、GC、例外、組み込みメソッドの多くは、Spinelのランタイムのものを使います。" |  |
| 4 | A value crosses between compiled and interpreted code as it is, without a copy (0) | ✅ | README "What you get" ("A value crosses as it is, with no copy and no conversion"); Part 1 ("ひとつのヒープ") |  |
| 5 | Since 7 December 2026 Fluxpinel is the directory `fluxpinel/` of Spinel's repository; hasumikin/fluxpinel is read-only (0) | ✅ | merge commit ee30d1d827bf "Merge PR #14101: Add Fluxpinel as the directory fluxpinel/", committer date 2026-12-07T06:52:57Z (`gh api repos/matz/spinel/commits/ee30d1d…`); `gh api repos/hasumikin/fluxpinel`: archived = true, description "Fluxpinel is the directory fluxpinel/ of matz/spinel. This repository is read-only." |  |
| 6 | Every cell runs on real Fluxpinel in the browser, its C compiled to WebAssembly from the Spinel commit of lesson `spinel` (ed262c0, 8 December 2026), on Spinel's runtime (0) | ✅ | `tools/spinel.json` (commit, date); `tools/build_fluxpinel.rb` compiles fluxpinel/src/main.c and links the page's libspinel_rt.a; page test runs all six cells |  |
| 7 | `RUBY_ENGINE` is "spinel" so that a branch on it goes the same way in the interpreter and in compiled code (2) | ✅ | README L423-425; page: prints `spinel` |  |
| 8 | An Integer that grows too big becomes a big number, as in CRuby (2) | ✅ | README "The interpreter" (promote mode); the build passes -DSP_INT_OVERFLOW_MODE_PROMOTE; page: `p 2**100` prints 1267650600228229401496703205376 like CRuby |  |
| 9 | The compiled programs of lesson `spinel` stop with a RangeError at 32 bits in this page (2) | ✅ | docs/HANDOVER.md §6n "Limits a learner meets"; lesson `spinel` cell 6 |  |
| 10 | The page's Spinel compiles `method_missing` too, where its analysis knows the receiver (2) | ✅ | limitations L55 ("dispatched where analysis knows a receiver class that has a hook"); native ed262c0: cell 3 (Settings) compiles and prints what CRuby prints. Replaces PR #57's row 2 ("Spinel never calls method_missing"), true at 9d197f2, ❌ at ed262c0 |  |
| 11 | Spinel's table of methods is fixed before the program runs (4) | ✅ | limitations L60, reason column: "the compiled method table cannot acquire a runtime-built method" |  |
| 12 | Fluxpinel hands the String to Prism while the program runs; the code in it sees the surrounding locals, as in CRuby; a `def` in one String is there for the next (6) | ✅ | Part 1, "evalの中身" and "evalしてみる" (`x = 10; eval("x = 20"); x` → 20; `def sq` in one string callable from a later one); page: cell 7 prints what CRuby prints |  |
| 13 | Plugins as files loaded at run time need no new build (8) | ✅ | README "What you get": "The binary loads a Ruby file at run time. You change a plugin, and you do not compile again." |  |
| 14 | Steps 0-4 of `spin.toml` (no settings; `[dependencies]`; `aot = "lib/aot.rb"`; more requires + RBS, fewer boxes; `main = "App.main"`, interpreter stays for plugins, scripts, a console) (10) | ✅ | README "From the interpreter to native code, one step at a time" |  |
| 15 | `xpin check` shows the step and the lines Spinel cannot compile; `xpin build` builds the native part; `xpin run` runs the fastest ready version; by default, when the native part is out of date, it starts in the interpreter at once and builds in the background; `on_stale` in `[fluxpinel]` can make it wait for the build; a project with a package that has C always waits (10) | ✅ (after the fix) | README "What each step keeps", "No wait before a run" (L120-137: `on_stale` = "interpret" (default) / "build" / "ask"; "A project with a package that has C always waits for the build: the interpreter alone does not have that C.") | ~~"if the native part is out of date, it starts in the interpreter at once"~~ without the default, `on_stale` and the C-package exception: ⚠️, fixed in PR #60 (CodeRabbit review) |
| 16 | logq (part 2, 24 October 2026): Spinel compiles `app.rb` (reading into columns, every loop over the rows); a user's query file is read at each start (11) | ✅ | Part 2 "ファイル構成"; examples/logq/README.md (table "Who writes it / When it runs") — from PR #57's ledger, row 6 |  |
| 17 | The two reports quoted (11) | ✅ | examples/logq/queries/errors.rb (first two reports, verbatim); Part 2 — PR #57 row 7 |  |
| 18 | No class defines `where_status`/`count_by_path`; `dsl.rb` (run by Fluxpinel at each start): `method_missing` reads the name, `define_method` adds the method on its first call, `send` calls it, `instance_eval` runs a report's block; no new build for a changed query or DSL (11) | ✅ | examples/logq/dsl.rb and README at ed262c0; Part 2 "DSLの土台" — PR #57 row 8 |  |
| 19 | README lists "run as fast as CRuby" under what Fluxpinel cannot do yet; optcarrot: about 10 fps vs about 55 fps for CRuby 4.0.9 (13) | ✅ (README's numbers, labelled; YJIT not stated there, so the lesson names no JIT) | README L327 and L371-372 ("On 180 frames, Fluxpinel runs at about 10 fps, and CRuby 4.0.9 at about 55 fps"). Interpreter against interpreter; not reproduced here |  |
| 20 | Each step of a query is one call into compiled code (three for the slow-5xx chain); the loops over a million rows run there; the Range is handed over as a value and the compiled loop checks `cond === v`; the interpreter's work grows with steps, not rows; a block per row enters the interpreter once per row (13) | ✅ | Part 2 "Fluxpinelの効かせ方"; logq README — PR #57 rows 11, 12 |  |
| 21 | His table (1,000,000 lines, median of 7, one core pinned, CRuby 4.0.9 with/without YJIT/ZJIT; reading 1.56/1.50/1.53/0.56 s; errors.rb 2.21/2.02/2.07/0.79 s; per_row_block.rb 2.43/2.26/2.35/2.14 s; same app.rb/dsl.rb/queries on CRuby print the same) (13) | ✅ (author's measurement, labelled) | Part 2 "結果" — PR #57 row 13. Fair per the skill: both JITs, same machine and run, wall time of the whole run, the case where CRuby keeps up in the same table. The machine is not named in the article |  |
| 22 | About 2.8x CRuby's interpreter, about 2.6x CRuby with YJIT or ZJIT; with a block per row hardly different from CRuby (13) | ✅ | Part 2 states both (2.21/0.79 = 2.80; 2.02/0.79 = 2.56; 2.07/0.79 = 2.62) — PR #57 row 14 |  |
| 23 | The README of ed262c0 gives newer numbers of his: errors.rb about 1.0 s, CRuby 4.0.9 about 2.3 s, about 2.2 s with YJIT or ZJIT (13) | ✅ (author's, labelled) | README L271-273 |  |
| 24 | Our run (8 December 2026, ed262c0, CRuby 4.0.10, Xeon E3-1275 v5, 1,000,000 lines, median of 7 on one core; each time a whole new process, start-up and the JITs' warm-up included): errors.rb 2.90 / 2.70 / 2.80 / 1.39 s; about 2x CRuby, about 1.9x CRuby + YJIT; per_row_block.rb: Spinel + Fluxpinel slowest, 3.47 s vs 3.10 s CRuby, 2.92 s YJIT (13) | ✅ | bench (raw output below): 2.90/1.39 = 2.09, 2.70/1.39 = 1.94, 2.80/1.39 = 2.01. Outputs of every run compared with CRuby's: equal. Fluxpinel built as its README says (`make deps`, `make host` with threads and FFI, logq's KERNEL_ENTRIES). The box is a shared server (other services running), not an idle benchmark machine | The lesson first gave the figures without saying they are whole-process times (start-up and warm-up included): ⚠️, fixed in PR #60 (CodeRabbit review). The script times each sample from spawn to exit (`Open3.capture2` around a fresh `taskset ... ruby`/`logq` process) |
| 25 | These are native programs, not WebAssembly in this page (13) | ✅ | part 2, README, bench all native; fair-claims "Inside the browser is not a computer" |  |
| 26 | Conclusion: not "dynamic or fast" but where to draw the line (13) | ✅ | Part 2 "つぎはいよいよRails": "問題は「動的か、速いか」ではなく「どこに線を引くか」でした" — PR #57 row 15 |  |
| 27 | Install with rbenv + ruby-build: C compiler, make, libffi, about two minutes; `git clone https://github.com/hasumikin/fluxpinel ~/.rbenv/plugins/fluxpinel`, `rbenv install fluxpinel-1`, `rbenv local fluxpinel-1` (14) | ✅ (as the README says; the clone URL is the archived repository, which the README of ed262c0 still names) | README "Install" L141-160 |  |
| 28 | `ruby`, `irb`, `xpin` (`init`, `check`, `build`, `run`, `console` = IRB with the native part loaded) (14) | ✅ | README command tables |  |
| 29 | In a Spinel checkout `make fluxpinel`; `bin/spinel run script.rb`, `bin/spinel irb` (14) | ✅ | README "Relation to spinel" |  |
| 30 | The page has no threads and no libraries with C (`json`, `set`, `date` …); Fluxpinel's own build links their C in and calls it through libffi; pure-Ruby `optparse`, `csv`, `forwardable` work (14) | ✅ | the build: FFI=0 THREADS=0; fluxpinel/src/ffi.c (without FX_FFI: "native_lib in a build with no FFI"; with it: libffi calls) and the Makefile (FFI_LIBS = -lffi -ldl, native.flags from tools/native_link.rb: the packages' objects linked in); native FFI=0 build: json, set, strscan, stringio, securerandom, base64, time, date, digest, tempfile fail, optparse, csv, forwardable, erb, logger, uri, pathname, rexml load; page test: optparse loads, json gives the message |  |
| 31 | Step 0 (no settings, the interpreter runs everything) is the most flexible step and the slowest (10) | ✅ (the README's words; checked 2026-12-09) | README "Step 0" (L32-34): "This step is the most flexible one and the slowest one." Consistent with row 19 (interpreter about 10 fps vs about 55 for CRuby on optcarrot) |  |
| 32 | The page's WebAssembly build of Fluxpinel is made without libffi (`FFI=0`), so libraries with C do not load here (14) | ✅ (after the fix; checked 2026-12-09) | `tools/build_fluxpinel.rb` (`make FFI=0 THREADS=0`, `-DFX_FFI=0`); fluxpinel/src/ffi.c at ed262c0 L20 ("Built with FX_FFI=0 (no libffi), a declaration is a gap."); page test: `require "json"` gives "unsupported native_lib in a build with no FFI" | ~~"WebAssembly has no libffi"~~: ❓ as a statement about WebAssembly in general (not checked against libffi's ports), replaced by what the page's build does; PR #60 (CodeRabbit review) |
| 33 | The last line of cell 3 is no crash: nobody set `colour`, `method_missing` passes the call on to `super`, Ruby raises `NoMethodError`, the cell rescues it and prints its message; Spinel compiles the cell and prints the same three lines (4) | ✅ (checked 2026-12-10) | the cell's own code (`rescue NoMethodError => e`, `puts "rescued #{e.class}: #{e.message}"`); CRuby 4.0.10 and the page's Fluxpinel print `localhost:8080`, `true`, `rescued NoMethodError: undefined method 'colour' for an instance of Settings`; the page's Spinel (letsruby.com, lesson `spinel`, 2026-12-08 (ed262c0), the cell pasted in): compiled, linked, ran, "CRuby prints exactly the same" | the cell printed the bare message before, which read as a failure of the cell |
| 34 | What Spinel prints for cell 5 (`define_method`), quoted as a block: `main.rb:4: Module#define_method with a non-literal name is not supported; use a literal Symbol or String (see docs/limitations.md)`, `1 refusal, nothing written` (4) | ✅ (checked 2026-12-10) | the page's Spinel (letsruby.com, lesson `spinel`, 2026-12-08 (ed262c0)), cell 5 pasted in: "Spinel cannot compile this:" and these two lines, verbatim; the line number is the cell's (its first `define_method`, the same line in all five languages) | replaces the message quoted in the sentence (row 1) |
| 35 | What Spinel prints for cell 7 (`eval`), quoted as a block: ``main.rb:3: unsupported eval of a runtime string is not supported by AOT compilation (define the code statically): node 6 (CallNode `eval`) recv=-/ty-1 argc=1 arg0ty6``, `1 refusal, nothing written` (6) | ✅ (checked 2026-12-10) | the page's Spinel as in row 34, cell 7 pasted in: these two lines, verbatim, the compiler's node description included | replaces the message quoted in the sentence (row 1) |
| 36 | The label above a cell names the Rubies that run it; a block labelled Spinel shows what Spinel prints for the cell below it as it is written here, and does not change when the cell is changed (0) | ✅ (checked 2026-12-10) | `Course#runs_on` and `View.cell_html` ("Fluxpinel + CRuby" above each of the lesson's seven code cells: `main.rb` hands every cell to `fluxpinel(...)`, which CRuby runs first, `html/spinel.rb`); the two `figure.says` blocks of rows 34 and 35, each before its cell, static HTML of the lesson's text (nothing runs Spinel in this lesson); `test/shell/course_store_view_test.rb`, `test/fluxpinel_test.mjs` |  |

Not taken over from PR #57: row 10, the author's estimate in part 1 that
the interpreter is "たぶん数十倍遅い" (probably tens of times slower than
CRuby) - the README of ed262c0 has a measurement instead (row 19). Rows 1-3
(Spinel's limits at 9d197f2) are replaced by rows 1, 10 and 11 for
ed262c0. PR #57's runnable cell 12 (the queries written out as methods,
because Spinel could not compile the DSL) became cell 11 here: the real
DSL shape, `method_missing` + `define_method`, on Fluxpinel.

## Raw output: tools/bench/fluxpinel_logq.rb (2026-12-08)

```
ruby 4.0.10 (2026-11-19 revision a704b7cd95) +PRISM [x86_64-linux]
Spinel/Fluxpinel ed262c009, Fluxpinel 1
Intel(R) Xeon(R) CPU E3-1275 v5 @ 3.60GHz, 8 cores, Linux 6.12.90+deb13.1-amd64
1000000 lines, median of 7 runs, taskset -c 2, wall time of the whole process

                   errors.rb         per_row_block.rb
CRuby              2.90 s            3.10 s
CRuby + YJIT       2.70 s            2.92 s
CRuby + ZJIT       2.80 s            2.96 s
Spinel + Fluxpinel 1.39 s            3.47 s
```
