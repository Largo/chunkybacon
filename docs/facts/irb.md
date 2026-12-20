# Fact ledger: lesson `irb`

Checked 2026-12-20, while reworking the lesson. Only the claims that
rework touched are listed; the lesson has not had a full `fact-check`
pass. Rules: `.claude/skills/fair-claims`.

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, en) | Verdict | Source / measurement | Fix |
|---|------------------|---------|----------------------|-----|
| 1 | Ruby comes with IRB, short for "Interactive Ruby" (0) | ✅ | IRB README at v1.16.0 ("IRB stands for "interactive Ruby""); Ruby 4.0.0 NEWS.md: irb 1.16.0 is among the bundled gems "promoted from default gems" - bundled gems are installed with Ruby | was "Every computer with Ruby already ships with IRB" and "Interactive RuBy" |
| 2 | The terminal transcript: prompt `irb(main):001>`, `=> 2` (0) | ✅ | `irb` 1.13.1 (Ruby 3.3.6) run here; the IRB guide (ruby.github.io/irb) shows the same prompt | was `irb(main):001:0>`; the page's widget (html/main.rb `irb_prompt`) now shows the same |
| 3 | `_` holds the last answer (2) | ✅ | IRB guide: "Defines variable _, which contains the most recent evaluation"; `6 * 7`, `_ + 1` gives 43 in irb 1.13.1 and in the page's widget | — |
| 4 | Multi-line input: the prompt ends in `*` and waits (2) | ✅ | irb 1.13.1: `irb(main):004*`; IRB guide example; the page's widget: `irb(main):003*` | — |
| 5 | `help`, `ls`, `show_doc` are IRB commands; Tab steps through completion suggestions (2, offweb) | ✅ | IRB guide, "Commands" (help, ls "Show methods, constants, and variables", show_doc "Look up documentation with RI") and "Automatic Completion" ("cycle through the completion suggestions, use the tab key"); `ls "bacon"` run in irb 1.13.1 lists `String#methods:` first | "Tab accepts a suggestion" became "steps through the suggestions" |
