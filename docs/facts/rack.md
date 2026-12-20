# Fact ledger: lesson `rack`

Checked 2026-12-20, while reworking the lesson. Only the claims that
rework touched are listed; the lesson has not had a full `fact-check`
pass. Rules: `.claude/skills/fair-claims`.

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, en) | Verdict | Source / measurement | Fix |
|---|------------------|---------|----------------------|-----|
| 1 | A web app is any object that answers `call(env)` and returns status, headers, body; the body yields strings with `each` (0, 2) | ✅ | rack 3.2.7 `SPEC.rdoc` (the gem in html/gems/cache): true for enumerable bodies, the kind the lesson uses; SPEC also allows streaming bodies that respond to `call(stream)` instead | — (lesson shows only enumerable bodies) |
| 2 | Rack 3 wants header names in lower case (2) | ✅ | rack 3.2.7 `SPEC.rdoc`: header keys must not contain uppercase ASCII | dropped "as HTTP/2 does" (not needed) |
| 3 | The mini browser sends nothing over a network: it builds the request in the page and calls the app itself (2) | ✅ | html/rack_playground.rb (`env_for`, `request` calls `app.call`), HANDOVER §6 | new: says what differs from a real computer |
| 4 | Under `map "/shop"` the inner app sees `PATH_INFO` `/bacon`, `SCRIPT_NAME` `/shop`; a middleware outside logs `/shop/bacon` (7, 8) | ✅ | ran cell 7 with rack 3.2.7 (CRuby 3.3.6, check_harness) and in the page (Chromium, 2026-12-20) | — |
| 5 | `Rack::Runtime` comes with Rack and adds `x-runtime` (8) | ✅ | rack 3.2.7 `lib/rack/runtime.rb`, `HEADER_NAME = "x-runtime"` | — |
| 6 | `gem install rackup puma`, then `rackup` serves `config.ru` at `localhost:9292` (8) | ✅ | rackup 2.3.1 `lib/rackup/server.rb` (default Port 9292, default config `config.ru`) | dropped "every Rack server reads config.ru" (not checked for all) |
| 7 | (removed) "Christian Neukirchen, 2007, after Python's WSGI" (0) | — | rack CHANGELOG: 0.1 on 2007-03-03; README credits "Leah Neukirchen" and thanks the WSGI team | removed: not needed for the task, and the old name was out of date |
| 8 | (removed) "Rails' call(env) sits behind some 25 middlewares" (8) | ❓ | number depends on Rails version and app config; not measured | removed |
