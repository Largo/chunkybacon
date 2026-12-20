# Fact ledger: lesson `dateien`

Checked 2026-12-20, while reworking the lesson. Only the claims that
rework touched are listed; the lesson has not had a full `fact-check`
pass. Rules: `.claude/skills/fair-claims`.

Verdicts: ✅ belegt · ⚠️ ungenau / unfair · ❌ falsch · ❓ unbelegt

| # | Claim (cell, en) | Verdict | Source / measurement | Fix |
|---|------------------|---------|----------------------|-----|
| 1 | `File.write` replaces the content; with `mode: "a"` it appends (6-8) | ✅ | docs.ruby-lang.org/en/4.0/IO.html#method-c-write (options include `mode:`); on the page `html/sandbox_sim.rb` `File.write` honours `mode: "a"`; run with it, 2026-12-20 | the demo used to append by read + concatenate |
| 2 | The page keeps a few sample files in the folder `show_files` shows (2) | ✅ | `SandboxFS::DEMO_FILES` (notizen.txt, beispiel.csv, projekte/readme.txt), `files_list_html` in main.rb | — |
| 3 | On the page files last until reload; a cell's written files are offered as downloads (2, offweb) | ✅ | `SandboxFS.store` lives in wasm memory, not reset on lesson change (`sync_state` only makes a fresh binding); `FileWatch.changes_since` → `add_download` in main.rb | — |
| 4 | On a computer a relative path lands in the folder `ruby` was started from, and the file stays (offweb) | ✅ | relative paths resolve against the process's working directory (Dir.pwd) | — |
| 5 | Sum of the CSV prices is 8.7 (9) | ✅ | Ruby 3.3.6: `4.5 + 1.2 + 3.0 # => 8.7` | — |
