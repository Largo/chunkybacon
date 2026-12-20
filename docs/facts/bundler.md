# Fact ledger: lesson `bundler`

Checked 2026-12-20, while reworking the lesson. Only the claims that
rework touched are listed; the lesson has not had a full `fact-check`
pass. Rules: `.claude/skills/fair-claims`.

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, en) | Verdict | Source / measurement | Fix |
|---|------------------|---------|----------------------|-----|
| 1 | Bundler has been part of Ruby since 2.6 (0) | ✅ | Ruby 2.6.0 NEWS: bundler added as a default gem | — |
| 2 | Bundler cannot run on this page: the page's RubyGems is only part of it (0) | ✅ | HANDOVER §4 "Lessons on gems that cannot run here" (stripped RubyGems, no `Gem::VERSION`); `require "rubygems/requirement"` works (harness runs cells 3-11) | — |
| 3 | `Bundler::Dsl` reads the Gemfile with `instance_eval`; `source`, `gem`, `group` are its methods (2) | ✅ | bundler-4.0.18 `lib/bundler/dsl.rb`: line 49 `instance_eval(contents, current_gemfile, 1)`, `def gem(name, *args)`, `def source`, `def group` | dropped the list of other DSL methods |
| 4 | `"1.10" > "1.9"` is false, `max` picks 3.2.7 over 3.10.0, `Gem::Version` compares number by number (3, 4) | ✅ | demo run with Ruby 3.3.6 / RubyGems 3.5.22: `false`, `true`, `"3.2.7"`, `"3.10.0"` | — |
| 5 | `~> 3.1` = 3.1 up to below 4.0, `~> 3.1.0` = 3.1.x only (6) | ✅ | cell 5's output: `~> 3.1` → 3.1.8 3.2.7; `~> 3.1.0` → 3.1.8; Gem::Requirement docs | — |
| 6 | The lock file shown is what Bundler 4.0.18 wrote for the Gemfile above in December 2026, without CHECKSUMS; three gems became nine, Sinatra brought six (6, 7, 8) | ✅ | `bundle lock` with Bundler 4.0.18 on 2026-12-20 for the cell's Gemfile; the file minus its CHECKSUMS section is byte-identical to the cell's heredoc (tilt is now 2.10.0, was 2.9.0; minitest and the `:test` group left out with the shorter Gemfile) | lock regenerated |
| 7 | Bundler resolves with the PubGrub algorithm (10) | ✅ | bundler-4.0.18 `lib/bundler/resolver.rb` header: "implements the interface needed by PubGrub" | — |
| 8 | Without `bundle exec`, `require "rack"` loads the newest installed rack, which may not be the locked one (10, offweb) | ✅ | RubyGems `Kernel#require` activates the highest installed version of a gem not yet activated; `bundle exec` docs (bundler.io/man/bundle-exec.1.html) | was "maybe 3.2, not the locked 3.1.24" |
