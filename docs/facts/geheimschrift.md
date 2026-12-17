# Fact ledger: lesson `geheimschrift`

Checked 2026-12-16, in a review of the reworked lesson. Only the claims
that review looked at are listed; the lesson has not had a full
`fact-check` pass. Rules: `.claude/skills/fair-claims`.

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, en) | Verdict | Source / measurement | Fix |
|---|------------------|---------|----------------------|-----|
| 1 | "The lock in your browser's address bar relies on keys far too long to try one after another" (12) | ❓ | Not every browser shows a lock: the Chromium blog has a post "An Update on the Lock Icon" (2 May 2023, blog.chromium.org/2023/05/an-update-on-lock-icon.html); on 2026-12-16 only its title and date could be fetched, not its text, and Chrome's help page (support.google.com/chrome/answer/95617) names the state "Default (Secure)" without calling the symbol a lock. So the sentence rested on an icon we cannot vouch for | the icon is no longer named: "The encryption behind every https address relies on keys far too long to try one after another" (all five languages) |
| 2 | `bacon` shifted by 3 is `edfrq`; `z` + 3 is `}`; 25 + 3 = 28, remainder 2 = `c` (4, 6) | ✅ | Cells 3 and 5, run with Ruby 3.3.6 (`test/check_harness.rb`); `("z".ord + 3).chr` gives `"}"` | — |
| 3 | Key 2 turns `eqfg ku hwp` into "code is fun"; ROT13 twice gives the text back (10, 12) | ✅ | Cells 9 and 11 | — |
| 4 | Julius Caesar "is said to have" shifted every letter by three (0) | ❓ | Not checked against a source (Suetonius is the usual one); the text already hedges with "is said to" | left as it is |
