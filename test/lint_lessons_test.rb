# frozen_string_literal: true

# Fault injection for lint_lessons.rb: every test breaks a copy of the real
# html/lessons.js in one way and asserts the linter notices - and the
# baseline test asserts the real file has no unexpected ERROR.
#   ruby lint_lessons_test.rb
require "minitest/autorun"
require "uri"
require_relative "lint_lessons"

class LessonLintTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  GEMS = LessonLint::GemCache.new(ROOT)
  # the file as written: references as {{nr:id}}, titles without numbers
  BASE = LessonLint::Source.new(ROOT).raw.freeze

  def data = Marshal.load(Marshal.dump(BASE))

  # +allowed+: leave out what lint_allow.txt accepts, as the real run does
  def lint(d, only: LessonLint::GROUPS - %w[links], allowed: false)
    text = LessonLint::Source.dump(d)
    allow = allowed ? File.join(ROOT, "test", "lint_allow.txt") : nil
    findings = LessonLint::Linter.new(ROOT, allow_path: allow, text: text, gems: GEMS).run(only)
    allowed ? findings.reject(&:allowed) : findings
  end

  def lesson(d, id) = d["lessons"].find { |l| l["id"] == id }

  def cell(d, id, lang, &pick)
    lesson(d, id)[lang]["cells"].find(&pick)
  end

  def assert_finds(findings, code, where = nil)
    hit = findings.find { |f| f.code == code && (where.nil? || f.where.start_with?(where)) }
    assert hit, "expected #{code} #{where}, got: #{findings.map { |f| "#{f.code}@#{f.where}" }.uniq.first(15).join(", ")}"
    hit
  end

  def refute_finds(findings, code)
    bad = findings.select { |f| f.code == code }
    assert_empty bad, bad.map { |f| "#{f.where}: #{f.message}" }.join("\n")
  end

  def test_real_file_has_no_unexpected_errors
    f = lint(data)
    errors = f.select { |x| x.severity == "ERROR" }
    assert_empty errors, errors.map { |x| "#{x.code} #{x.where}: #{x.message}" }.join("\n")
  end

  def test_ja_code_must_equal_en
    d = data
    cell(d, "methoden", "ja") { |c| c["t"] == "c" }["code"] = "def greeting(name)\n  \"Hallo, \#{name}!\"\nend"
    assert_finds lint(d, only: %w[parity]), "ja-code", "methoden[ja]"
  end

  def test_ja_comments_may_differ
    d = data
    c = cell(d, "methoden", "ja") { |x| x["t"] == "x" }
    c["code"] = "# これはコメントです\n#{c["code"]}"
    refute_finds lint(d, only: %w[parity]), "ja-code"
  end

  # fr and it as lessons.js will have them: en's cells, translated comments
  # allowed, the code itself en's
  def with_fr_it(d)
    copy = ->(o) { o.is_a?(Hash) && o.key?("de") && o.key?("en") ? %w[fr it].each { |g| o[g] ||= Marshal.load(Marshal.dump(o["en"])) } : nil }
    copy.(d["ui"])
    d["lessons"].each { |l| copy.(l); copy.(l["section"]) if l["section"] }
    d
  end

  def test_fr_and_it_code_must_equal_en
    d = with_fr_it(data)
    cell(d, "methoden", "fr") { |c| c["t"] == "c" }["code"] = "def salut(nom)\n  \"Salut, \#{nom} !\"\nend"
    c = cell(d, "methoden", "it") { |x| x["t"] == "x" }
    c["check"] = "square(9) == 81"
    f = lint(d, only: %w[parity])
    assert_finds f, "fr-code", "methoden[fr]"
    assert_finds f, "it-check", "methoden[it]"
  end

  def test_fr_comments_may_differ_and_a_missing_language_is_an_error
    d = with_fr_it(data)
    c = cell(d, "methoden", "fr") { |x| x["t"] == "x" }
    c["code"] = "# Ceci est un commentaire\n#{c["code"]}"
    lesson(d, "arrays").delete("it")
    f = lint(d, only: %w[structure parity])
    refute_finds f, "fr-code"
    assert_finds f, "missing-lang", "arrays[it]"
  end

  def test_de_drift_signals
    d = data
    c = cell(d, "methoden", "de") { |x| x["t"] == "c" }
    c["code"] = "# Kommentar\n#{c["code"]}\n42"
    p_cell = cell(d, "methoden", "de") { |x| x["t"] == "h" }
    p_cell["html"] += "<p>Noch ein Absatz mit <code>greeting</code>.</p>"
    f = lint(d, only: %w[parity])
    assert_finds f, "comment-count", "methoden[de]"
    assert_finds f, "de-code-numbers", "methoden[de]"
    assert_finds f, "block-p", "methoden"
  end

  def test_ja_check_must_be_identical
    d = data
    cell(d, "methoden", "ja") { |c| c["t"] == "x" }["check"] = "square(9) == 81"
    assert_finds lint(d, only: %w[parity]), "ja-check", "methoden[ja]"
  end

  def test_title_number
    d = data
    lesson(d, "arrays")["en"]["title"] = "8. Arrays"
    assert_finds lint(d, only: %w[structure]), "title-number", "arrays[en]"
  end

  def test_ui_missing_and_placeholder
    d = data
    d["ui"]["ja"].delete("reset")
    d["ui"]["ja"]["nativeGem"] = d["ui"]["ja"]["nativeGem"].sub("%s", "この gem")
    f = lint(d, only: %w[parity])
    assert_finds f, "ui-missing", "ui.reset"
    assert_finds f, "ui-placeholder", "ui.nativeGem"
  end

  def test_cell_sequence
    d = data
    lesson(d, "hashes")["de"]["cells"].delete_at(1)
    assert_finds lint(d, only: %w[parity]), "cell-sequence", "hashes"
  end

  def test_a_reference_names_a_lesson
    d = data
    cell(d, "arrays", "de") { |c| c["t"] == "h" }["html"] += "<p>Mehr dazu in Lektion {{nr:gibtsnicht}}.</p>"
    assert_finds lint(d, only: %w[refs]), "ref-unknown", "arrays[de]"
  end

  # ---------- "feedback": what a failed check says about the attempt ----------

  FEEDBACK = {
    "de" => [{ "if" => 'output.include?("Hallo")', "say" => "Fast: die Zelle zeigt %{shown}, gefragt ist <code>Hallo, Welt!</code>." }],
    "en" => [{ "if" => 'output.include?("Hello")', "say" => "Nearly: the cell shows %{shown}, the task asks for <code>Hello, World!</code>." }],
    "ja" => [{ "if" => 'output.include?("Hello")', "say" => "おしい！セルの表示は %{shown} だけど、課題は <code>Hello, World!</code> だよ。" }],
    "fr" => [{ "if" => 'output.include?("Hello")', "say" => "Presque : la cellule affiche %{shown}, l'exercice demande <code>Hello, World!</code>." }],
    "it" => [{ "if" => 'output.include?("Hello")', "say" => "Quasi: la cella mostra %{shown}, l'esercizio chiede <code>Hello, World!</code>." }]
  }.freeze

  def with_feedback
    d = data
    FEEDBACK.each { |lang, list| cell(d, "hallo", lang) { |c| c["t"] == "x" }["feedback"] = Marshal.load(Marshal.dump(list)) }
    d
  end

  def feedback_of(d, lang) = cell(d, "hallo", lang) { |c| c["t"] == "x" }["feedback"]

  def test_feedback_in_every_language_is_fine
    f = lint(with_feedback, only: %w[parity ruby ja])
    %w[feedback-shape feedback-count feedback-if-ja feedback-if-fr feedback-if-it feedback-placeholder feedback-syntax].each do |code|
      refute_finds f, code
    end
    refute(f.any? { |x| x.code.start_with?("code-spans") && x.where.start_with?("hallo") }, "the code spans agree")
  end

  def test_feedback_must_be_in_every_language
    d = with_feedback
    cell(d, "hallo", "fr") { |c| c["t"] == "x" }.delete("feedback")
    assert_finds lint(d, only: %w[parity]), "feedback-shape", "hallo[fr]"
  end

  def test_feedback_entries_are_condition_and_text
    d = with_feedback
    feedback_of(d, "en")[0] = ['output.include?("Hello")', "Nearly."]
    assert_finds lint(d, only: %w[parity]), "feedback-shape", "hallo[en]"
    d = with_feedback
    feedback_of(d, "de")[0]["say"] = " "
    assert_finds lint(d, only: %w[parity]), "feedback-shape", "hallo[de]"
  end

  def test_feedback_has_the_same_number_of_entries
    d = with_feedback
    feedback_of(d, "it") << { "if" => "true", "say" => "Non ancora." }
    assert_finds lint(d, only: %w[parity]), "feedback-count", "hallo[en]"
  end

  def test_feedback_conditions_of_ja_fr_it_equal_ens
    d = with_feedback
    feedback_of(d, "ja")[0]["if"] = 'output.include?("Hallo")'
    f = lint(d, only: %w[parity])
    assert_finds f, "feedback-if-ja", "hallo[ja]"
    refute_finds f, "feedback-if-fr"
  end

  def test_feedback_conditions_must_parse
    d = with_feedback
    %w[en ja fr it].each { |lang| feedback_of(d, lang)[0]["if"] = 'output.include?("Hello"' }
    assert_finds lint(d, only: %w[ruby]), "feedback-syntax", "hallo[en]"
  end

  def test_feedback_knows_three_placeholders
    d = with_feedback
    feedback_of(d, "de")[0]["say"] = "Die Zelle zeigt %{ausgabe}."
    assert_finds lint(d, only: %w[parity]), "feedback-placeholder", "hallo[de]"
  end

  def test_feedback_code_spans_are_compared
    d = with_feedback
    feedback_of(d, "fr")[0]["say"] = "Presque : l'exercice demande <code>Bonjour</code>."
    assert_finds lint(d, only: %w[parity]), "code-spans-fr", "hallo[fr]"
  end

  def test_feedback_in_japanese_is_casual_like_the_hints
    d = with_feedback
    feedback_of(d, "ja")[0]["say"] = "セルの表示は %{shown} です。課題は <code>Hello, World!</code> です。"
    hit = lint(d, only: %w[ja]).find { |x| x.where.start_with?("hallo[ja]") && x.message.include?("です") }
    assert hit, "です・ます in Chunky's voice is reported"
  end

  def test_a_reference_in_feedback_is_checked
    d = with_feedback
    feedback_of(d, "en")[0]["say"] += " See {{nr:no-such-lesson}}."
    f = lint(d)
    assert(f.any? { |x| x.where.start_with?("hallo[en]") && x.message.include?("no-such-lesson") }, "an unknown lesson id is reported")
  end

  # the lighter "hints" are resolved like the rest (html/lesson_refs.rb)
  def test_a_reference_in_the_lighter_hints_is_checked
    d = data
    holder = d["lessons"].flat_map { |l| (l["en"] || {}).fetch("cells", []).map { |c| [l["id"], c] } }
                         .find { |_, c| c["hints"].is_a?(Array) && !c["hints"].empty? }
    holder[1]["hints"][0] += " See {{nr:no-such-lesson}} and lesson 3."
    f = lint(d, only: %w[refs])
    assert_finds f, "ref-unknown", "#{holder[0]}[en]"
    assert_finds f, "ref-literal", "#{holder[0]}[en]"
  end

  # ---- links into the course (check_anchors) ----

  # The targets check_anchors reports when the first prose cell of arrays
  # in +lang+ links to each of +hrefs+ (one lint for all of them).
  def bad_links(*hrefs, lang: "en")
    d = data
    cell(d, "arrays", lang) { |c| c["html"] }["html"] += hrefs.map { |href| "<p><a href='#{href}'>there</a></p>" }.join
    found = lint(d, only: %w[refs]).select { |f| f.code == "anchor" }
    found.each do |f|
      assert_equal "ERROR", f.severity
      assert_equal "arrays[#{lang}]", f.where[/\A\S+/]
    end
    found.map { |f| f.message[/\Alink to (\S+),/, 1] }   # "#id" or "/fr/word", %-decoded
  end

  def slug_of(id, lang) = lesson(BASE, id)[lang]["slug"]

  def test_a_link_to_a_lesson_by_id
    # an id in any language: the server sends /fr/hallo on to the slug
    assert_equal %w[#gibts-nicht /de/auch-nicht],
                 bad_links("#hallo", "/#hallo", "/de/hallo", "/fr/hallo", "#werkstatt", "/ja/werkstatt",
                           "#gibts-nicht", "/de/auch-nicht")
  end

  def test_a_permalink_names_a_lesson_by_its_slug_in_that_language
    assert_equal "bonjour-le-monde", slug_of("hallo", "fr")   # what the examples stand on
    refute_equal slug_of("hallo", "fr"), slug_of("hallo", "en")
    # the language is the link's, not the cell's: an English page may link to the French one
    assert_empty bad_links("/fr/bonjour-le-monde", "/en/#{slug_of("hallo", "en")}", "/it/#{slug_of("hallo", "it")}",
                           "/fr/bonjour-le-monde#top", "/fr/bonjour-le-monde?lang=fr")
    assert_empty bad_links("/fr/bonjour-le-monde", lang: "fr")
  end

  def test_a_permalink_to_an_unknown_slug_is_found
    # no such word; another language's slug; a slug cut short; one with more
    wrong = %w[/fr/nexiste-pas /en/bonjour-le-monde /fr/bonjour-le-mond /fr/bonjour-le-monde-2]
    assert_equal wrong, bad_links(*wrong, lang: "fr")
  end

  def test_a_permalink_to_the_workshop_in_every_language
    words = BASE["ui"].to_h { |lang, strings| [lang, strings.fetch("workshopSlug")] }
    assert_equal({ "fr" => "atelier", "it" => "laboratorio", "ja" => "工房" }, words.slice("fr", "it", "ja"))
    # French's word is none in Italian
    assert_equal %w[/it/atelier], bad_links(*words.map { |lang, word| "/#{lang}/#{word}" }, "/it/atelier", lang: "it")
  end

  def test_a_japanese_permalink_is_checked
    slug = slug_of("variablen", "ja")
    refute_predicate slug, :ascii_only?, "variablen's Japanese slug is expected to be Japanese"
    encoded = URI.encode_uri_component(slug)   # as a browser copies it
    assert_empty bad_links("/ja/#{slug}", "/ja/#{encoded}", "/ja/工房", "/ja/#{encoded}#top", lang: "ja")
    # no such lesson, written and %-encoded; Japanese's word under /en/
    assert_equal ["/ja/存在しないレッスン", "/ja/存在しない", "/en/#{slug}"],
                 bad_links("/ja/存在しないレッスン", "/ja/#{URI.encode_uri_component("存在しない")}", "/en/#{slug}", lang: "ja")
  end

  # a number written out goes stale with the next lesson put in between -
  # in the prose, a hint and a code comment alike
  def test_a_reference_is_written_by_id
    d = data
    cell(d, "arrays", "de") { |c| c["t"] == "h" }["html"] += "<p>Mehr dazu in Lektion 9.</p>"
    cell(d, "arrays", "en") { |c| c["t"] == "x" }["hint"] += " See lesson 9."
    cell(d, "arrays", "ja") { |c| c["t"] == "c" }["code"] += "\n# レッスン9を見てね"
    f = lint(d, only: %w[refs])
    %w[arrays[de] arrays[en] arrays[ja]].each { |where| assert_finds f, "ref-literal", where }
  end

  def test_reference_parity
    d = data
    c = cell(d, "sequel", "en") { |x| x["html"].to_s.include?("lesson {{nr:roda}}") }
    c["html"] = c["html"].sub("lesson {{nr:roda}}", "lesson {{nr:sinatra}}")
    f = lint(d, only: %w[refs])
    assert_finds f, "ref-parity", "sequel"
    assert_finds f, "ref-context", "sequel[en]" # the sentence names Roda, the token Sinatra
  end

  # the scenario that used to break references: a lesson put in between.
  # Now nothing else has to change - the numbers move along by themselves.
  def test_a_lesson_put_in_between_changes_nothing_else
    d = data
    extra = Marshal.load(Marshal.dump(lesson(d, "wenn")))
    extra["id"] = "neu"
    d["lessons"].insert(4, extra)
    f = lint(d, only: %w[refs structure], allowed: true)
    %w[title-number ref-context ref-parity ref-unknown ref-literal ref-range].each { |code| refute_finds f, code }
    resolved = LessonLint::Source.new(ROOT, text: LessonLint::Source.dump(d)).data
    roda = resolved["lessons"].index { |l| l["id"] == "roda" } + 1
    sequel = resolved["lessons"].find { |l| l["id"] == "sequel" }
    assert(sequel["en"]["cells"].any? { |c| c["html"].to_s.include?("Roda from lesson #{roda})") }, "Roda is lesson #{roda} now")
  end

  def test_unbalanced_html_and_unknown_tag
    d = data
    c = cell(d, "arrays", "en") { |x| x["t"] == "h" }
    c["html"] += "<p>An <strong>open tag</p><p>Array<String> in prose</p>"
    f = lint(d, only: %w[html])
    assert_finds f, "unbalanced", "arrays[en]"
    assert(f.any? { |x| x.message.include?("<string> is no HTML tag") })
  end

  def test_syntax_error_and_warning
    d = data
    cell(d, "arrays", "de") { |c| c["t"] == "c" }["code"] = "def x(\n  1 +\nend"
    cell(d, "hashes", "de") { |c| c["t"] == "c" }["code"] = "h = { a: 1, a: 2 }\nh"
    f = lint(d, only: %w[ruby])
    assert_finds f, "syntax", "arrays[de]"
    assert_finds f, "warning", "hashes[de]"
  end

  def test_locals_from_earlier_cells_are_known
    # "x -1" is ambiguous only when x is a method; a local from an earlier
    # cell must not trigger the warning
    d = data
    cells = lesson(d, "variablen")["de"]["cells"].select { |c| c["t"] == "c" }
    cells[0]["code"] = "x = 5"
    cells[1]["code"] = "p x -1"
    refute(lint(d, only: %w[ruby]).any? { |f| f.where.start_with?("variablen[de]") && f.message.include?("ambiguous") })
  end

  def test_gem_not_in_cache_and_parity
    d = data
    c = cell(d, "gems", "en") { |x| x["t"] == "c" }
    c["code"] = "install_gem \"no_such_gem_xyz\"\n#{c["code"]}"
    f = lint(d, only: %w[gems parity])
    assert_finds f, "not-cached", "gems[en]"
    assert_finds f, "gem-usage", "gems"
  end

  def test_require_before_install
    d = data
    c = cell(d, "scarpe", "en") { |x| x["code"].to_s.include?("install_gem \"lacci\"") }
    c["code"] = c["code"].sub("install_gem \"lacci\"\n", "")
    assert_finds lint(d, only: %w[gems]), "require-before-install", "scarpe[en]"
  end

  def test_japanese_rules
    d = data
    c = cell(d, "arrays", "ja") { |x| x["t"] == "h" }
    c["html"] += "<p>これは配列だ。Aufgabe: noch nicht übersetzt.</p><p>This is the part that we forgot to translate here.</p>"
    f = lint(d, only: %w[ja])
    assert_finds f, "plain-form", "arrays[ja]"
    assert_finds f, "german-left", "arrays[ja]"
    assert_finds f, "english-left", "arrays[ja]"
  end

  def test_polite_japanese_is_fine
    d = data
    c = cell(d, "arrays", "ja") { |x| x["t"] == "h" }
    c["html"] += "<p>これは配列です。試してみましょう。<code>x</code>（等しい。すごい！）を使います。</p><ul><li>短く書く</li></ul>"
    refute(lint(d, only: %w[ja]).any? { |f| f.code == "plain-form" && f.where.start_with?("arrays[ja]") })
  end

  def test_untranslated_comment
    d = data
    %w[en ja].each do |g|
      c = cell(d, "schleifen", g) { |x| x["t"] == "c" }
      c["code"] = "# this is where the loop starts and you can change it\n#{c["code"]}"
    end
    assert_finds lint(d, only: %w[parity]), "untranslated-comment", "schleifen[ja]"
  end

  def test_inline_code_spans
    d = data
    c = cell(d, "methoden", "ja") { |x| x["html"].to_s.include?("<code>square(9)</code>") }
    c["html"] = c["html"].sub("<code>square(9)</code>", "<code>square(8)</code>")
    assert_finds lint(d, only: %w[parity]), "code-spans-ja", "methoden[ja]"
  end

  def test_link_parity_and_stale_ui_count
    d = data
    cell(d, "hallo", "en") { |x| x["t"] == "h" }["html"] += "<p><a href='https://example.org/x'>x</a></p>"
    d["ui"]["de"]["subtitle"] += " #{d["lessons"].size + 7} Lektionen." # stale whatever the real count is
    f = lint(d, only: %w[parity counts])
    assert_finds f, "links", "hallo"
    assert_finds f, "ui-count", "ui.subtitle[de]"
  end

  def test_task_block_missing
    d = data
    c = cell(d, "arrays", "en") { |x| x["html"].to_s.include?("<div class='task'>") }
    c["html"] = c["html"].sub("<div class='task'>", "<div>")
    f = lint(d, only: %w[structure parity])
    assert_finds f, "task-count", "arrays[en]"
    assert_finds f, "block-div.task", "arrays"
  end

  # ---------- the Pico lessons' fields (test/pico_lint.rb) ----------

  # a small lesson with every field, as tmp lesson writers make them
  def pico_lesson
    tabs = [{ "name" => "epd2in13.rb", "src" => "pico/lib/en/epd2in13.rb" },
            { "name" => "helper.rb", "code" => "# en\ndef helper = 1\n", "readonly" => false }]
    lesson = { "id" => "pico-lint", "engine" => "picoruby", "live" => false, "pico" => { "board" => "pico2w" } }
    %w[de en ja].each do |lang|
      lesson[lang] = { "title" => "Pico #{lang}", "cells" => [
        { "t" => "h", "html" => "<p>x</p><div class='task'>t</div>" },
        { "t" => "c", "code" => "require \"gpio\"\n", "board" => { "parts" => %w[led15 epd213] }, "tabs" => tabs.map(&:dup) },
        { "t" => "x", "code" => "x = 1\n", "check" => "board.level(15) == 1",
          "hint" => "h", "board" => { "parts" => %w[led15 button14] }, "bench" => [{ "at" => 300, "press" => 14 }] }
      ] }
    end
    lesson
  end

  def with_pico
    d = data
    l = pico_lesson
    yield l if block_given?
    d["lessons"] << l
    lint(d, only: %w[pico])
  end

  def test_pico_lesson_is_clean
    findings = with_pico
    assert_empty findings.select { |f| f.severity == "ERROR" }.map { |f| "#{f.code} #{f.where}: #{f.message}" }
  end

  def test_pico_unknown_part_and_pin_clash
    assert_finds(with_pico { |l| l["en"]["cells"][1]["board"]["parts"] << "laser" }, "board-part")
    f = with_pico { |l| %w[de en ja].each { |g| l[g]["cells"][1]["board"] = { "parts" => %w[picogo envsensor] } } }
    assert_finds f, "board-pins"
  end

  def test_pico_tabs
    assert_finds(with_pico { |l| l["en"]["cells"][1]["tabs"][0]["src"] = "pico/lib/en/nope.rb" }, "tab-source")
    assert_finds(with_pico { |l| l["en"]["cells"][1]["tabs"][1]["name"] = "epd2in13.rb" }, "tab-name")
    assert_finds(with_pico { |l| l["en"]["cells"][1]["tabs"][1]["name"] = "gpio.rb" }, "tab-name")
    assert_finds(with_pico { |l| l["en"]["cells"][1]["tabs"][0]["readonly"] = false }, "tab-readonly")
    assert_finds(with_pico { |l| l["ja"]["cells"][1]["tabs"].reverse! }, "pico-parity")
    assert_finds(with_pico { |l| l["de"]["cells"][1]["tabs"][1]["code"] = "def helper = 2\n" }, "pico-parity")
    refute_finds(with_pico { |l| l["ja"]["cells"][1]["tabs"][1]["code"] = "# ja\ndef helper = 1\n" }, "pico-parity")
  end

  def test_pico_bench_and_engine
    assert_finds(with_pico { |l| l["en"]["cells"][2]["bench"] << { "at" => 10, "push" => 14 } }, "bench")
    assert_finds(with_pico { |l| l["en"]["cells"][2]["bench"] << { "at" => 10, "arena" => "wall60" } }, "bench")
    assert_finds(with_pico { |l| l["en"]["cells"][2].delete("board") }, "bench")
    f = with_pico { |l| %w[de en ja].each { |g| l[g]["cells"][2].delete("bench") } }
    assert_finds f, "bench-missing"
    assert_finds(with_pico { |l| l["en"]["cells"][1]["engine"] = "jruby" }, "cell-engine")
    assert_finds(with_pico { |l| l["pico"] = { "board" => "esp32" } }, "pico-board")
    assert_finds(with_pico { |l| l.delete("engine") }, "pico-engine")
  end

  def test_check_may_use_board
    d = data
    l = pico_lesson
    d["lessons"] << l
    refute_finds lint(d, only: %w[ruby]).select { |f| f.where.start_with?("pico-lint") }, "check-warning"
  end
end
