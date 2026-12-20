# Fact ledger: lesson `knobeln`

Checked 2026-12-18, while reworking the lesson. Only the claims that
rework touched are listed; the lesson has not had a full `fact-check`
pass. Rules: `.claude/skills/fair-claims`.

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, en) | Verdict | Source / measurement | Fix |
|---|------------------|---------|----------------------|-----|
| 1 | Computers have checked every number up to more than a hundred billion billion (10^20) for Collatz (6) | ✅ | D. Barina, "Improved verification limit for the convergence of the Collatz conjecture", The Journal of Supercomputing 81 (2025), article 810, doi 10.1007/s11227-025-07337-0: all numbers below 2^71 ≈ 2.36 · 10^21 (first read via the Wikipedia summary on 2026-12-18; the paper is open access under CC BY 4.0, https://doi.org/10.1007/s11227-025-07337-0 - its abstract, read on the publisher's page on 2026-12-20, states the limit 2^71). The earlier text, "far beyond a billion billion", was not wrong but vague | "more than a hundred billion billion" (de "hundert Trillionen", fr "cent trillions", it "cento trilioni", ja "1垓") - an under-statement that stays true |
| 2 | 27 takes 111 steps and climbs to 9232 (8) | ✅ | Cell 7 run with Ruby 3.3.6; the same numbers in the Wikipedia article | — |
| 3 | 91 = 7 · 13; testing divisors up to 9 is enough because 10 · 10 > 91 (4) | ✅ | Arithmetic; `Math.sqrt(91)` is 9.54 | — |
| 4 | Three perfect numbers up to 500; the fourth, 8128, was known in ancient Greece (task) | ✅ | `(1..10_000)` searched with the lesson's solution gives 6, 28, 496, 8128; Nicomachus of Gerasa (Introduction to Arithmetic, c. 100 CE) lists all four - standard history, not checked against a primary edition | the old text "There are only three" read as if there were only three perfect numbers |
| 5 | Goldbach's conjecture dates from 1742 (bonus) | ✅ | Goldbach's letter to Euler of 7 June 1742 (standard history; not re-read) | — |
