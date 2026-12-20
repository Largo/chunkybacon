# Fact ledger: lesson `html`

Checked 2026-12-20, while reworking the lesson. Only the claims that
rework touched are listed; the lesson has not had a full `fact-check`
pass. Rules: `.claude/skills/fair-claims`.

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, en) | Verdict | Source / measurement | Fix |
|---|------------------|---------|----------------------|-----|
| 1 | Nokogiri has been downloaded more than 1.3 billion times from rubygems.org (December 2026) (0) | ✅ | rubygems.org/api/v1/gems/nokogiri.json, read 2026-12-20: `downloads` 1,326,322,224 | was "almost every Ruby program that reads HTML or XML uses it" (unbelegt) |
| 2 | On a computer Nokogiri is largely C and brings libxml2 and gumbo (2) | ✅ | nokogiri.org (native gems vendor libxml2, libxslt; gumbo is part of Nokogiri since 1.12 for HTML5) | — |
| 3 | The page installs only gems written in Ruby, so it gets nokogiri-pure, Nokogiri's C parts rewritten in Ruby; it is slower and its tests compare its results with real Nokogiri's (2) | ✅ | HANDOVER §4 (native gems refused, nokogiri-pure stand-in, loads in about 2.3 s in Chrome); HANDOVER §10 Related repositories (nokogiri-pure: "differential tests against native Nokogiri"); measured on CRuby 3.3.6, 2026-12-20, 50 parses of a 200-link page plus `css("a")`: native nokogiri 1.19.7 0.024 s, nokogiri-pure 1.19.4 (html/gems/cache) 0.148 s, about 6 times slower | was "gives the same results" |
| 4 | The first install can take a few seconds (2) | ✅ | HANDOVER §4: Nokogiri loads in about 2.3 s in Chrome (4 MB of Ruby compiled) | — |
| 5 | `doc.css("li")` finds three; changing nodes changes the tree, `to_html` shows the new attribute, the string `html` stays as it was (4, 10) | ✅ | check_harness runs the demo cells with nokogiri-pure from the gem cache; Nokogiri parses a copy of the string | — |
