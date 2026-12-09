---
name: fair-claims
description: Ground rules for every factual claim, number and comparison in Let's Ruby (chunkybacon) lessons, prose, MCP texts and skills — what counts as a source, how to compare Rubies fairly, and how to word what we measured ourselves. Use whenever writing or editing lesson text in html/lessons.js that states a fact, a version, a speed, a "faster/slower/better", a history date or a quote, or when adding a benchmark cell.
---

# Fair claims

The ground rule: **no unfair comparisons, and no comparisons without good
facts.** Stay with the truth; ground every claim in real data or a
respectable source. When we cannot back a claim, we leave it out — a
shorter lesson is better than a wrong one.

## What counts as a source (best first)

1. **Primary, versioned**: the project's own CHANGELOG, release notes,
   README, docs, source code, spec — at the version the lesson names.
   Link the file at a tag or commit, not `main`.
2. **Our own measurement**, reproducible: script in `tools/bench/`
   (never `/tmp`), exact versions (`ruby -v`), machine (CPU model, cores),
   date, settings, and the raw output in `docs/facts/<lesson>.md`.
3. **The author's own words**: a talk recording or slides, a blog post, a
   gist, a tweet by the person who did the work — quote what they said,
   with their caveats, and link it. A photo of a slide is a source we
   hold, not one a reader can check: note that in the ledger and replace
   it with the public slides or video once they exist.
4. Secondary (Wikipedia, news, other blogs): only for history and
   context, never for numbers.

Not a source: memory, "everybody knows", a model's training data, a
search-engine summary. Search results only point to a source; read the
source itself.

## Comparisons

A comparison is fair only if all of these hold — otherwise do not print it:

- **Best configuration on each side.** CRuby with YJIT when the other side
  has a JIT (`ruby --yjit`, or say plainly that YJIT is off and why).
  TruffleRuby/JRuby measured after warm-up, CRuby too. Name the edition
  (TruffleRuby Community vs Oracle GraalVM, JVM vs Native).
- **Same machine, same workload, same run.** Never put a number from a
  talk next to one from our box as if they were one table.
- **Say what is measured**: steady state vs. including warm-up, wall time
  vs. CPU time, one thread vs. many. Startup, warm-up and peak are three
  different races; name which one.
- **Show where the other side wins too.** If CRuby wins on startup, memory
  or C-extension-heavy work, say so in the same paragraph.
- **Inside the browser is not a computer.** Numbers measured in the
  emulator (unkernel, wasm) describe the emulator. Never extrapolate from
  them to native speed; quote a native measurement instead.
- **Ratios over absolutes**, rounded honestly ("about 3×", not "3.03×"),
  and never rounded in one direction only.
- **Quote with the caveat.** If the author wrote "~16×, or >40× but it's
  hard to compare", the lesson keeps "hard to compare".
- **Vendor claims are labelled.** "The TruffleRuby README calls it the
  fastest Ruby on yjit-bench (2022 measurement)" — not "the fastest Ruby".

## Words

- Versions: say exactly what the source says. "aims to be compatible with
  Ruby 4.0" is not "compatible with Ruby 4.0".
- "since version X": check the CHANGELOG for the first version, not the
  version we happen to use.
- No "always", "never", "überhaupt", "by far" without a measurement that
  covers it.
- Dates are absolute ("Helvetic Ruby, 20 November 2026"), not "recently".
- All five languages (de/en/ja/fr/it) carry the same claim and the same
  caveat; fix one, fix all.

## Where facts live

- `docs/facts/<lesson-id>.md`: the claims ledger of a lesson — every
  checkable claim, its source or measurement, verdict, date checked. The
  `fact-check` skill writes and updates it.
- `tools/bench/`: every script whose numbers appear in a lesson.
- A claim added to a lesson gets its ledger line in the same commit.
