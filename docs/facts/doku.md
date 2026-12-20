# Fact ledger: lesson `doku`

Checked 2026-12-20, while reworking the lesson. Only the claims that
rework touched are listed; the lesson has not had a full `fact-check`
pass. Rules: `.claude/skills/fair-claims`.

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, en) | Verdict | Source / measurement | Fix |
|---|------------------|---------|----------------------|-----|
| 1 | A string has about 200 methods "here on the page" (2) | ✅ | Cell 1 run on the page (Ruby 4.0 wasm, 2026-12-20): 210. Plain Ruby 3.3.6 says 181, which is why the text says "here on the page" | — |
| 2 | The `String#center` entry, shortened (4) | ✅ | docs.ruby-lang.org/en/4.0/String.html#method-i-center, read 2026-12-20: signature, first sentence, both examples and the last sentence are quoted verbatim | the long middle sentence left out ("shortened") |
| 3 | `upcase!(mapping) → self or nil`, "Returns self if any changes are made, nil otherwise." (6) | ✅ | docs.ruby-lang.org/en/4.0/String.html#method-i-upcase-21, read 2026-12-20 | — |
| 4 | ja: Rurima's `center(width, padding = ' ') -> String` and `upcase!(*options) -> self \| nil` (4, 6) | ✅ | docs.ruby-lang.org/ja/latest/method/String/i/center.html and .../upcase=21.html, read 2026-12-20 | — |
| 5 | Owners: map → Array, tally → Enumerable, between? → Comparable, puts → Kernel (9, 10) | ✅ | Cell 9 run on the page and in Ruby 3.3.6; the 4.0 Array page has no `tally` and no `each_slice` | demo used `each_slice`, the task's answer; now `tally` |
| 6 | `each_slice(n) → enumerator` without a block; `Integer#digits` (task, hint) | ✅ | docs.ruby-lang.org/en/4.0/Enumerable.html#method-i-each_slice and Integer.html#method-i-digits, read 2026-12-20 | — |
| 7 | `ri` shows nothing where the docs were not installed (10, offweb) | ✅ | `ri String#center` with Ruby 3.3.6 here: "Nothing known about String"; `show_doc Integer#digits` in irb: "Nothing known about Integer#digits" | — |
| 8 | "Nobody knows every method by heart – not even Matz" (0) | ❓ | no source | removed |
