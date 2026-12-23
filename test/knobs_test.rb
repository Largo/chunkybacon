# The knobs of the lessons' cells ("knobs" and "playground" in lessons.js,
# html/knobs.js, docs/HANDOVER.md §6b2): every knob finds its value in the
# code of all languages, the starter's value is one the control can show,
# and a cell that says it needs nothing from above ("alone") runs by itself,
# at both ends of every slider.
#
#   node test/make_lessons_json.js && ruby test/knobs_test.rb
require "json"
require "minitest/autorun"
require "stringio"
require "timeout"
require_relative "../html/turtle"

class KnobsTest < Minitest::Test
  COURSE = JSON.parse(File.read(File.join(__dir__, "lessons.json")))
  LANGS = COURSE["ui"].keys
  # knobs.js finds the same lines (locate)
  LITERALS = {
    "text" => /"[^"\\#]*"/,
    "color" => /"#[0-9a-fA-F]{6}"/,
    "range" => /-?\d[\d_]*(?:\.\d+)?/
  }.freeze
  ENGINES = %w[engine spinel fluxpinel funicular].freeze

  # [where, lang, lesson, cell index, cell] of every cell with knobs
  def self.cells
    COURSE["lessons"].flat_map do |lesson|
      LANGS.flat_map do |lang|
        lesson[lang]["cells"].each_with_index.filter_map do |cell, i|
          ["#{lesson["id"]}[#{lang}] cell #{i}", lang, lesson, i, cell] if cell["knobs"] || cell["playground"] || cell["alone"]
        end
      end
    end
  end
  CELLS = cells

  def type(knob) = knob["type"] || "range"
  def line(knob) = /^(\s*#{knob["name"]}\s*=\s*)(#{LITERALS.fetch(type(knob))})(\s*(?:#.*)?)$/

  def test_there_are_knobs_and_playgrounds
    refute_empty CELLS
    assert(CELLS.any? { |*, cell| cell["playground"] })
  end

  def test_only_demo_cells_that_run_live_have_knobs
    CELLS.each do |where, _lang, lesson, _i, cell|
      assert_equal "c", cell["t"], "#{where}: a demo cell"
      refute_empty cell["knobs"].to_a, "#{where}: a playground or \"alone\" without knobs"
      refute_equal false, lesson["live"], "#{where}: the lesson has no live runs"
      assert_empty ENGINES.select { |key| lesson[key] }, "#{where}: knobs run on the page's CRuby"
    end
  end

  def test_every_knob_finds_its_value
    CELLS.each do |where, _lang, _lesson, _i, cell|
      cell["knobs"].each do |knob|
        found = cell["code"].match(line(knob))
        assert found, "#{where}: no line `#{knob["name"]} = <value>` for a #{type(knob)} knob"
        next unless type(knob) == "range"

        value = found[2].delete("_").to_r
        step = (knob["step"] || 1).to_s.to_r
        low = knob["min"].to_s.to_r
        assert_includes low..knob["max"].to_s.to_r, value, "#{where}: #{knob["name"]} starts outside its slider"
        assert_equal 0, (value - low) % step, "#{where}: the slider has no stop at #{found[2]}"
        assert_equal step.denominator > 1, found[2].include?("."), "#{where}: Float and whole numbers mixed"
      end
    end
  end

  # ja, fr and it run the English code; de has names of its own
  def test_the_languages_have_the_same_knobs
    COURSE["lessons"].each do |lesson|
      lesson["en"]["cells"].each_with_index do |en, i|
        LANGS.each do |lang|
          cell = lesson[lang]["cells"][i]
          same = %w[playground alone].map { |key| cell[key] } == %w[playground alone].map { |key| en[key] }
          strip = ->(knobs) { knobs.to_a.map { |knob| lang == "de" ? knob.except("name") : knob } }
          assert same && strip.(cell["knobs"]) == strip.(en["knobs"]), "#{lesson["id"]}[#{lang}] cell #{i} differs from en"
        end
      end
    end
  end

  def test_cells_that_stand_alone_run_alone_at_every_end
    Turtle.animations = false
    CELLS.each do |where, _lang, _lesson, _i, cell|
      next unless cell["alone"]

      codes = [cell["code"]]
      cell["knobs"].each do |knob|
        next unless type(knob) == "range"

        [knob["min"], knob["max"]].each do |value|
          text = (knob["step"] || 1).is_a?(Float) ? value.to_f.to_s : value.to_s
          codes << cell["code"].sub(line(knob)) { "#{$1}#{text}#{$3}" }
        end
      end
      codes.each { |code| run_alone(code, where) }
    end
  end

  def run_alone(code, where)
    old = $stdout
    $stdout = StringIO.new
    Timeout.timeout(5) { eval(code, TOPLEVEL_BINDING.dup) }
  rescue StandardError, NotImplementedError => e
    flunk "#{where} does not run alone: #{e.class}: #{e.message}\n#{code}"
  ensure
    $stdout = old
  end
end
