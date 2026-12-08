# Fact ledger: lesson `spinel` (section "Fluxpinel", cells 11-13)

Checked 2026-12-08. Sources: HASUMI Hitoshi's series "ダイナミックSpinel"
on hasumikin.com, parts 1 and 2 (both 2026-10-24); Spinel's
`docs/limitations.md` at the commit the page runs (9d197f2, 2026-10-06,
`tools/spinel.json`); the Fluxpinel repository. Own checks with a native
Spinel built from 9d197f2 on the Hetzner box (Debian 13).
Rules: `.claude/skills/fair-claims` (branch of chunkybacon-cr).

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, en) | Verdict | Source / measurement |
|---|------------------|---------|----------------------|
| 1 | Spinel refuses `method_missing` and `define_method` with a computed name while compiling (4, before this change) | ❌ | limitations.md L37-38: `method_missing` "not dispatched (defining it warns at compile time)"; `define_method` "only literal names work". Native 9d197f2: a class with `method_missing` compiles with that warning, the call raises `NoMethodError`; `define_method(name)` with a computed name compiles silently, the call raises `NoMethodError`. Both taken out of cell 4's "refused" list; the accurate behaviour is stated in cell 11 |
| 2 | Spinel never calls `method_missing`; it warns while compiling and the call raises `NoMethodError` (11) | ✅ | limitations.md L37 + native check (above); part 1 says the same |
| 3 | `define_method` works only with a name written into the program (11) | ✅ | limitations.md L38, L1449 |
| 4 | Fluxpinel: own Ruby interpreter walking Prism's AST, built into the same program Spinel compiled; values, GC and exceptions are Spinel's runtime's; values cross without copying (11) | ✅ | Part 1, sections "Flux Spinel" and "アーキテクチャ" |
| 5 | Since 7 December 2026 Fluxpinel is the directory `fluxpinel/` in matz/spinel; the page's Spinel is older (11) | ✅ | Fluxpinel README (repo now read-only); merge commit ee30d1d827bf "Merge PR #14101: Add Fluxpinel as the directory fluxpinel/", dated 2026-12-07; the page pins 9d197f2 of 2026-10-06 |
| 6 | logq: Spinel compiles `app.rb` (reading, filtering, counting, sorting); queries and `dsl.rb` are plain Ruby read at each start; changing them needs no build (11) | ✅ | Part 2, "ファイル構成" table; examples/logq/README.md |
| 7 | The query snippet (`report "slow 5xx" ...`, `report "POST by path" ...`) (11) | ✅ | Part 2, queries/errors.rb (first two reports, verbatim) |
| 8 | `where_status`, `count_by_path` defined nowhere; `method_missing` reads the name, `define_method` creates the method on first call, `send` calls it, `instance_eval` runs the report's block; Fluxpinel runs it, not Spinel (11) | ✅ | Part 2, dsl.rb and the list below it |
| 9 | Spinel compiles `instance_eval` with a block (11, and the runnable cell 12) | ✅ | limitations.md L36 ("Block forms -- `instance_eval { }` -- DO work"); cell 12 compiled and ran in the page (Spinel 9d197f2 in Chromium) and natively, output equal to CRuby 4.0 |
| 10 | Fluxpinel's interpreter is probably tens of times slower than CRuby — author's estimate (13) | ✅ (estimate, labelled) | Part 1, "まだできないこと": "たぶん数十倍遅い" |
| 11 | The query calls the compiled code three times; the million-line loops run in compiled code; the Range is passed as a value and the compiled loop checks `cond === v` (13) | ✅ | Part 2, "Fluxpinelの効かせ方" |
| 12 | A block per line enters the interpreter once per line (13) | ✅ | Part 2, per_row_block.rb / `Logq.where_block` |
| 13 | Table: 1,000,000 lines, median of 7, one core pinned, CRuby 4.0.9 with/without YJIT/ZJIT; reading 1.56/1.50/1.53/0.56 s; errors.rb 2.21/2.02/2.07/0.79 s; per_row_block.rb 2.43/2.26/2.35/2.14 s; same app.rb/dsl.rb/queries on CRuby give the same output (13) | ✅ (author's measurement, labelled; not reproduced here) | Part 2, "結果". Fair per the skill: both JITs measured, same machine and run, wall time of the whole run named, the case where CRuby keeps up (per-row block) shown in the same table |
| 14 | About 2.8x CRuby's interpreter, about 2.6x CRuby with YJIT or ZJIT; per-row block hardly differs from CRuby (13) | ✅ | Part 2 states both ratios (2.21/0.79 = 2.8; 2.02/0.79 = 2.6, 2.07/0.79 = 2.6) and "全体の時間はCRubyとほとんど変わりません" |
| 15 | Conclusion: not "dynamic or fast" but where the line goes (13) | ✅ | Part 2, "つぎはいよいよRails" |

Not taken into the lesson: `send` with a computed name. limitations.md
L91-102 says it dispatches over the class's methods, but a variant of cell
12 with `def where(field, cond) = send("where_#{field}", cond)` failed in
Spinel 9d197f2's C compile ("incompatible types when assigning to type
'sp_Query *' from type 'sp_RbVal'"), so the cell writes the methods out.
