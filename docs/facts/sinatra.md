# Fact ledger: lesson `sinatra`

Checked 2026-12-20, while reworking the lesson. Only the claims that
rework touched are listed; the lesson has not had a full `fact-check`
pass. Rules: `.claude/skills/fair-claims`.

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, en) | Verdict | Source / measurement | Fix |
|---|------------------|---------|----------------------|-----|
| 1 | A path no route matches gets status 404 and Sinatra's own "not found" page (2) | ✅ | ran cell 1 in the page (Chromium, 2026-12-20) and test/browser_test.mjs ("sinatra 404 in widget") | — |
| 2 | `:name` in a route is a placeholder, its value lands in `params[:name]` (2) | ✅ | sinatra 4.2.1 README ("Routes"), run in the page | — |
| 3 | On a computer: `gem install sinatra rackup puma`; with `Diner.run!` as the last line, `ruby diner.rb` serves the app at `localhost:4567` (2) | ✅ | sinatra 4.2.1 README (install line, port 4567), `lib/sinatra/base.rb`: `run!` needs `Rackup::Handler`, picks puma first, port 4567 | was "start it with `ruby app.rb`", which does not start a `Sinatra::Base` subclass without `run!` |
| 4 | (removed) "the classic among Ruby's web frameworks since 2007" (0) | ❓ | rubygems.org dates for 0.x are import dates (2009); no primary source read | removed |
