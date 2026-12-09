# Fact ledger: lesson `truffleruby` (and TruffleRuby in `rubies`)

Checked 2026-12-08 against TruffleRuby 40.1.1 (CHANGELOG/README at
github.com/truffleruby/truffleruby), CRuby 4.0.10. Measurements on the
Hetzner box: Intel Xeon E3-1275 v5 @ 3.60 GHz — 4 cores, 8 hardware threads
(Linux shows 8 processors), Debian 13. Every measurement below lists its
command and the script's unedited output; the scripts are in `tools/bench/`.
Rules: `.claude/skills/fair-claims`. Process: `.claude/skills/fact-check`.

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, de) | Verdict | Source / measurement | Fix |
|---|------------------|---------|----------------------|-----|
| 1 | TruffleRuby parallelises thread-safe C extensions "seit TruffleRuby 40" (12) | ❌ | Slides p. 26: what is new in 40 is the faster Java⇔C calls (LibFFI in 34 → Java FFM API in 40). CHANGELOG 25.0.0: "Run C extensions marked as `rb_ext_ractor_safe()` or `rb_ext_thread_safe()` in parallel (#2136)" — released 2025-09-16 | "seit TruffleRuby 25" — **fixed in PR #56** |
| 2 | "TruffleRuby 40 ist kompatibel zu Ruby 4.0" (rubies 4) | ⚠️ | README: version AB.C.D "aims to be compatible with CRuby A.B"; "not 100% compatible with MRI 4.0 yet"; ~98 % of ruby/spec | "zielt auf Ruby 4.0 (besteht rund 98 % der ruby/spec)" — **fixed in PR #56** |
| 3 | "in vielen Benchmarks das schnellste Ruby überhaupt" (rubies 4) | ⚠️ | Vendor claim: README links eregon.me 2022 yjit-bench post; YJIT has improved since | "laut seinem Team auf yjit-bench das schnellste Ruby (Messung von 2022)" + link — **fixed in PR #56** |
| 4 | "für ein kurzes Skript startet CRuby schneller und braucht weniger Speicher" (18) | ⚠️ | README: Native startup "as fast as MRI startup". `tools/bench/startup.rb` (run B below; CRuby measured with YJIT off **and** on — for a script this short YJIT has nothing to compile, the two are equal within noise): `-e 'puts 1'` CRuby 49 ms / 15 MB (YJIT 49 ms / 15 MB), TruffleRuby CE 13 ms / 56 MB, Oracle 17 ms / 65 MB; with `require "json"` + parse: CRuby 53 ms / 15 MB (YJIT 55 ms / 16 MB), CE 78 ms / 171 MB, Oracle 86 ms / 165 MB | Memory: true. Startup: depends — empty script starts faster on TruffleRuby Native; with `require "json"` and a little parsing (the one load we measured) CRuby is faster — not generalised to "any code loading". Lesson: "mit `require "json"` und etwas Parsen war in unserer Messung CRuby schneller" — **fixed in PR #56** |
| 5 | ERB, 8 threads, "8 Kerne": CRuby 256 p/s, TruffleRuby Community 529, Oracle 1038, "viermal CRuby, schon mit einem Thread etwa 20 % schneller" (14) | ❌ unfair | CRuby ran **without YJIT**; the machine has 4 cores / 8 hardware threads, not 8 cores. Re-run (`tools/bench/threads_json_erb.rb`, MODE=erb, 5 s warm-up, 10 s steady; run B below): with YJIT CRuby 341 (8 thr) / 338 (1 thr); Community 527 / 215; Oracle 1021 / 294 (spread across the three runs: ERB — the first run within 4 % of run B; run A, which overlapped other load, 13–19 % lower in four rows (CE 1 thr 186 vs 215, Oracle 1 thr 245 vs 294, CRuby+YJIT 8 thr 277 vs 341, CRuby 8 thr 217 vs 256) and within 5 % in the other four; JSON — up to ±13 % between runs (CRuby 89/92/102, +YJIT 94/100/92, CE 40/37/36), which is why the lesson gives no JSON figures) | "on a server with 4 cores and 8 hardware threads, **Oracle GraalVM** about 1020, three times CRuby with YJIT (about 340) at 8 threads; TruffleRuby **Community** about 530 (about 1.5×); with one thread CRuby+YJIT is ahead (about 340 vs 290 Oracle, 220 Community)" — **fixed in PR #56** |
| 6 | JSON.parse ran in parallel but stayed slower than CRuby (14) | ✅ | 8 threads, run B: CRuby 102/s (YJIT 92/s), TruffleRuby Community 36/s at 3.0 busy, Oracle 36/s at 6.1 busy (run A: 89 / 94 / 40 / 36) | keep; numbers were 51 vs 101 earlier, now 36–40 vs 90–100 — give no figure or the range |
| 7 | Benoit: "~15- bis 40-mal langsamer als direkt auf einem Laptop" (8) | ⚠️ | Tweets x.com/eregontp/status/2130056769732821443 and follow-up: "~16x slower in the browser than natively", "Actually >40x slower … but it's hard to compare because we should compare peak to be fair". Not "Laptop" — "natively/locally" | "nach seiner Schätzung rund 16-mal, beim Aufwärmen über 40-mal langsamer als nativ – genau vergleichen lässt sich nur die Spitzenleistung" — **fixed in PR #56** |
| 8 | Gist: warm in < 1 s locally, compile of squares_each ~44 ms, 2224 vs 2237 i/s for n = 1 000 000 (10) | ⚠️ | Gist 3793b847844743abcf52cfdb90507590: 2.224k vs 2.237k i/s ✅; "<1 s", "44 ms" from his tweet ✅. Measured on **Oracle GraalVM Native**, the page runs Community; "Laptop" not stated | say "auf seinem Rechner, mit Oracle GraalVM" — **fixed in PR #56** |
| 9 | Helvetic Ruby 2026, talk "Running Native Extensions and Ruby Code in Parallel Threads", 4 × JSON.parse + 4 × ERB (12, 16) | ✅ | Slides (already linked in the lesson): https://eregon.me/blog/assets/research/running-native-extensions-and-ruby-code-in-parallel-threads-helvetic-ruby.pdf — title (p. 1), demo code `JOBS = [JSON.parse] * 4 + [ERB.render] * 4` (p. 17), "4 threads × 1000 JSON.parse of a 20 MB document, 4 threads × 4000 ERB renders of a 5000-row HTML report" (p. 9) | — |
| 9a | "hielten 6,5 Prozessorkerne beschäftigt", "TruffleRuby auf Oracle GraalVM" (12, 16) | ❓ | Not in the published slides (no core count, no edition named). Only source: Andi's photo during the live demo | replace with the slides' own result (9b), or keep only with "im Vortrag live gezeigt" and no edition — **fixed in PR #56** |
| 9b | (12, 16) Demo results, p. 15, "lower is better": CRuby 4.0 20 s, +YJIT 15 s, +Ractors 12 s, TruffleRuby 40 6 s | ⚠️ | Slides p. 15 (a bar chart; numbers read off it). The slides name neither the TruffleRuby edition nor the machine. What is measured: the time of a fixed amount of work (p. 9: 4 threads × 1000 `JSON.parse` of a 20 MB document, 4 × 4000 ERB renders; p. 9's live screen shows "elapsed: 14.9s"), the demo code (p. 17) has no warm-up phase — so the whole run, warm-up included, for every Ruby | The author's own figures (fair-claims source class 3), quoted as his, "on his machine"; the comparison includes YJIT and Ractors, but it is not ours to call fair: the lesson now says "time for the whole run, warm-up included – the slides do not say which edition" — **fixed in PR #56** |
| 10 | Community edition's GC stops all threads; Oracle's G1 cleans with several threads "grossteils neben dem Programm" (12, 14) | ⚠️ | GraalVM Native Image docs: Serial GC (default, both editions) is "non-parallel, stop and copy"; G1 only in Oracle GraalVM, Linux. G1 marks concurrently but evacuates in (parallel) pauses | "räumt mit mehreren Threads auf und markiert neben dem Programm" — **fixed in PR #56** |
| 10a | (14) "Der Unterschied zwischen den beiden Ausgaben ist vor allem die Speicherbereinigung" | ❓ | No measurement isolates the GC's share of the CE-vs-Oracle gap (the Native Image GC is fixed per build; G1 exists only in Oracle GraalVM, so it cannot be swapped on one edition). The editions differ in more than the GC (Oracle's compiler has more optimizations) | "Ein Unterschied … ist die Speicherbereinigung" (one difference, not "mostly") — **fixed in PR #56** |
| 11 | Live race in the browser: CRuby vs TruffleRuby (15, 17) | ⚠️ unfair | Guest CRuby runs `ruby` without `--yjit` (`RUBIES` in `html/truffleruby_kernel.rb`) while TruffleRuby has its JIT | try `--yjit` in the guest (aarch64 YJIT); if it works, race with it, else say "CRuby ohne YJIT" on the card — **fixed in PR #56** |
| 12 | TruffleRuby runs on Linux and macOS, Windows via WSL (18) | ✅/⚠️ | README lists Linux + macOS (AMD64, AArch64); no Windows. WSL is our inference (WSL is Linux), not stated upstream | "kein Windows; unter WSL läuft die Linux-Version" is fine as inference |
| 13 | rbenv/ruby-install/mise commands (18) | ✅ | ruby-build has truffleruby-40.1.1; GraalVM docs RubyManagers | — |
| 14 | Graal inlines blocks; ~~each and while compile to the same machine code~~ (8, 10) | ⚠️ | Gist: equal throughput within error (2.224k vs 2.237k i/s) — that shows equal speed, not equal machine code; no compilation dump is published. Inlining: Benoit's tweet ("compile of squares_each … with its inlining", row 8) | "same machine code" replaced by "after that the block version runs as fast as the while version" — **fixed in PR #56** |
| 15 | Deoptimisation; YJIT and ZJIT "arbeiten mit derselben Idee" (12) | ✅ | YJIT/ZJIT side exits to the interpreter on failed guards | — |
| 16 | TruffleRuby began 2013 as a research project at Oracle Labs (rubies 4) | ✅ (secondary) | Chris Seaton's PhD/announcements; Wikipedia | link a primary source |
| 17 | The page downloads about 65 MB the first time (0) | ✅ | MANIFEST boot_bytes 74 MB decoded, ~65 MB over the wire (HANDOVER §6z, measured) | — |
| 18 | It is the same file you would download for a Raspberry Pi (0) | ⚠️ | linux-aarch64 build: needs a 64-bit OS | add "mit 64-Bit-System" — **fixed in PR #56** |
| 19 | (new, 15/17) The browser race now runs CRuby, CRuby + YJIT, TruffleRuby | ✅ | YJIT works under unkernel: official arm64 build is `+YJIT`; fib(22) 40-50 ms → 3-4 ms. Race on letsruby.com, Chrome, 4 CPUs: compute CRuby 12.5 s, +YJIT 3.3 s, TruffleRuby 3.5 s (2.4 cores); demo CRuby 5.1 s, +YJIT 5.1 s, TruffleRuby 18.9 s. Local run: compute 11.8 / 3.5 / 4.1 s | lesson says "about even" in the browser, gives native numbers (20) |
| 19a | (16) "YJIT hilft hier kaum, denn ein grosser Teil der Arbeit steckt im C-Code des JSON-Parsers" | ⚠️ | Cause not measured when written. `tools/bench/demo_yjit.rb` runs the lesson's demo natively **without its progress loop** (the loop prints progress and sleeps 0.25 s until the threads are done, so natively it would only measure that sleep): start + require json/erb 62 ms, demo jobs 92 ms, JSON jobs only 83 ms, ERB jobs only 74 ms; with YJIT 69 / 98 / 93 / 80 ms — no gain. That split describes the jobs, not the race (which includes the loop and runs emulated), so the lesson does not quantify it; how much is the parser's C code is not measured either. What holds: YJIT does not speed up starting Ruby and loading json (`startup.rb`: 53 vs 55 ms, `demo_yjit.rb`: 62 vs 69 ms), and those are part of every race run | "YJIT hilft hier kaum: Die Demo ist klein, und den Start von Ruby und das Laden von json und erb, die zu jedem Lauf gehören, macht YJIT nicht schneller" — **fixed in PR #56** |
| 20 | (new, 18) Native, 4 threads × 20 × fib(32), ~~8-core~~ Xeon (4 cores / 8 threads): CRuby 16 s, +YJIT 3.0 s, ~~TruffleRuby CE 0.8 s, Oracle 0.4 s~~ | ⚠️ | `tools/bench/compute_threads.rb` (N=32 ROUNDS=20). First run (output not kept): YJIT 2.89/3.01, CE 0.78/0.82, Oracle 0.41/0.34, CRuby 16.15. Runs A and B below: CRuby 17.15/16.61, 16.22/16.79; YJIT 3.01/2.92, 2.97/2.93; CE 0.37/0.35, 0.41/0.81; Oracle 0.38/0.80, 0.34/0.37. TruffleRuby's total is 0.35–0.8 s in **both** editions (when the compiler finishes varies); the CE-vs-Oracle gap was one sample each. What is measured: wall time from starting the 4 threads to their end, warm-up included, interpreter startup not included (the clock starts inside the script) | "CRuby rund 16 Sekunden, CRuby mit YJIT 3,0, TruffleRuby 0,4 bis 0,8 – in beiden Ausgaben", with "gemessen vom Start der Threads bis zu ihrem Ende, Aufwärmen inklusive, ohne den Start von Ruby selbst" — **fixed in PR #56** |
| 21 | (cell 6) With one processor the JIT shares it with the program, warm-up is much slower (Benoit Daloze, tweet) | ✅ | each-vs-while cell until equal: 1 CPU 174 rounds / 33 s, 4 CPUs 74 rounds / 14 s (local dev server, Chrome). Status line now says so when there is only one processor. Isolation: the page reloads once with `?coi=1`; ~~retried per load~~ if that load is still not isolated (Safari), `sessionStorage.chunkyCoiTried` stays set and the tab does not try again (no reload on every visit); after an isolated load the marker is cleared, so a later load in the same tab tries again (`html/truffleruby_lab.js`, `isolate()`) | ledger wording corrected in PR #56 |
| 22 | (cell 10) "Auf seinem Rechner, mit Oracle GraalVM" | ✅ | gist header: `Oracle GraalVM Native [x86_64-linux]` | — |
| 23 | (rubies 4) "laut seinem Team auf yjit-bench das schnellste Ruby (gemessen 2022)" — which configuration | ⚠️ | The 2022 post lists "TruffleRuby JVM EE (JDK 11): truffleruby 22.0.0-dev-9bdb2dfc, like ruby 3.0.2, GraalVM EE JVM", AMD Ryzen 7 3700X, 4 January 2022 — Oracle's edition in JVM mode, not the Community Native build this site runs | add "mit GraalVM EE im JVM-Modus" in all five languages — **fixed in PR #56** |
| 24 | (14) On a slower device a race stops a Ruby after 16 s — or later, when the Rubies before it left time over — and compares by work per second | ✅ | `race(…, budget: 16)` in `html/truffleruby_kernel.rb`: 16 s per Ruby plus the time earlier Rubies left unused (so a later Ruby may run well over 16 s: after a 1 s Ruby, the next gets ~31 s); TERM then KILL; rate = share of the work done / seconds; where a Ruby was stopped and the jobs differ (JSON.parse / ERB), rates are compared per job kind | lesson says "nach 16 Sekunden (oder etwas später, wenn die davor schneller fertig waren)" |

## Raw output

Each block is the command as run (from the repository root; `$CE` =
`truffleruby-community-40.1.1-linux-amd64/bin/truffleruby`, `$ORACLE` =
`truffleruby-40.1.1-linux-amd64/bin/truffleruby`, both TruffleRuby 40.1.1
Native) and the script's output, unedited. `# load` lines are the 1-minute
load average just before the command (run B only; its runner, not in git,
waits until that is under 1.0 and no browser test is running; run A waited
only before its first command).

### Run B, 2026-12-08 (quiet box) — the numbers the lesson quotes

```
# 2026-12-08T23:01:25Z load: 0.66 0.94 1.36
# load 0.66
$ ruby tools/bench/startup.rb $CE $ORACLE
ruby 4.0.10 (2026-11-19 revision a704b7cd95) +PRISM [x86_64-linux]
ruby 4.0.10 (2026-11-19 revision a704b7cd95) +YJIT +PRISM [x86_64-linux]
truffleruby 40.1.1 (2026-12-04), like ruby 4.0.10, GraalVM CE Native [x86_64-linux]
truffleruby 40.1.1 (2026-12-04), like ruby 4.0.10, Oracle GraalVM Native [x86_64-linux]
hello  CRuby                            median   49 ms  peak RSS   15 MB
hello  CRuby +YJIT                      median   49 ms  peak RSS   15 MB
hello  TruffleRuby GraalVM CE           median   13 ms  peak RSS   56 MB
hello  TruffleRuby Oracle GraalVM Native median   17 ms  peak RSS   65 MB
json   CRuby                            median   53 ms  peak RSS   15 MB
json   CRuby +YJIT                      median   55 ms  peak RSS   16 MB
json   TruffleRuby GraalVM CE           median   78 ms  peak RSS  171 MB
json   TruffleRuby Oracle GraalVM Native median   86 ms  peak RSS  165 MB

# load 0.66
$ MODE=erb THREADS=1 ruby tools/bench/threads_json_erb.rb
ruby             erb  1 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb   247.6/s  cores busy 1.0

# load 0.96
$ MODE=erb THREADS=1 ruby --yjit tools/bench/threads_json_erb.rb
ruby +YJIT       erb  1 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb   338.1/s  cores busy 1.0

# load 0.88
$ MODE=erb THREADS=1 $CE tools/bench/threads_json_erb.rb
GraalVM CE       erb  1 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb   215.3/s  cores busy 1.0

# load 0.97
$ MODE=erb THREADS=1 $ORACLE tools/bench/threads_json_erb.rb
Oracle GraalVM Native erb  1 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb   293.6/s  cores busy 1.0

# load 0.98
$ MODE=erb THREADS=8 ruby tools/bench/threads_json_erb.rb
ruby             erb  8 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb   255.7/s  cores busy 1.0

# load 0.98
$ MODE=erb THREADS=8 ruby --yjit tools/bench/threads_json_erb.rb
ruby +YJIT       erb  8 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb   340.7/s  cores busy 1.0

# load 0.99
$ MODE=erb THREADS=8 $CE tools/bench/threads_json_erb.rb
GraalVM CE       erb  8 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb   526.5/s  cores busy 4.5

# load 0.90
$ MODE=erb THREADS=8 $ORACLE tools/bench/threads_json_erb.rb
Oracle GraalVM Native erb  8 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb  1020.8/s  cores busy 7.7

# load 0.89
$ MODE=json THREADS=8 ruby tools/bench/threads_json_erb.rb
ruby             json 8 thr, 5 s warm-up, 10 s measured: json   102.0/s  erb     0.0/s  cores busy 1.0

# load 0.97
$ MODE=json THREADS=8 ruby --yjit tools/bench/threads_json_erb.rb
ruby +YJIT       json 8 thr, 5 s warm-up, 10 s measured: json    91.7/s  erb     0.0/s  cores busy 1.0

# load 0.98
$ MODE=json THREADS=8 $CE tools/bench/threads_json_erb.rb
GraalVM CE       json 8 thr, 5 s warm-up, 10 s measured: json    36.0/s  erb     0.0/s  cores busy 3.0

# load 0.31
$ MODE=json THREADS=8 $ORACLE tools/bench/threads_json_erb.rb
Oracle GraalVM Native json 8 thr, 5 s warm-up, 10 s measured: json    35.5/s  erb     0.0/s  cores busy 6.1

# load 0.60
$ N=32 ROUNDS=20 ruby tools/bench/compute_threads.rb
ruby             fib(32) x 20 x 4 threads: total 16.22 s, last round 802 ms

# load 0.77
$ N=32 ROUNDS=20 ruby tools/bench/compute_threads.rb
ruby             fib(32) x 20 x 4 threads: total 16.79 s, last round 837 ms

# load 0.95
$ N=32 ROUNDS=20 ruby --yjit tools/bench/compute_threads.rb
ruby +YJIT       fib(32) x 20 x 4 threads: total 2.97 s, last round 229 ms

# load 0.96
$ N=32 ROUNDS=20 ruby --yjit tools/bench/compute_threads.rb
ruby +YJIT       fib(32) x 20 x 4 threads: total 2.93 s, last round 339 ms

# load 0.96
$ N=32 ROUNDS=20 $CE tools/bench/compute_threads.rb
GraalVM CE       fib(32) x 20 x 4 threads: total 0.41 s, last round 14 ms

# load 0.96
$ N=32 ROUNDS=20 $CE tools/bench/compute_threads.rb
GraalVM CE       fib(32) x 20 x 4 threads: total 0.81 s, last round 36 ms

# load 0.96
$ N=32 ROUNDS=20 $ORACLE tools/bench/compute_threads.rb
Oracle GraalVM Native fib(32) x 20 x 4 threads: total 0.34 s, last round 14 ms

# load 0.96
$ N=32 ROUNDS=20 $ORACLE tools/bench/compute_threads.rb
Oracle GraalVM Native fib(32) x 20 x 4 threads: total 0.37 s, last round 18 ms

# 2026-12-08T23:33:32Z load: 0.96 3.12 3.07
```

### Run A, 2026-12-08 (another agent's browser tests overlapped part of it; kept for the spread)

```
# 2026-12-08T22:43:01Z load: 0.56 1.31 1.62
$ ruby tools/bench/startup.rb $CE $ORACLE
ruby 4.0.10 (2026-11-19 revision a704b7cd95) +PRISM [x86_64-linux]
ruby 4.0.10 (2026-11-19 revision a704b7cd95) +YJIT +PRISM [x86_64-linux]
truffleruby 40.1.1 (2026-12-04), like ruby 4.0.10, GraalVM CE Native [x86_64-linux]
truffleruby 40.1.1 (2026-12-04), like ruby 4.0.10, Oracle GraalVM Native [x86_64-linux]
hello  CRuby                            median   49 ms  peak RSS   15 MB
hello  CRuby +YJIT                      median   50 ms  peak RSS   15 MB
hello  TruffleRuby GraalVM CE           median   13 ms  peak RSS   56 MB
hello  TruffleRuby Oracle GraalVM Native median   17 ms  peak RSS   65 MB
json   CRuby                            median   62 ms  peak RSS   15 MB
json   CRuby +YJIT                      median   53 ms  peak RSS   16 MB
json   TruffleRuby GraalVM CE           median   77 ms  peak RSS  166 MB
json   TruffleRuby Oracle GraalVM Native median   85 ms  peak RSS  166 MB

$ MODE=erb THREADS=1 ruby tools/bench/threads_json_erb.rb
ruby             erb  1 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb   254.6/s  cores busy 1.0

$ MODE=erb THREADS=1 ruby --yjit tools/bench/threads_json_erb.rb
ruby +YJIT       erb  1 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb   327.8/s  cores busy 1.0

$ MODE=erb THREADS=1 $CE tools/bench/threads_json_erb.rb
GraalVM CE       erb  1 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb   186.1/s  cores busy 1.0

$ MODE=erb THREADS=1 $ORACLE tools/bench/threads_json_erb.rb
Oracle GraalVM Native erb  1 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb   245.2/s  cores busy 1.0

$ MODE=erb THREADS=8 ruby tools/bench/threads_json_erb.rb
ruby             erb  8 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb   217.2/s  cores busy 1.0

$ MODE=erb THREADS=8 ruby --yjit tools/bench/threads_json_erb.rb
ruby +YJIT       erb  8 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb   276.9/s  cores busy 1.0

$ MODE=erb THREADS=8 $CE tools/bench/threads_json_erb.rb
GraalVM CE       erb  8 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb   503.1/s  cores busy 4.4

$ MODE=erb THREADS=8 $ORACLE tools/bench/threads_json_erb.rb
Oracle GraalVM Native erb  8 thr, 5 s warm-up, 10 s measured: json     0.0/s  erb  1010.6/s  cores busy 6.8

$ MODE=json THREADS=8 ruby tools/bench/threads_json_erb.rb
ruby             json 8 thr, 5 s warm-up, 10 s measured: json    88.5/s  erb     0.0/s  cores busy 1.0

$ MODE=json THREADS=8 ruby --yjit tools/bench/threads_json_erb.rb
ruby +YJIT       json 8 thr, 5 s warm-up, 10 s measured: json    93.7/s  erb     0.0/s  cores busy 1.0

$ MODE=json THREADS=8 $CE tools/bench/threads_json_erb.rb
GraalVM CE       json 8 thr, 5 s warm-up, 10 s measured: json    40.0/s  erb     0.0/s  cores busy 3.2

$ MODE=json THREADS=8 $ORACLE tools/bench/threads_json_erb.rb
Oracle GraalVM Native json 8 thr, 5 s warm-up, 10 s measured: json    35.5/s  erb     0.0/s  cores busy 6.5

$ N=32 ROUNDS=20 ruby tools/bench/compute_threads.rb
ruby             fib(32) x 20 x 4 threads: total 17.15 s, last round 1124 ms

$ N=32 ROUNDS=20 ruby tools/bench/compute_threads.rb
ruby             fib(32) x 20 x 4 threads: total 16.61 s, last round 993 ms

$ N=32 ROUNDS=20 ruby --yjit tools/bench/compute_threads.rb
ruby +YJIT       fib(32) x 20 x 4 threads: total 3.01 s, last round 338 ms

$ N=32 ROUNDS=20 ruby --yjit tools/bench/compute_threads.rb
ruby +YJIT       fib(32) x 20 x 4 threads: total 2.92 s, last round 338 ms

$ N=32 ROUNDS=20 $CE tools/bench/compute_threads.rb
GraalVM CE       fib(32) x 20 x 4 threads: total 0.37 s, last round 14 ms

$ N=32 ROUNDS=20 $CE tools/bench/compute_threads.rb
GraalVM CE       fib(32) x 20 x 4 threads: total 0.35 s, last round 19 ms

$ N=32 ROUNDS=20 $ORACLE tools/bench/compute_threads.rb
Oracle GraalVM Native fib(32) x 20 x 4 threads: total 0.38 s, last round 14 ms

$ N=32 ROUNDS=20 $ORACLE tools/bench/compute_threads.rb
Oracle GraalVM Native fib(32) x 20 x 4 threads: total 0.80 s, last round 36 ms

# 2026-12-08T22:46:59Z load: 3.67 2.81 2.17
```

### Demo split, 2026-12-08

```
# 2026-12-08T23:48:40Z load 0.17
$ ruby tools/bench/demo_yjit.rb
ruby 4.0.10 (2026-11-19 revision a704b7cd95) +PRISM [x86_64-linux]
  start                  median   62 ms
  demo (4 JSON + 4 ERB)  median   92 ms
  4 JSON only            median   83 ms
  4 ERB only             median   74 ms
ruby 4.0.10 (2026-11-19 revision a704b7cd95) +YJIT +PRISM [x86_64-linux]
  start                  median   69 ms
  demo (4 JSON + 4 ERB)  median   98 ms
  4 JSON only            median   93 ms
  4 ERB only             median   80 ms
```

### First run, 2026-12-08 (superseded)

Kept for history. The labels in the first column were added by hand (the
script then printed only `RUBY_ENGINE`), the command line was summarised,
and the `compute_threads.rb` output was not kept — the reason for runs A
and B above.

```
$ ruby tools/bench/startup.rb .../truffleruby-community-40.1.1-linux-amd64/bin/truffleruby
hello  CRuby        median   50 ms  peak RSS ~14 MB
hello  TruffleRuby  median   12 ms  peak RSS ~50 MB
json   CRuby        median   53 ms  peak RSS ~15 MB
json   TruffleRuby  median   76 ms  peak RSS ~165 MB

$ MODE=erb THREADS=n ruby [--yjit] tools/bench/threads_json_erb.rb
ruby              erb  1 thr: erb 242.8/s  cores busy 1.0
ruby              erb  8 thr: erb 259.7/s  cores busy 1.0
ruby --yjit       erb  1 thr: erb 346.2/s  cores busy 1.0
ruby --yjit       erb  8 thr: erb 342.0/s  cores busy 1.0
TR 40.1.1 CE      erb  1 thr: erb 215.5/s  cores busy 1.0
TR 40.1.1 CE      erb  8 thr: erb 546.5/s  cores busy 4.6
TR 40.1.1 Oracle  erb  1 thr: erb 295.4/s  cores busy 1.0
TR 40.1.1 Oracle  erb  8 thr: erb 1036.3/s cores busy 7.7
ruby              json 8 thr: json 92.0/s  cores busy 1.0
ruby --yjit       json 8 thr: json 100.3/s cores busy 1.0
TR 40.1.1 CE      json 8 thr: json 36.8/s  cores busy 2.9
```

Versions: ruby 4.0.10 (2026-11-19 a704b7cd95) +PRISM [x86_64-linux];
truffleruby 40.1.1 (2026-12-04) GraalVM CE Native / Oracle GraalVM Native.
One run each; differences under ~10 % are noise.
