# Fact ledger: lesson `gems`

Checked 2026-12-20, while reworking the lesson. Only the claims that
rework touched are listed; the lesson has not had a full `fact-check`
pass. Rules: `.claude/skills/fair-claims`.

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, en) | Verdict | Source / measurement | Fix |
|---|------------------|---------|----------------------|-----|
| 1 | rubygems.org has "over 200,000" gems (December 2026) (2) | ✅ | rubygems.org/stats, read 2026-12-20: "Total gems 200,297" | was "almost 200,000", undated |
| 2 | `ChunkyBacon.shout` is a method of the published gem; `gem install chunky_bacon` gives programs the page's helpers such as `show_image` (2, offweb) | ✅ | the cached `html/gems/cache/chunky_bacon-0.1.0.gem` (same file as on rubygems.org, HANDOVER §10a): `lib/chunky_bacon/fox.rb` defines `self.shout`; gemspec description lists show_image, show_browser, ...; latest on rubygems.org 0.1.3 (api/v1/versions/chunky_bacon/latest.json) | — |
| 3 | chunky_png's name is a nod to chunky bacon, "its README admits" (2) | ✅ | chunky_png 1.4.0 README: "The name of this library is intentionally similar to Chunky Bacon and Chunky GIF." | — |
| 4 | `gem install chunky_png` prints `Successfully installed chunky_png-1.4.0` (offweb) | ✅ | run here with RubyGems of Ruby 3.3.6, 2026-12-20 (followed by documentation lines and "1 gem installed", left out); 1.4.0 is the latest version (api/v1/versions/chunky_png/latest.json) | — |
| 5 | `install_gem` installs gems without C code, they last until the page is reloaded, a gem outside the page's cache comes from rubygems.org and needs the network (offweb) | ✅ | HANDOVER §4 (`BrowserGems.install`: cache first, then rubygems.org through the proxy; gems with `extconf.rb` refused unless a pure stand-in exists; files in wasm memory); `ui.gemsNote` | — |
| 6 | `image[x, y]`: x from the left, y from the top, from 0; `Color.rgb` takes 0..255 (4) | ✅ | ChunkyPNG docs (Canvas#[], Color.rgb); demo run with chunky_png 1.4.0 | — |
