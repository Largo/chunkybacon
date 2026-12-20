# Fact ledger: lesson `sortierverfahren`

Checked 2026-12-18, while reviewing the lesson's rework. Only the numbers
the lesson prints in prose are listed; the lesson has not had a full
`fact-check` pass. Rules: `.claude/skills/fair-claims`.

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, en) | Verdict | Source / measurement | Fix |
|---|------------------|---------|----------------------|-----|
| 1 | Selection sort: 15 comparisons for 6 cards; 28, 120, 496 for 8, 16, 32; n · (n - 1) / 2, about 500 billion for a million (4, 10) | ✅ | Cells 3 and 9 run with Ruby 3.3.6; 10^6 · (10^6 - 1) / 2 = 499,999,500,000 | — |
| 2 | Bubble sort: the fourth pass of `[5, 2, 8, 1, 9, 3]` swaps nothing (6) | ✅ | Cell 5 run with Ruby 3.3.6: four lines, the last two equal | — |
| 3 | Merge sort of 8 cards: fewer than 8 · 3 = 24 comparisons; about 20 million for a million cards (14) | ✅ | `merge_piles` with a counter: 17 for cell 13's list; 10^6 · log2(10^6) ≈ 19.9 million is the upper bound | — |
| 4 | Ruby's `sort` with a block: on average about 16, 46 and 125 comparisons for 8, 16 and 32 shuffled cards (16) | ✅ | Ruby 3.3.6 (x86_64-linux, CRuby, no YJIT), 2000 shuffles each: `[8,16,32].each { \|n\| t = 0; 2000.times { c = 0; (1..n).to_a.shuffle.sort { \|a, b\| c += 1; a <=> b }; t += c }; p [n, t / 2000.0] }` gave 15.7, 45.8, 121.5. In the page itself (Ruby 4.0.0, wasm32-wasi, Chromium headless, 2026-12-18), the same loop with 500 shuffles each gave 15.8, 46.4, 124.9. The lesson gives the page's numbers, since that is where the learner runs cell 15, and says "about" and "a few more or fewer with each shuffle" | was "about 15, 45 and 120" (every value rounded down) |
| 5 | Ruby's `sort` is written in C (16) | ✅ | `Array#sort` is `rb_ary_sort` in CRuby's array.c; it calls `ruby_qsort` (util.c), which on some platforms hands the work to the C library's `qsort_r`. So the counts in row 4 can differ between platforms, the browser's wasm build included | the earlier "runs much faster" was dropped in the rework: not measured |
