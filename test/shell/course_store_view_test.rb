require_relative "harness"

# Course (lesson data through the bridge), Store (localStorage) and View
# (the HTML strings) on the real course from test/lessons.json.
class CourseStoreViewTest < Minitest::Test
  include ShellTest

  def setup
    fresh_page
    @course = ChunkyShell::Course.new(JS.global[:LESSONS])
  end

  # ---------- Course ----------

  def test_course_has_every_lesson_and_language
    assert_equal lesson_count, @course.size
    assert_equal "hallo", @course.id(0)
    assert_equal JSON.parse(File.read(LESSONS_JSON))["ui"].keys, @course.langs
    assert_empty %w[de en ja] - @course.langs
    assert_equal 1, @course.index("rechnen")
    assert_nil @course.index("nonsense")
  end

  # a title has no number; the number is the lesson's place
  def test_titles_per_language
    assert_equal "Hallo, Welt!", @course.title(0, "de")
    assert_equal "Hello, World!", @course.title(0, "en")
    assert_equal "1. Hallo, Welt!", @course.numbered_title(0, "de")
    assert_equal "#{lesson_number("methoden")}. Methods", @course.numbered_title(@course.index("methoden"), "en")
    refute_match(/Ad/, @course.title(0, "ja"))
  end

  # a language a lesson lacks shows the English lesson, not the German one
  def test_a_missing_translation_falls_back_to_english
    assert_equal "Hello, World!", @course.title(0, "xx")
    assert_equal @course.cells(0, "en").size, @course.cells(0, "xx").size
  end

  # "lesson {{nr:methoden}}" in lessons.js reaches the shell with its number
  # (bridge.js; the stub does the same with html/lesson_refs.rb)
  def test_references_arrive_numbered
    html = @course.cells(@course.index("klassen"), "en").map { |c| c.html.to_s }.join
    assert_includes html, "as learned in lesson #{lesson_number("methoden")}:"
    refute_includes html, "{{nr:"
  end

  def test_sections_only_where_the_index_starts_one
    assert_equal "Grundkurs", @course.section(0, "de")
    assert_equal "Basics", @course.section(0, "en")
    assert_nil @course.section(1, "de")
    assert_empty JS.console_errors, "optional fields are read without a 'Method not found'"
  end

  def test_cells_are_js_objects_with_fields
    cells = @course.cells(0, "de")
    assert_equal %w[h c h c h x], cells.map(&:t) if cells.length == 6
    exercise = cells.find { |c| c.t == "x" }
    refute_nil exercise.check
    refute_nil exercise.hint
  end

  # ---------- Store ----------

  def test_get_answers_the_default_for_empty_and_null
    assert_equal "d", ChunkyShell::Store.get("chunky_x", "d")
    window.storage["chunky_x"] = ""
    assert_equal "d", ChunkyShell::Store.get("chunky_x", "d")
    window.storage["chunky_x"] = "null"
    assert_equal "d", ChunkyShell::Store.get("chunky_x", "d")
    window.storage["chunky_x"] = "v"
    assert_equal "v", ChunkyShell::Store.get("chunky_x", "d")
  end

  def test_done_ids_survive_garbage
    assert_equal [], ChunkyShell::Store.done_ids
    ["{", "5", "\"x\"", "{}"].each do |junk|
      window.storage["chunky_done"] = junk
      assert_equal [], ChunkyShell::Store.done_ids, junk
    end
  end

  def test_mark_done_once
    ChunkyShell::Store.mark_done("hallo")
    ChunkyShell::Store.mark_done("hallo")
    ChunkyShell::Store.mark_done("rechnen")
    assert_equal '["hallo","rechnen"]', window.storage["chunky_done"]
  end

  # ---------- saved code: fingerprints and the keys from before ----------

  def store = ChunkyShell::Store
  def starter(id, idx, lang = "de") = @course.cells(@course.index(id), lang)[idx].code
  def saved_key(id, idx, lang = "de") = store.code_key(lang, id, idx, starter(id, idx, lang))

  def test_code_key_carries_the_starters_fingerprint
    assert_equal "chunky_cell_de_hallo_3@#{store.fingerprint('1 + 1')}", store.code_key("de", "hallo", 3, "1 + 1")
    refute_equal store.code_key("de", "hallo", 3, "1 + 1"), store.code_key("de", "hallo", 3, "1 + 2")
  end

  def test_the_fingerprint_never_changes
    # every learner's saved code is filed under these: a change to the
    # function hides it all. PicoRuby.wasm 4.0.3 gave the same (probed).
    assert_equal "0", store.fingerprint("")
    assert_equal "1t", store.fingerprint("A")
    assert_equal "mryzrl", store.fingerprint("puts \"Grüsse 日本\"\n# x")
    assert_equal "rj9cd", store.fingerprint("1 + 1")
  end

  def test_old_keys_move_to_their_cells_fingerprint
    window.storage["chunky_cell_de_hallo_1"] = "2 + 2"
    window.storage["chunky_cell_en_rechnen_1"] = "3 * 3"
    store.migrate_code_keys(@course)
    assert_equal "2 + 2", window.storage[saved_key("hallo", 1)]
    assert_equal "3 * 3", window.storage[saved_key("rechnen", 1, "en")]
    assert_empty window.storage.keys.grep(/^chunky_cell_.*_[0-9]+$/), "the old keys are removed"
  end

def test_old_keys_of_cells_that_moved_go_to_where_the_cells_are_now
  moves = store::LEGACY_MOVES
  moves.each do |id, list|
    list.each_key { |old| %w[de en ja].each { |lang| window.storage["chunky_cell_#{lang}_#{id}_#{old}"] = "#{id} #{old} #{lang}" } }
  end
  window.storage["chunky_cell_de_arrays_1"] = "demo arrays de"
  store.migrate_code_keys(@course)
  moves.each do |id, list|
    list.each do |old, now|
      %w[de en ja].each do |lang|
        assert_includes %w[c x], @course.cells(@course.index(id), lang)[now].t, "#{id} #{lang}: cell #{now} is a code cell"
        assert_equal "#{id} #{old} #{lang}", window.storage[saved_key(id, now, lang)], "#{id} #{lang}: #{old} -> #{now}"
      end
    end
  end
  # the exercises (id => old index), and a cell above the new ones stays
  { "hallo" => 5, "arrays" => 7, "hashes" => 3, "klassen" => 3, "wenn" => 3 }.each do |id, old|
    %w[de en ja].each { |lang| assert_equal "x", @course.cells(@course.index(id), lang)[moves[id][old]].t, "#{id} #{lang}" }
  end
  assert_equal "demo arrays de", window.storage[saved_key("arrays", 1)]
  assert_nil window.storage[saved_key("arrays", 7)], "arrays: the cell now at the old index starts empty"
  assert_equal moves.sum { |_, list| list.size } * 3 + 1, window.storage.keys.length
end

  def test_old_keys_without_a_cell_stay_as_they_are
    keys = %w[chunky_cell_de_nonsense_1 chunky_cell_xx_hallo_1 chunky_cell_de_hallo_0 chunky_cell_de_hallo_99]
    keys.each { |key| window.storage[key] = "kept" }
    store.migrate_code_keys(@course)
    assert_equal keys.sort, window.storage.keys.sort
  end

  def test_where_both_keys_exist_the_newer_stays
    new_key = saved_key("hallo", 1)
    window.storage[new_key] = "new"
    window.storage["chunky_cell_de_hallo_1"] = "old"
    window.storage["chunkysync_times"] = %({"#{new_key}": 2000, "chunky_cell_de_hallo_1": 1000})
    store.migrate_code_keys(@course)
    assert_equal "new", window.storage[new_key]
    refute window.storage.key?("chunky_cell_de_hallo_1")

    window.storage["chunky_cell_de_hallo_1"] = "from a newer file"
    window.storage["chunkysync_times"] = %({"#{new_key}": 2000, "chunky_cell_de_hallo_1": 3000})
    store.migrate_code_keys(@course)
    assert_equal "from a newer file", window.storage[new_key]
  end

  def test_unreadable_change_times_keep_the_fingerprinted_code
    new_key = saved_key("hallo", 1)
    window.storage[new_key] = "new"
    window.storage["chunky_cell_de_hallo_1"] = "old"
    window.storage["chunkysync_times"] = "{broken"
    store.migrate_code_keys(@course)
    assert_equal "new", window.storage[new_key]
  end

  # ---------- cells that moved inside their lesson ----------

  # the code cells of a lesson: [[index, starter], ...]
  def code_cells(id, lang = "de")
    @course.cells(@course.index(id), lang).each_with_index.select { |c, _| %w[c x].include?(c.t) }.map { |c, i| [i, c.code.to_s] }
  end

  # a code cell whose starter no other code cell of the lesson has
  def unique_cell(id, lang = "de", from: 0)
    cells = code_cells(id, lang)
    cells.select { |_, code| cells.count { |_, other| other == code } == 1 }[from]
  end

  def moved_key(id, idx, starter, lang = "de") = store.code_key(lang, id, idx, starter)

  def test_saved_code_follows_a_cell_whose_index_changed
    idx, starter = unique_cell("hallo", from: -1)   # the exercise
    # as saved when the cell sat two places further up, and at an index
    # the lesson no longer has
    old = moved_key("hallo", idx - 2, starter)
    gone = moved_key("rechnen", 99, unique_cell("rechnen").last)
    window.storage[old] = 'puts "Hallo, Welt!"'
    window.storage[gone] = "6 * 7"
    store.migrate_code_keys(@course)
    assert_equal 'puts "Hallo, Welt!"', window.storage[moved_key("hallo", idx, starter)]
    refute window.storage.key?(old), "the old key is removed (storage.js sends the removal along)"
    assert_equal "6 * 7", window.storage[moved_key("rechnen", unique_cell("rechnen").first, unique_cell("rechnen").last)]
    assert_equal 2, window.storage.keys.length
  end

  def test_saved_code_follows_its_cell_in_every_language
    %w[en ja fr it].each do |lang|
      idx, starter = unique_cell("variablen", lang, from: -1)
      window.storage[moved_key("variablen", idx + 3, starter, lang)] = "code #{lang}"
      store.migrate_code_keys(@course)
      assert_equal "code #{lang}", window.storage[moved_key("variablen", idx, starter, lang)], lang
    end
  end

  def test_code_of_a_cell_that_is_where_its_key_says_stays
    idx, starter = unique_cell("hallo")
    key = moved_key("hallo", idx, starter)
    window.storage[key] = "kept"
    store.migrate_code_keys(@course)
    assert_equal({ key => "kept" }, window.storage)
  end

  def test_code_of_a_cell_whose_starter_changed_stays_unused
    idx, = unique_cell("hallo")
    keys = [moved_key("hallo", idx, "a starter the lesson no longer has"),
            moved_key("nonsense", 1, "1 + 1"), "chunky_cell_xx_hallo_1@rj9cd"]
    keys.each { |key| window.storage[key] = "kept" }
    store.migrate_code_keys(@course)
    assert_equal keys.sort, window.storage.keys.sort
  end

  def test_two_cells_with_the_same_starter_cannot_be_told_apart
    cells = @course.cells(@course.index("hallo"), "de")
    code = cells.each_with_index.select { |c, _| %w[c x].include?(c.t) }
    a, b = code[0], code[1]
    b[0].__target["code"] = a[0].code.to_s   # the lesson now has that starter twice
    key = moved_key("hallo", 0, a[0].code.to_s)
    window.storage[key] = "whose?"
    store.migrate_code_keys(@course)
    assert_equal({ key => "whose?" }, window.storage)
  end

  def test_where_the_cell_has_code_already_the_newer_stays
    idx, starter = unique_cell("hallo", from: -1)
    old = moved_key("hallo", idx - 2, starter)
    now = moved_key("hallo", idx, starter)
    window.storage[old] = "from before the move"
    window.storage[now] = "typed after it"
    window.storage["chunkysync_times"] = %({"#{old}": 1000, "#{now}": 2000})
    store.migrate_code_keys(@course)
    assert_equal "typed after it", window.storage[now]
    refute window.storage.key?(old)

    window.storage[old] = "from a newer file"
    window.storage["chunkysync_times"] = %({"#{old}": 3000, "#{now}": 2000})
    store.migrate_code_keys(@course)
    assert_equal "from a newer file", window.storage[now]
  end

  def test_a_tabs_key_is_left_alone
    idx, starter = unique_cell("hallo", from: -1)
    key = "#{moved_key('hallo', idx - 2, starter)}~lib.rb"
    window.storage[key] = "tab"
    store.migrate_code_keys(@course)
    assert_equal({ key => "tab" }, window.storage)
  end

  # a legacy key (no fingerprint) and a moved one in the same run
  def test_a_key_without_a_fingerprint_still_moves_first
    idx, starter = unique_cell("hallo", from: -1)
    window.storage["chunky_cell_de_hallo_1"] = "2 + 2"
    window.storage[moved_key("hallo", idx + 5, starter)] = "moved"
    store.migrate_code_keys(@course)
    assert_equal "2 + 2", window.storage[saved_key("hallo", 1)]
    assert_equal "moved", window.storage[moved_key("hallo", idx, starter)]
  end

  # two stale keys of one cell (two of its earlier indices): whichever is
  # looked at first, the newer code is what the cell gets
  def test_of_two_keys_that_moved_to_one_cell_the_newer_stays
    idx, starter = unique_cell("hallo", from: -1)
    now = moved_key("hallo", idx, starter)
    first = moved_key("hallo", idx + 5, starter)
    second = moved_key("hallo", idx + 6, starter)
    [[first, second], [second, first]].each do |newer, older|
      window.storage.clear
      [first, second].each { |key| window.storage[key] = key == newer ? "newer" : "older" }
      window.storage["chunkysync_times"] = %({"#{newer}": 2000, "#{older}": 1000})
      store.migrate_code_keys(@course)
      assert_equal "newer", window.storage[now], "newer is #{newer == first ? 'looked at first' : 'looked at second'}"
      refute window.storage.key?(first)
      refute window.storage.key?(second)
    end
  end

  def test_of_two_keys_that_moved_to_a_cell_with_newer_code_neither_stays
    idx, starter = unique_cell("hallo", from: -1)
    now = moved_key("hallo", idx, starter)
    first = moved_key("hallo", idx + 5, starter)
    second = moved_key("hallo", idx + 6, starter)
    window.storage[now] = "typed after both"
    window.storage[first] = "one"
    window.storage[second] = "two"
    window.storage["chunkysync_times"] = %({"#{first}": 1000, "#{second}": 2000, "#{now}": 3000})
    store.migrate_code_keys(@course)
    assert_equal "typed after both", window.storage[now]
    assert_equal [now, "chunkysync_times"].sort, window.storage.keys.sort
  end

  # a key without a fingerprint goes to its cell first; a moved key of the
  # same cell is then compared with what went there, not with nothing
  def test_a_key_without_a_fingerprint_and_a_moved_one_of_the_same_cell
    now = saved_key("hallo", 1)
    moved = moved_key("hallo", 40, starter("hallo", 1))
    [["chunky_cell_de_hallo_1", moved], [moved, "chunky_cell_de_hallo_1"]].each do |newer, older|
      window.storage.clear
      window.storage[newer] = "newer"
      window.storage[older] = "older"
      window.storage["chunkysync_times"] = %({"#{newer}": 2000, "#{older}": 1000})
      store.migrate_code_keys(@course)
      assert_equal "newer", window.storage[now], "newer is #{newer}"
      assert_equal [now, "chunkysync_times"].sort, window.storage.keys.sort
    end
  end

  # moved code keeps the time it was typed at, not the time of the move:
  # a newer copy under another old key, coming in later, still wins
  def test_moved_code_keeps_its_change_time
    idx, starter = unique_cell("hallo", from: -1)
    now = moved_key("hallo", idx, starter)
    first = moved_key("hallo", idx + 5, starter)
    second = moved_key("hallo", idx + 6, starter)
    window.storage[first] = "typed at 1000"
    window.storage["chunkysync_times"] = %({"#{first}": 1000})
    store.migrate_code_keys(@course)
    assert_equal 1000, JSON.parse(window.storage["chunkysync_times"])[now]

    window.storage[second] = "typed at 2000"
    window.storage["chunkysync_times"] = JSON.generate(JSON.parse(window.storage["chunkysync_times"]).merge(second => 2000))
    store.migrate_code_keys(@course)
    assert_equal "typed at 2000", window.storage[now]
    refute window.storage.key?(second)
  end

  # the cell was reset after the old code was typed: it stays reset
  def test_older_code_does_not_undo_a_newer_reset
    idx, starter = unique_cell("hallo", from: -1)
    now = moved_key("hallo", idx, starter)
    old = moved_key("hallo", idx + 5, starter)
    window.storage[old] = "typed before the reset"
    window.storage["chunkysync_times"] = %({"#{old}": 1000, "#{now}": 3000})
    store.migrate_code_keys(@course)
    refute window.storage.key?(now)
    refute window.storage.key?(old)

    window.storage[old] = "typed after the reset"
    window.storage["chunkysync_times"] = %({"#{old}": 4000, "#{now}": 3000})
    store.migrate_code_keys(@course)
    assert_equal "typed after the reset", window.storage[now]
  end

  # ---------- View ----------

  def test_nav_links_sections_and_marks
    html = ChunkyShell::View.nav_html(@course, "de", "rechnen", ["hallo"], "#", [], "", "keine", "%d von %d fertig")
    assert_equal lesson_count, html.scan("<a ").length
    assert_equal 6, html.scan("<section ").length
    assert_includes html, %(<span class="nav-group-name">Grundkurs</span>)
    assert_includes html, %(<span class="nav-group-count" title="1 von #{group_size("hallo")} fertig" aria-label="1 von #{group_size("hallo")} fertig">1/#{group_size("hallo")}</span>)
    assert_includes html, %(<a class="lesson done" href="#hallo" data-id="hallo"><span class="num">1</span><span class="name">Hallo, Welt!</span></a>)
    assert_includes html, %(<a class="lesson active" href="#rechnen" data-id="rechnen" aria-current="page"><span class="num">2</span>)
    assert_includes html, %(<span class="name">Entry &amp; Timesheet</span>)
  end

  def test_nav_groups_are_named_by_their_first_lesson
    groups = ChunkyShell::View.nav_groups(@course, "en")
    assert_equal [["hallo", "Basics", group_size("hallo")], ["three", "Side trips", group_size("three")],
                  ["pico-blink", "Ruby on a Pico", group_size("pico-blink")],
                  ["llm-chat", "AI with RubyLLM", group_size("llm-chat")],
                  ["tl-collections", "Advanced: timelog", group_size("tl-collections")],
                  ["mikro-parser", "Expert: Ruby under the microscope", group_size("mikro-parser")]],
                 groups.map { |key, name, list| [key, name, list.length] }
  end

  def test_nav_folded_group_keeps_its_head
    html = ChunkyShell::View.nav_html(@course, "de", "hallo", [], "#", ["three"])
    assert_includes html, %(<section class="nav-group closed" data-group="three">)
    assert_includes html, %(data-group="three" aria-expanded="false")
    assert_includes html, %(<section class="nav-group" data-group="hallo">)
  end

  def test_nav_search_shows_what_matches_in_open_groups
    html = ChunkyShell::View.nav_html(@course, "de", "hallo", [], "#", ["tl-collections"], " minitest ", "keine")
    assert_equal 1, html.scan("<a ").length
    assert_includes html, %(data-id="tl-minitest")
    assert_includes html, %(<section class="nav-group" data-group="tl-collections">), "a hit opens its group"
    # the number is part of the title, and a section's name finds its lessons
    assert_includes ChunkyShell::View.nav_html(@course, "de", "hallo", [], "#", [], lesson_number("gems").to_s).to_s, %(data-id="gems")
    assert_equal group_size("three"), ChunkyShell::View.nav_html(@course, "de", "hallo", [], "#", [], "ausflüge").scan("<a ").length
    assert_equal %(<p class="nav-none">keine</p>), ChunkyShell::View.nav_html(@course, "de", "hallo", [], "#", [], "zzz", "keine")
  end

  # +plain+ folds the needle, the titles and the sections' names alike
  def test_nav_search_compares_what_plain_makes_of_a_text
    fold = ->(text) { text.unicode_normalize(:nfkc).downcase }
    found = ->(query, lang = "de") { ChunkyShell::View.nav_html(@course, lang, "hallo", [], "#", [], query, "keine", "%d/%d", nil, fold) }
    assert_includes found.("ｍｉｎｉｔｅｓｔ"), %(data-id="tl-minitest")
    assert_equal 1, found.("ｍｉｎｉｔｅｓｔ").scan("<a ").length
    assert_equal group_size("pico-blink"), found.("ＰＩＣＯで", "ja").scan("<a ").length, "a section's name"
    assert_equal %(<p class="nav-none">keine</p>), ChunkyShell::View.nav_html(@course, "de", "hallo", [], "#", [], "ｍｉｎｉｔｅｓｔ", "keine"),
                 "without it: lower case only"
  end

  def test_nav_says_done_after_a_finished_lesson
    html = ChunkyShell::View.nav_html(@course, "en", "rechnen", ["hallo"], "#", [], "", "", "%d/%d", "done <")
    assert_includes html, %(<span class="name">Hello, World!</span><span class="sr-only"> (done &lt;)</span></a>)
    assert_equal 1, html.scan("sr-only").length
  end

  def test_lesson_markup_is_what_css_kernel_and_tests_expect
    html = ChunkyShell::View.lesson_html(@course.cells(0, "de"), "Aufgabe", "▶ Ausführen")
    assert_includes html, %(<div class="lessonText"><h2>Hallo, Welt!</h2>)
    assert_includes html, %(<textarea title="code" id="cell-code-1"></textarea>)
    assert_includes html, %(<button type="button" class="run-cell" data-idx="1">▶ Ausführen</button>)
    assert_includes html, %(<div class="cell-out" id="cell-out-1" style="display:none"></div>)
    assert_match(/<div class="cell exercise" data-label="Aufgabe">/, html)
  end

  # the label above a cell: the Rubies that run it (lesson fluxpinel), in
  # every code cell of the lesson and in no other lesson
  def test_a_fluxpinel_lessons_cells_say_which_rubies_run_them
    idx = @course.index("fluxpinel")
    assert_equal "Fluxpinel + CRuby", @course.runs_on(idx)
    assert_nil @course.runs_on(0)
    assert_nil @course.runs_on(@course.index("spinel"))
    cells = @course.cells(idx, "en")
    html = ChunkyShell::View.lesson_html(cells, "Task", "▶ Run", "", "", nil, nil, nil, nil, @course.runs_on(idx))
    assert_equal cells.count { |cell| cell.t != "h" }, html.scan(%(<p class="cell-ruby">Fluxpinel + CRuby</p>)).length
    assert_equal 7, html.scan("cell-ruby").length
    assert_equal 2, html.scan("<figure class='says'><figcaption>Spinel</figcaption><pre>main.rb:").length, "what Spinel prints"
    refute_includes ChunkyShell::View.lesson_html(@course.cells(0, "en"), "Task", "▶ Run"), "cell-ruby"
    assert_includes ChunkyShell::View.cell_html(3, false, "Task", "▶ Run", "", "", "", [], false, %w[Files read-only], "", nil, false, "A & B"),
                    %(<p class="cell-ruby">A &amp; B</p>)
  end

  # ⏯ is for the Basics lessons whose cells are plain Ruby (lessons.js
  # "stepper": true) - not gems, servers or the network, not the IRB
  def test_the_lessons_with_a_stepper
    flagged = @course.ids.each_index.select { |idx| @course.stepper?(idx) }.map { |idx| @course.id(idx) }
    assert_equal %w[variablen strings wenn schleifen muster arrays bereiche zufall hashes mengen reduce listen
                    symbole sortieren formatieren unicode zeit methoden bloecke geheimschrift gitter zahlensysteme
                    brueche ausnahmen rekursion knobeln enumeratoren turtle sortierverfahren kombinatorik
                    backtracking stapel labyrinth aehnlich lebensspiel markov struct klassen module operatoren], flagged
    side_trips = @course.ids.each_index.find { |idx| idx.positive? && @course.section(idx, "de") }
    assert(flagged.all? { |id| @course.index(id) < side_trips }, "the Basics only")
  end

  def test_step_buttons_beside_run_but_not_beside_an_irb
    step = ["⏯ Step through", "Step through cell %d"]
    html = ChunkyShell::View.lesson_html(@course.cells(@course.index("schleifen"), "en"), "Task", "▶ Run", "", "Run cell %d", step)
    assert_includes html, %(<button type="button" class="step-cell" data-idx="3" aria-label="Step through cell 2">⏯ Step through</button>) +
                          %(<button type="button" class="run-cell" data-idx="3" aria-label="Run cell 2">▶ Run</button>)
    assert_equal 8, html.scan("step-cell").length, "every code cell: six demos, the exercise and its bonus"
    irb = ChunkyShell::View.lesson_html(@course.cells(@course.index("irb"), "en"), "Task", "▶ Run", "", "Run cell %d", step)
    assert_equal 1, irb.scan("step-cell").length, "the exercise, not show_irb's cell"
    refute_includes ChunkyShell::View.lesson_html(@course.cells(0, "en"), "Task", "▶ Run"), "step-cell"
  end

  def test_run_buttons_named_by_their_code_cell
    html = ChunkyShell::View.lesson_html(@course.cells(0, "en"), "Task", "▶ Run", "", "Run cell %d")
    assert_includes html, %(data-idx="1" aria-label="Run cell 1">▶ Run</button>)
    assert_match(/aria-label="Run cell 4" aria-keyshortcuts="Alt\+R">/, html, "the exercise, its shortcut")
    refute_includes html, "Run cell 5"
  end

  def test_workshop_frame
    html = ChunkyShell::View.workshop_html("Werkstatt", "Intro", "Run")
    %w[wsFiles wsTab cell-code-0 wsStdinBox cell-out-0].each { |id| assert_includes html, %(id="#{id}") }
  end

  def test_gem_chips
    html = ChunkyShell::View.gems_html(%w[chunky_png roda], { "roda" => "3.1" }, "cached")
    assert_includes html, %(class="gem-chip" data-gem="chunky_png" title="cached">chunky_png ⚡)
    assert_includes html, %(class="gem-chip installed" data-gem="roda" title="3.1">roda ✓)
    assert_includes ChunkyShell::View.gems_html(["<x>"], {}, "t"), "&lt;x&gt;"
  end

  def test_run_time
    assert_equal "< 0.1 s", ChunkyShell::View.run_time(0.04, "en")
    assert_equal "1.5 s", ChunkyShell::View.run_time(1.54, "en")
    assert_equal "1,5 s", ChunkyShell::View.run_time(1.54, "de")
  end

  def test_pager
    labels = ["Blättern", "Zurück", "Weiter", "Alle <Lektionen>"]
    html = ChunkyShell::View.pager_html(@course, "de", 1, "#", labels)
    assert_includes html, %(<nav class="lesson-pager" aria-label="Blättern">)
    assert_includes html, %(<a class="pager-link prev" rel="prev" href="#hallo" data-id="hallo">)
    assert_includes html, %(<span class="pager-dir">← Zurück</span>)
    assert_includes html, %(<span class="pager-name">1. #{@course.title(0, "de")}</span>)
    assert_includes html, %(<a class="pager-link next" rel="next" href="#variablen" data-id="variablen">)
    assert_includes html, %(<span class="pager-dir">Weiter →</span>)
    assert_includes html, "Alle &lt;Lektionen&gt;</button>"
    first = ChunkyShell::View.pager_html(@course, "de", 0, "#", labels)
    assert_includes first, %(<span class="pager-link prev none"></span>)
    last = ChunkyShell::View.pager_html(@course, "de", @course.size - 1, "#", labels)
    assert_includes last, %(<span class="pager-link next none"></span>)
    assert_equal 1, last.scan("<a ").length
  end

  def test_passed_bubble
    ui = @course.ui("de")
    next_html = ChunkyShell::View.passed_html("Super!", ui, 0, 37, "rechnen", false)
    assert_includes next_html, "Lektion 1 von 37"
    assert_includes next_html, %(<a href="#rechnen" id="nextLessonLink">)
    assert_includes ChunkyShell::View.passed_html("Super!", ui, 36, 37, nil, true), "alle Lektionen"
    assert_equal "Super!", ChunkyShell::View.passed_html("Super!", ui, 36, 37, nil, false)
  end
end
