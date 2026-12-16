# Fact ledger: lesson `unicode`

Checked 2026-12-16, when the lesson's prose was reworked. Only the claims
that rework touched or re-read are listed; the lesson has not had a full
`fact-check` pass. Rules: `.claude/skills/fair-claims`.

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, en) | Verdict | Source / measurement | Fix |
|---|------------------|---------|----------------------|-----|
| 1 | The Unicode table "lists about 150 000 characters" (4, before the rework) | ⚠️ | unicode.org/versions/Unicode16.0.0/: "for a total of 154,998 characters"; unicode.org/versions/Unicode17.0.0/: "for a total of 159,801 characters" (both pages read 2026-12-16) | "more than 150,000 characters": true for 16.0 and 17.0, and names no version the page's Ruby might not have |
| 2 | Bytes in UTF-8: A to Z one, `ü` two, a kana three, the fox four (2) | ✅ | The lesson's own cells 1 and 3, run with Ruby 3.3.6 (`test/check_harness.rb`) and in the page: `bacon` 5 bytes, `Grüezi` 7, `ルビー` 9, `🦊` 4. The earlier "an emoji four" is now "the fox four": not every emoji is one four-byte code point | reworded |
| 3 | `A` is 65, `ü` 252, the fox 129418 = `1F98A` (6) | ✅ | Cell 5; `"🦊".ord.to_s(16)` gives `"1f98a"` (Ruby 3.3.6) | — |
| 4 | The flag is two code points, the family five (three people, two joiners) (8) | ✅ | Cell 7: lengths 2 and 5, one grapheme cluster each | — |
| 5 | `ß` upcases to `SS`, the word grows from 6 to 7 (12) | ✅ | Cell 11 | — |
| 6 | Unless told otherwise `unicode_normalize` composes; `:nfd` decomposes; `Zürich` then has 7 code points (14, 16) | ✅ | docs.ruby-lang.org/en/4.0/String.html#method-i-unicode_normalize (default form `:nfc`); cell 15 | — |
| 7 | "Text from a Mac's file names … can come either way" (12, before the rework) | ❓ | No source was at hand | the Mac is no longer named: "text that comes from outside may arrive in either form" |
