# Fact ledger: lesson `truffleruby` (and TruffleRuby in `rubies`)

Checked 2026-12-08 against TruffleRuby 40.1.1 (CHANGELOG/README at
github.com/truffleruby/truffleruby), CRuby 4.0.10. Measurements on the
Hetzner box: Intel Xeon E3-1275 v5 @ 3.60 GHz, 8 threads, Debian 13.
Rules: `.claude/skills/fair-claims`. Process: `.claude/skills/fact-check`.

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, de) | Verdict | Source / measurement | Fix |
|---|------------------|---------|----------------------|-----|
| 1 | TruffleRuby parallelises thread-safe C extensions "seit TruffleRuby 40" (12) | ❌ | Slides p. 26: what is new in 40 is the faster Java⇔C calls (LibFFI in 34 → Java FFM API in 40). CHANGELOG 25.0.0: "Run C extensions marked as `rb_ext_ractor_safe()` or `rb_ext_thread_safe()` in parallel (#2136)" — released 2025-09-16 | "seit TruffleRuby 25" — **fixed in PR #56** |
| 2 | "TruffleRuby 40 ist kompatibel zu Ruby 4.0" (rubies 4) | ⚠️ | README: version AB.C.D "aims to be compatible with CRuby A.B"; "not 100% compatible with MRI 4.0 yet"; ~98 % of ruby/spec | "zielt auf Ruby 4.0 (besteht rund 98 % der ruby/spec)" — **fixed in PR #56** |
| 3 | "in vielen Benchmarks das schnellste Ruby überhaupt" (rubies 4) | ⚠️ | Vendor claim: README links eregon.me 2022 yjit-bench post; YJIT has improved since | "laut seinem Team auf yjit-bench das schnellste Ruby (Messung von 2022)" + link — **fixed in PR #56** |
| 4 | "für ein kurzes Skript startet CRuby schneller und braucht weniger Speicher" (18) | ⚠️ | README: Native startup "as fast as MRI startup". `tools/bench/startup.rb`: `-e 'puts 1'` CRuby 50 ms / 14 MB, TruffleRuby 12 ms / 50 MB; with `require "json"` + parse: CRuby 53 ms / 15 MB, TruffleRuby 76 ms / 165 MB | Memory: true. Startup: depends — empty script starts faster on TruffleRuby Native; once code has to be loaded, CRuby is faster — **fixed in PR #56** |
| 5 | ERB, 8 threads, 8 cores: CRuby 256 p/s, TruffleRuby Community 529, Oracle 1038, "viermal CRuby, schon mit einem Thread etwa 20 % schneller" (14) | ❌ unfair | CRuby ran **without YJIT**. Re-run (`tools/bench/threads_json_erb.rb`, MODE=erb, 5 s warm-up, 10 s steady): see raw output. With YJIT: CRuby 342 (8 thr) / 346 (1 thr); Community 547 / 216; Oracle 1036 / 295 | "about 3× CRuby with YJIT at 8 threads; with one thread CRuby+YJIT is ahead (346 vs 295)" — **fixed in PR #56** |
| 6 | JSON.parse ran in parallel but stayed slower than CRuby (14) | ✅ | Re-run 8 threads: CRuby 92/s (YJIT 100/s), TruffleRuby Community 37/s at 2.9 cores busy | keep; numbers were 51 vs 101 earlier, today 37 vs 100 — give no figure or the range |
| 7 | Benoit: "~15- bis 40-mal langsamer als direkt auf einem Laptop" (8) | ⚠️ | Tweets x.com/eregontp/status/2130056769732821443 and follow-up: "~16x slower in the browser than natively", "Actually >40x slower … but it's hard to compare because we should compare peak to be fair". Not "Laptop" — "natively/locally" | "nach seiner Schätzung rund 16-mal, beim Aufwärmen über 40-mal langsamer als nativ – genau vergleichen lässt sich nur die Spitzenleistung" — **fixed in PR #56** |
| 8 | Gist: warm in < 1 s locally, compile of squares_each ~44 ms, 2224 vs 2237 i/s for n = 1 000 000 (10) | ⚠️ | Gist 3793b847844743abcf52cfdb90507590: 2.224k vs 2.237k i/s ✅; "<1 s", "44 ms" from his tweet ✅. Measured on **Oracle GraalVM Native**, the page runs Community; "Laptop" not stated | say "auf seinem Rechner, mit Oracle GraalVM" — **fixed in PR #56** |
| 9 | Helvetic Ruby 2026, talk "Running Native Extensions and Ruby Code in Parallel Threads", 4 × JSON.parse + 4 × ERB (12, 16) | ✅ | Slides (already linked in the lesson): https://eregon.me/blog/assets/research/running-native-extensions-and-ruby-code-in-parallel-threads-helvetic-ruby.pdf — title (p. 1), demo code `JOBS = [JSON.parse] * 4 + [ERB.render] * 4` (p. 17), "4 threads × 1000 JSON.parse of a 20 MB document, 4 threads × 4000 ERB renders of a 5000-row HTML report" (p. 9) | — |
| 9a | "hielten 6,5 Prozessorkerne beschäftigt", "TruffleRuby auf Oracle GraalVM" (12, 16) | ❓ | Not in the published slides (no core count, no edition named). Only source: Andi's photo during the live demo | replace with the slides' own result (9b), or keep only with "im Vortrag live gezeigt" and no edition — **fixed in PR #56** |
| 9b | (not in the lesson yet) Demo results, p. 15, "lower is better": CRuby 4.0 20 s, +YJIT 15 s, +Ractors 12 s, TruffleRuby 40 6 s | ✅ | Slides p. 15 | fair (compares against YJIT and Ractors) — the better figure to quote |
| 10 | Community edition's GC stops all threads; Oracle's G1 cleans with several threads "grossteils neben dem Programm" (12, 14) | ⚠️ | GraalVM Native Image docs: Serial GC (default, both editions) is "non-parallel, stop and copy"; G1 only in Oracle GraalVM, Linux. G1 marks concurrently but evacuates in (parallel) pauses | "räumt mit mehreren Threads auf und markiert neben dem Programm" — **fixed in PR #56** |
| 11 | Live race in the browser: CRuby vs TruffleRuby (15, 17) | ⚠️ unfair | Guest CRuby runs `ruby` without `--yjit` (`RUBIES` in `html/truffleruby_kernel.rb`) while TruffleRuby has its JIT | try `--yjit` in the guest (aarch64 YJIT); if it works, race with it, else say "CRuby ohne YJIT" on the card — **fixed in PR #56** |
| 12 | TruffleRuby runs on Linux and macOS, Windows via WSL (18) | ✅/⚠️ | README lists Linux + macOS (AMD64, AArch64); no Windows. WSL is our inference (WSL is Linux), not stated upstream | "kein Windows; unter WSL läuft die Linux-Version" is fine as inference |
| 13 | rbenv/ruby-install/mise commands (18) | ✅ | ruby-build has truffleruby-40.1.1; GraalVM docs RubyManagers | — |
| 14 | Graal inlines blocks; each and while compile to the same code (8, 10) | ✅ | Gist (equal within error) | — |
| 15 | Deoptimisation; YJIT and ZJIT "arbeiten mit derselben Idee" (12) | ✅ | YJIT/ZJIT side exits to the interpreter on failed guards | — |
| 16 | TruffleRuby began 2013 as a research project at Oracle Labs (rubies 4) | ✅ (secondary) | Chris Seaton's PhD/announcements; Wikipedia | link a primary source |
| 17 | The page downloads about 65 MB the first time (0) | ✅ | MANIFEST boot_bytes 74 MB decoded, ~65 MB over the wire (HANDOVER §6z, measured) | — |
| 18 | It is the same file you would download for a Raspberry Pi (0) | ⚠️ | linux-aarch64 build: needs a 64-bit OS | add "mit 64-Bit-System" — **fixed in PR #56** |
| 19 | (new, 15/17) The browser race now runs CRuby, CRuby + YJIT, TruffleRuby | ✅ | YJIT works under unkernel: official arm64 build is `+YJIT`; fib(22) 40-50 ms → 3-4 ms. Race on letsruby.com, Chrome, 4 CPUs: compute CRuby 12.5 s, +YJIT 3.3 s, TruffleRuby 3.5 s (2.4 cores); demo CRuby 5.1 s, +YJIT 5.1 s, TruffleRuby 18.9 s. Local run: compute 11.8 / 3.5 / 4.1 s | lesson says "about even" in the browser, gives native numbers (20) |
| 20 | (new, 18) Native, 4 threads × 20 × fib(32), 8-core Xeon: CRuby 16 s, +YJIT 3.0 s, TruffleRuby CE 0.8 s, Oracle 0.4 s | ✅ | `tools/bench/compute_threads.rb` (N=32 ROUNDS=20), two runs each: YJIT 2.89/3.01, CE 0.78/0.82, Oracle 0.41/0.34, CRuby 16.15 | — |
| 21 | (cell 6) With one processor the JIT shares it with the program, warm-up is much slower (Benoit Daloze, tweet) | ✅ | each-vs-while cell until equal: 1 CPU 174 rounds / 33 s, 4 CPUs 74 rounds / 14 s (local dev server, Chrome). Status line now says so when there is only one processor; isolation retried per load | — |
| 22 | (cell 10) "Auf seinem Rechner, mit Oracle GraalVM" | ✅ | gist header: `Oracle GraalVM Native [x86_64-linux]` | — |

## Raw output, 2026-12-08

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
