# Offline harness for the notebook format: for every lesson/lang it runs the
# demo cells in a shared binding (like the browser kernel), then verifies that
# the exercise starter does NOT pass the check while every known-good solution
# (puts-style and no-puts-style) DOES pass. Mirrors main.rb's eval mechanics.
# The demo cells are the ones ▶ on the exercise runs first on a fresh page
# (html/earlier_cells.rb), so each lesson also shows that any of its cells
# can be the first one a learner runs.
require 'json'
require 'stringio'
require_relative "../html/browser_gems"
require_relative "../html/rack_playground"
require_relative "../html/sandbox_sim"
require_relative "../html/earlier_cells"
require_relative "../html/exercise_feedback"
require "tmpdir"
require "fileutils"
require "rbconfig"

# Gem code "lives" under BrowserGems.root and cells write files relative to
# the working directory; both are temp dirs here, as both are wasm memory in
# the browser, so nothing lands in the checkout or the real filesystem root.
BrowserGems.root = Dir.mktmpdir("browser_gems")
WORKDIR = Dir.mktmpdir("chunky_cwd")
at_exit { FileUtils.rm_rf([BrowserGems.root, WORKDIR]) }

CACHE = File.expand_path("../html/gems/cache", __dir__)
BrowserGems.cache_base = "cache"
BrowserGems.proxy_base = "remote"
BrowserGems.fetch_binary = ->(url) { (p = url.sub("cache/", "#{CACHE}/")) && File.exist?(p) ? File.binread(p) : nil }
BrowserGems.fetch_text = ->(url) { (p = url.sub("cache/", "#{CACHE}/")) && File.exist?(p) ? File.read(p) : nil }

# cell helpers as provided by main.rb in the browser
$shown_images = []
$shown_scenes = []
$shown_apps = []
$explicit_downloads = []
$letter_answers = []
$shown_audios = []
# Numo is C; the lessons run on the browser's pure-Ruby stand-in, which
# main.rb serves for these requires - here even where the real gem is installed
require_relative "../html/numo_narray"
$LOADED_FEATURES.push("numo/narray.rb", "numo/narray/alt.rb")
# processing draws through C++ (rays, reflexion); require "processing" finds
# the browser's stand-in, on the first require as in the browser. A cell's
# sketch starts after the cell, as main.rb starts it; $shown_sketches has it
SHIMS_DIR = Dir.mktmpdir("chunky_shims")
at_exit { FileUtils.rm_rf(SHIMS_DIR) }
File.write(File.join(SHIMS_DIR, "processing.rb"),
           "load #{File.expand_path('../html/processing.rb', __dir__).inspect}\n")
# require "chunky_llm" (lessons llm-chat to llm-rag): Chunky Mini, the
# page's stand-in model, registered with the ruby_llm the cell installed
File.write(File.join(SHIMS_DIR, "chunky_llm.rb"),
           "load #{File.expand_path('../html/chunky_llm.rb', __dir__).inspect} unless defined?(ChunkyLLM::Server)\n")
$LOAD_PATH.unshift(SHIMS_DIR)
$shown_sketches = []
# show_objects (lessons 7, 8, 11) draws through the show_image below, as in
# the browser, so a check finds its picture in images
require_relative "../html/object_graph"
# turtle { } (lesson 10) shows its picture the same way; Turtle.from(images)
# finds the turtles behind it, which is what the lesson's check grades
require_relative "../html/turtle"
# show_game (lesson 41): game.rb runs headless as it is; the stub below
# records each game, and a check plays copies of them (games), as in main.rb
require_relative "../html/game"
# a lesson with "engine": "picoruby" runs on PicoRuby.wasm in the browser;
# here its exercise runs under CRuby, and the check gets the result as the
# page hands it over - a PicoRubyCells::Value, PicoRuby's inspect text
require_relative "../html/picoruby_cells"
# a lesson with "engine": "jruby" runs on JRuby (TeaVM) in the browser; its
# exercise's check runs in CRuby there too, on the same USGS snapshot, which
# JRubyCells.load_data reads from the vendored html/assets/jruby/data/
# (tools/vendor_jruby.rb) - the lesson is skipped when it is not there
require_relative "../html/jruby_cells"
JRubyCells.fetch_text = lambda do |url|
  path = File.expand_path("../html/#{url}", __dir__)
  File.exist?(path) ? File.read(path) : nil
end
# a lesson with "engine": "ironruby" runs on IronRuby (.NET in WebAssembly)
# in the browser; here its cells, starter and solutions run on the same
# bundle under Node (ironruby_node.mjs, check_ironruby below), and the
# CRuby half of the check gets result and probe as the page hands them over
require_relative "../html/ironruby_cells"
require "open3"
$shown_games = []
# spinel(code) (lesson 45): without the page, spinel.rb is CRuby's run of the
# program, which is what the lesson's check reads (result.output)
require_relative "../html/spinel"
# the expert lessons' microscope (show_yarv, show_ast, show_lookup ...):
# pictures go to show_image below, step-through views to $microscope_shown
require_relative "../html/microscope"
$microscope_shown = []
# funicular(code) (lesson `funicular`): the app runs headless on Funicular's
# vendored Ruby, which is what the check mounts and clicks (result.mount)
require_relative "../html/funicular_cells"
ChunkyFunicular.fetch_text = lambda do |path|
  file = File.expand_path("../html/#{path}", __dir__)
  File.exist?(file) ? File.read(file) : nil
end
# what main.rb runs for a cell: a lesson with "spinel": true or
# "funicular": true wraps the cell's code as its program
def cell_source(lesson, code)
  return ChunkySpinel.cell_source(code) if lesson["spinel"]
  return ChunkySpinel.cell_source(code, :fluxpinel) if lesson["fluxpinel"]
  return ChunkyFunicular.cell_source(code) if lesson["funicular"]

  code
end
# require "ruby2d" finds the browser's stand-in (html/ruby2d.rb over the
# gem's own Ruby, assets/ruby2d/), mixed into the top level as in main.rb;
# a shown window goes to $shown_games, and a check plays a replayed copy
File.write(File.join(SHIMS_DIR, "ruby2d.rb"),
           "load #{File.expand_path('../html/ruby2d.rb', __dir__).inspect} unless defined?(Ruby2D::Page)\n" \
           "Ruby2D.on_show__ = ->(runner) { $shown_games << runner }\nRuby2D.mix__\n")
# a lesson after the ruby2d one must not find `show` or `Square` at the top
# level, as in main.rb (sync_state); the next require mixes again
def unmix_ruby2d
  return unless defined?(Ruby2D::Page)

  Ruby2D.unmix__
  $LOADED_FEATURES.delete_if { |f| f.start_with?(SHIMS_DIR) && f.end_with?("/ruby2d.rb") }
end
module Kernel
  def download_file(data, name = nil)
    $explicit_downloads << (name || data).to_s
    nil
  end

  def install_gem(name)
    "#{name} #{BrowserGems.install(name)}"
  end

  # a Rubyvis chart (lessons 31, 32) is drawn and kept as its SVG, as main.rb does
  def show_image(image, alt: nil)
    if image.respond_to?(:to_svg) && !image.respond_to?(:to_data_url)
      image.render if image.respond_to?(:render)
      image = image.to_svg
    end
    $shown_images << (image.respond_to?(:to_data_url) ? image.to_data_url : image.to_s)
    nil
  end

  def show_browser(_app, _path = "/")
    nil
  end

  def show_pdf(_pdf)
    nil
  end

  # what main.rb's show_audio takes - WAV bytes, a file's name, an Array of
  # samples - recorded as WAV bytes for a check's `audios`
  def show_audio(sound, rate: 22_050)
    bytes = if sound.is_a?(Array)
              data = sound.map { |s| (s.to_f.clamp(-1.0, 1.0) * 32_767).round }.pack("s<*")
              ["RIFF", 36 + data.bytesize, "WAVE", "fmt ", 16, 1, 1, rate, rate * 2, 2, 16, "data", data.bytesize]
                .pack("a4Va4a4VvvVVvva4V") + data
            elsif sound.to_s.b.start_with?("RIFF") then sound.to_s.b
            elsif SandboxFS.virtual?(sound.to_s) && SandboxFS.exist?(sound.to_s) then SandboxFS.read(sound.to_s).b
            else File.binread(sound.to_s)
            end
    raise ArgumentError, "show_audio: not a WAV file" unless bytes.start_with?("RIFF")

    $shown_audios << bytes
    nil
  end

  # Offline there is no DOM, so the app runs against a display service that
  # only records which drawables Lacci asked for - the same list ShoesDom
  # exposes to checks in the browser.
  def show_shoes(width: 460, height: 260, &block)
    HarnessShoes.run(&block)
    nil
  end

  # 3D needs a WebGL canvas, so offline we only record the scene and run the
  # animation block once - enough for the checks, which look at the graph.
  def show_three(scene, _camera, **_options)
    $shown_scenes << scene
    yield 1 if block_given?
    nil
  end

  # The letter needs a pen; offline the block gets four digits from
  # digits.csv, 3, 0, 0, 0 - the postcode both lessons' tables have
  def show_letter(boxes: 4, &block)
    rows = File.read(File.expand_path("../html/assets/data/digits.csv", __dir__)).lines.map { |l| l.split(",").map(&:to_i) }
    written = [3, 0, 0, 0].first(boxes).map { |d| rows.find { |r| r.last == d }.first(64) }
    $letter_answers << block.call(written).to_s
    nil
  end

  def show_game(width: 20, height: 15, &setup)
    $shown_games << ChunkyGame.new(width: width, height: height, &setup)
    nil
  end

  def show_irb
    nil
  end

  def show_files
    nil
  end

  def run_tests
    MinitestCells.run
  end

  # main.rb's run_specs, but a failed example's line is not shown (no cell
  # code to take it from: "Unable to find chunky.rb")
  def run_specs(*options)
    require "rspec/core"
    config = RSpec.configuration
    config.output_stream = $stdout
    config.start_time = RSpec::Core::Time.now
    RSpec::Core::Runner.new(RSpec::Core::ConfigurationOptions.new(options)).run($stderr, $stdout).zero?
  ensure
    RSpec.reset if defined?(RSpec.reset)
  end
end

require "minitest"
require_relative "../html/minitest_cells"
Minitest::Runnable.runnables.clear

# Lacci display service for the harness: no DOM, it only records the Shoes
# class names created, into the last entry of $shown_apps.
module HarnessShoes
  module NullLog
    module Logger
      def self.debug(*) = nil
      def self.info(*) = nil
      def self.warn(*) = nil
      def self.error(*) = nil
      def self.fatal(*) = nil
    end
    def self.logger_for_component(_c) = Logger
    def self.configure_logger(_c) = nil
  end

  def self.setup!
    return if @setup

    Shoes::Log.instance = NullLog unless Shoes::Log.instance
    # same as ShoesDom: every cell's app lives at once
    Shoes::FEATURES << :multi_app unless Shoes::FEATURES.include?(:multi_app)
    drawable = Class.new(Shoes::Linkable) do
      def initialize(id) = super(linkable_id: id)
    end
    app = Class.new(drawable) do
      def initialize(id)
        super
        bind_shoes_event(event_name: "run") { send_shoes_event("return", event_name: "custom_event_loop") }
      end
    end
    service = Class.new(Shoes::DisplayService) do
      define_method(:create_display_drawable_for) do |cls, id, _props, parent_id:, is_widget:|
        $shown_apps.last << cls unless cls == "App"
        d = cls == "App" ? app.new(id) : drawable.new(id)
        set_drawable_pairing(id, d)
        d
      end
      define_method(:destroy) { nil }
    end
    Shoes::DisplayService.set_display_service_class(service)
    @setup = true
  end

  def self.run(&block)
    setup!
    $shown_apps << []
    Shoes.app(title: "Shoes", width: 460, height: 260, &block)
  end
end

# NB: the harness body lives inside a method on purpose. Lesson bindings are
# created from TOPLEVEL_BINDING, so any top-level local here would be captured
# and clobbered by lesson code (the HTTP lesson's `data = ...` did exactly
# that). Method locals are invisible to those bindings.

# The languages to check: those of the course (lessons.json's ui), else these.
LANGS = %w[de en ja fr it].freeze
def course_langs
  path = harness_json
  File.exist?(path) ? JSON.parse(File.read(path)).fetch("ui").keys : LANGS
end

# test/lessons.json (gitignored), written again when html/lessons.js is newer:
# a stale copy would check the old exercises and still say ALL CHECKS OK.
# HARNESS_JSON is taken as it is.
def harness_json
  return ENV["HARNESS_JSON"] if ENV["HARNESS_JSON"]

  path = File.expand_path("lessons.json", __dir__)
  source = File.expand_path("../html/lessons.js", __dir__)
  if !File.exist?(path) || File.mtime(path) < File.mtime(source)
    system("node", File.join(__dir__, "make_lessons_json.js"), out: File::NULL) or abort "node test/make_lessons_json.js failed"
  end
  path
end
# The Japanese, French and Italian lessons run the English code (only its
# comments are translated), so they are checked with the English solutions.
SOLUTION_LANG = { "ja" => "en", "fr" => "en", "it" => "en" }.freeze

# Lessons that need the browser: PyCall talks to Pyodide (html/pycall.rb),
# Sequel's sqlite3 to sql.js (html/sqlite3_sqljs.rb), and Herb's parser is
# its WebAssembly build (html/herb_bridge.rb) - only a page has them;
# test/browser_test.mjs runs them.
BROWSER_ONLY = %w[pycall sympy numpy matplotlib sklearn sequel erb activerecord rails-mvc rails-forms rails-crud rails-associations rails-through].freeze

# the Rumale exercise's picture of a seven (its starter defines it too)
RUMALE_SEVEN = "PIC = %w[.######. ......#. .....#.. ....#... ...#.... ...#.... ..#..... ..#.....].join(\"\\n\") + \"\\n\"\n"

# Lessons iteratoren to geheimschrift: the answer typed in instead of worked out
# (a comment that names the method does not make it one), and answers that
# miss the task's point. Each stands in English and in German; the other
# language's names do not exist in a lesson, so there it fails anyway.
LIST_WRONG = {
  "iteratoren" => [<<~'RUBY', <<~'RUBY'],
    scores = [72, 45, 88, 91, 30, 60]
    # passed = scores.select { ... }
    passed = [72, 88, 91, 60]
    with_bonus = [77, 93, 96, 65]   # map
  RUBY
    punkte = [72, 45, 88, 91, 30, 60]
    # bestanden = punkte.select { ... }
    bestanden = [72, 88, 91, 60]
    mit_bonus = [77, 93, 96, 65]   # map
  RUBY
  "iteratoren#bonus" => [<<~'RUBY', <<~'RUBY'],
    words = ["bacon", "egg", "coffee", "milk", "pancakes"]
    initials = "becmp"
    longest = "pancakes"
    by_length = ["egg", "milk", "bacon", "coffee", "pancakes"]   # map
  RUBY
    woerter = ["Speck", "Ei", "Kaffee", "Brot", "Honigbrot"]
    initialen = "SEKBH"
    laengstes = "Honigbrot"
    nach_laenge = ["Ei", "Brot", "Speck", "Kaffee", "Honigbrot"]   # map
  RUBY
  # 55 typed in; clamped once at the end (100) instead of after every step
  "reduce" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    events = [30, 40, -90, 20, 25]
    energy = 55   # reduce, clamp
  RUBY
    events = [30, 40, -90, 20, 25]
    energy = 55 #{}.reduce
  RUBY
    events = [30, 40, -90, 20, 25]
    energy = 55
    ".reduce"
  RUBY
    ereignisse = [30, 40, -90, 20, 25]
    energie = 55   # reduce, clamp
  RUBY
    events = [30, 40, -90, 20, 25]
    energy = events.reduce(50) { |e, change| e + change }.clamp(0..100)
  RUBY
    ereignisse = [30, 40, -90, 20, 25]
    energie = ereignisse.reduce(50) { |e, aenderung| e + aenderung }.clamp(0..100)
  RUBY
  "reduce#bonus" => [<<~'RUBY', <<~'RUBY'],
    recipes = {
      "pancakes" => { "egg" => 2, "milk" => 3, "flour" => 2 },
      "omelette" => { "egg" => 3, "cheese" => 1 }
    }
    week = ["pancakes", "omelette", "pancakes"]
    shopping = { "egg" => 7, "milk" => 6, "flour" => 4, "cheese" => 1 }   # each_with_object
  RUBY
    rezepte = {
      "Pfannkuchen" => { "Ei" => 2, "Milch" => 3, "Mehl" => 2 },
      "Omelett" => { "Ei" => 3, "Käse" => 1 }
    }
    woche = ["Pfannkuchen", "Omelett", "Pfannkuchen"]
    einkauf = { "Ei" => 7, "Milch" => 6, "Mehl" => 4, "Käse" => 1 }   # each_with_object
  RUBY
  "listen" => [<<~'RUBY', <<~'RUBY'],
    days = %w[Mon Tue Wed Thu Fri Sat Sun]
    steps = [4200, 6100, 5800, 9000, 3500, 12000, 7400]
    per_day = days.zip(steps).to_h
    changes = [1900, -300, 3200, -5500, 8500, -4600]   # each_cons
    top_two = steps.max(2)
  RUBY
    tage = %w[Mo Di Mi Do Fr Sa So]
    schritte = [4200, 6100, 5800, 9000, 3500, 12000, 7400]
    pro_tag = tage.zip(schritte).to_h
    aenderungen = [1900, -300, 3200, -5500, 8500, -4600]   # each_cons
    top_zwei = schritte.max(2)
  RUBY
  "listen#bonus" => [<<~'RUBY', <<~'RUBY'],
    sizzle = "ssssizzzzle"
    secret = "1c1h3u1n1k1y"
    packed = "4s1i4z1l1e"   # chunk_while
    unpacked = "chuuunky"   # each_slice
  RUBY
    zischen = "zzzzischhhh"
    geheim = "1c1h3u1n1k1y"
    gepackt = "4z1i1s1c4h"   # chunk_while
    entpackt = "chuuunky"    # each_slice
  RUBY
  "symbole" => [<<~'RUBY', <<~'RUBY'],
    menu = { bacon: 4.5, egg: 1.2 }
    order = ["bacon", "toast", "egg"]
    total = 5.7             # to_sym
    missing = ["toast"]
  RUBY
    karte = { speck: 4.5, ei: 1.2 }
    bestellung = ["speck", "toast", "ei"]
    summe = 5.7         # to_sym
    fehlt = ["toast"]
  RUBY
  "symbole#bonus" => [<<~'RUBY', <<~'RUBY'],
    words = %w[bacon egg banana eel apple]
    groups = { "b" => ["bacon", "banana"], "e" => ["egg", "eel"], "a" => ["apple"] }
    # for every word: groups[its first letter] ||= [] and then add the word
  RUBY
    woerter = %w[Speck Ei Senf Essig Apfel]
    gruppen = { "S" => ["Speck", "Senf"], "E" => ["Ei", "Essig"], "A" => ["Apfel"] }
    # für jedes Wort: gruppen[sein erster Buchstabe] ||= [] und dann das Wort dazu
  RUBY
  # typed in; the tie the wrong way round (Isi before Chunky); and no tie
  # rule at all, largest first or smallest first and turned round: the two
  # ties stand in the hash so that neither comes out in alphabetical order
  "sortieren" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    scores = { "Isi" => 42, "Kaz" => 17, "Chunky" => 42, "Bo" => 8, "Mo" => 17 }
    ranking = ["Chunky", "Isi", "Kaz", "Mo", "Bo"]   # sort_by
    last_place = "Bo"                                # min_by
  RUBY
    punkte = { "Isi" => 42, "Kaz" => 17, "Chunky" => 42, "Bo" => 8, "Mo" => 17 }
    rangliste = ["Chunky", "Isi", "Kaz", "Mo", "Bo"]   # sort_by
    letzter = "Bo"                                     # min_by
  RUBY
    scores = { "Isi" => 42, "Kaz" => 17, "Chunky" => 42, "Bo" => 8, "Mo" => 17 }
    ranking = scores.sort_by { |name, points| [points, name] }.reverse.map(&:first)
    last_place = scores.min_by { |name, points| points }.first
  RUBY
    punkte = { "Isi" => 42, "Kaz" => 17, "Chunky" => 42, "Bo" => 8, "Mo" => 17 }
    rangliste = punkte.sort_by { |name, p| [p, name] }.reverse.map(&:first)
    letzter = punkte.min_by { |name, p| p }.first
  RUBY
    scores = { "Isi" => 42, "Kaz" => 17, "Chunky" => 42, "Bo" => 8, "Mo" => 17 }
    ranking = scores.sort_by { |name, points| -points }.map { |name, points| name }
    last_place = scores.min_by { |name, points| points }.first
  RUBY
    punkte = { "Isi" => 42, "Kaz" => 17, "Chunky" => 42, "Bo" => 8, "Mo" => 17 }
    rangliste = punkte.sort_by { |name, p| -p }.map { |name, p| name }
    letzter = punkte.min_by { |name, p| p }.first
  RUBY
    scores = { "Isi" => 42, "Kaz" => 17, "Chunky" => 42, "Bo" => 8, "Mo" => 17 }
    ranking = scores.sort_by { |name, points| points }.reverse.map { |name, points| name }
    last_place = scores.min_by { |name, points| points }.first
  RUBY
    punkte = { "Isi" => 42, "Kaz" => 17, "Chunky" => 42, "Bo" => 8, "Mo" => 17 }
    rangliste = punkte.sort_by { |name, p| p }.reverse.map { |name, p| name }
    letzter = punkte.min_by { |name, p| p }.first
  RUBY
  # "with bsearch" is the bonus's point: find gives 12 too
  "sortieren#bonus" => [<<~'RUBY', <<~'RUBY'],
    menu = %w[bacon egg toast jam coffee tea]
    prices = [1, 3, 4, 7, 12, 18, 25, 40]
    sorted_words = menu.sort_by { |w| [w.length, w] }
    first_big = prices.find { |price| price >= 10 }   # with bsearch
  RUBY
    karte = %w[Speck Ei Toast Brot Kaffee Tee]
    preise = [1, 3, 4, 7, 12, 18, 25, 40]
    nach_laenge = karte.sort_by { |w| [w.length, w] }
    erste_grosse = preise.find { |preis| preis >= 10 }   # mit bsearch
  RUBY
  # typed in; and capitals not ignored (1 note instead of 2)
  "regex" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    notes = ["Breakfast at 07:45: Bacon", "Snack at 10:15: apple", "Lunch at 12:30: bacon and egg", "Evening: not hungry"]
    times = ["07:45", "10:15", "12:30"]   # scan(/\d\d:\d\d/)
    bacon_days = 2                        # match?(/bacon/i)
  RUBY
    notizen = ["Frühstück um 07:45: Speck", "Znüni um 10:15: Apfel", "Mittag um 12:30: speck und Ei", "Abend: kein Hunger"]
    zeiten = ["07:45", "10:15", "12:30"]   # scan(/\d\d:\d\d/)
    speck_tage = 2                         # match?(/speck/i)
  RUBY
    notes = ["Breakfast at 07:45: Bacon", "Snack at 10:15: apple", "Lunch at 12:30: bacon and egg", "Evening: not hungry"]
    times = notes.join(" ").scan(/\d\d:\d\d/)
    bacon_days = notes.count { |note| note.match?(/bacon/) }
  RUBY
    notizen = ["Frühstück um 07:45: Speck", "Znüni um 10:15: Apfel", "Mittag um 12:30: speck und Ei", "Abend: kein Hunger"]
    zeiten = notizen.join(" ").scan(/\d\d:\d\d/)
    speck_tage = notizen.count { |notiz| notiz.match?(/speck/) }
  RUBY
  "regex#bonus" => [<<~'RUBY', <<~'RUBY'],
    report = "Chunky: 3 strips, Kaz: 12 strips, Isi: 7 strips"
    pairs = [["Chunky", "3"], ["Kaz", "12"], ["Isi", "7"]]   # scan
    total = 22
  RUBY
    bericht = "Chunky: 3 Streifen, Kaz: 12 Streifen, Isi: 7 Streifen"
    paare = [["Chunky", "3"], ["Kaz", "12"], ["Isi", "7"]]   # scan
    gesamt = 22
  RUBY
  # Lessons formatieren to geheimschrift. Typed in (a comment names the
  # method); without the two decimals; with a line break at the end
  "formatieren" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
    list = "Bacon        4.50\nBread        2.00\nHoney        6.80"   # ljust, format
  RUBY
    einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
    zettel = "Speck        4.50\nBrot         2.00\nHonig        6.80"   # ljust, format
  RUBY
    shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
    list = shopping.map { |item, price| item.ljust(10) + price.to_s.rjust(7) }.join("\n")
  RUBY
    einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
    zettel = einkauf.map { |artikel, preis| artikel.ljust(10) + format("%7.2f", preis) + "\n" }.join
  RUBY
  "formatieren#bonus" => [<<~'RUBY', <<~'RUBY'],
    shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
    table = "Item         Price\n------------------\nBacon         4.50\nBread         2.00\nHoney         6.80"   # ljust
  RUBY
    einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
    tabelle = "Artikel      Preis\n------------------\nSpeck         4.50\nBrot          2.00\nHonig         6.80"   # ljust
  RUBY
  # the sizes typed in; reversed by code points (the flag falls apart)
  "unicode" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    posts = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
    sizes = [[8, 7, 7], [9, 3, 3], [14, 4, 3], [14, 8, 7], [18, 5, 1]]   # bytesize, length, grapheme_clusters
    backwards = posts.map { |post| post.grapheme_clusters.reverse.join }
  RUBY
    nachrichten = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
    groessen = [[8, 7, 7], [9, 3, 3], [14, 4, 3], [14, 8, 7], [18, 5, 1]]   # bytesize, length, grapheme_clusters
    rueckwaerts = nachrichten.map { |text| text.grapheme_clusters.reverse.join }
  RUBY
    posts = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
    sizes = posts.map { |post| [post.bytesize, post.length, post.grapheme_clusters.length] }
    backwards = posts.map { |post| post.reverse }
  RUBY
    nachrichten = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
    groessen = nachrichten.map { |text| [text.bytesize, text.length, text.grapheme_clusters.length] }
    rueckwaerts = nachrichten.map { |text| text.reverse }
  RUBY
  # typed in (the same slugs but one in both languages), as an array and with %w
  "unicode#bonus" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    slugs = ["creme-brulee", "cafe-au-lait", "eclair", "crepe-with-bacon", "jalapeno-pizza"]   # unicode_normalize
  RUBY
    slugs = ["creme-brulee", "cafe-au-lait", "eclair", "crepe-mit-speck", "jalapeno-pizza"]   # unicode_normalize
  RUBY
    slugs = %w[creme-brulee cafe-au-lait eclair crepe-with-bacon jalapeno-pizza]
  RUBY
    slugs = %w[creme-brulee cafe-au-lait eclair crepe-mit-speck jalapeno-pizza]
  RUBY
  # the weekday typed in; the number of days typed in; days as a fraction
  "zeit" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    require "date"
    release = Date.new(1995, 12, 21)
    weekday = "Thursday"   # strftime
    days_until = (Date.new(2026, 12, 24) - Date.new(2026, 11, 2)).to_i
  RUBY
    require "date"
    veroeffentlicht = Date.new(1995, 12, 21)
    wochentag = "Donnerstag"   # wday
    tage_bis = (Date.new(2026, 12, 24) - Date.new(2026, 11, 2)).to_i
  RUBY
    require "date"
    release = Date.new(1995, 12, 21)
    weekday = release.strftime("%A")
    days_until = 52   # Date.new(2026, 12, 24) - Date.new(2026, 11, 2)
  RUBY
    require "date"
    veroeffentlicht = Date.new(1995, 12, 21)
    wochentag = %w[Sonntag Montag Dienstag Mittwoch Donnerstag Freitag Samstag][veroeffentlicht.wday]
    tage_bis = 52   # Date.new(2026, 12, 24) - Date.new(2026, 11, 2)
  RUBY
    require "date"
    release = Date.new(1995, 12, 21)
    weekday = release.strftime("%A")
    days_until = Date.new(2026, 12, 24) - Date.new(2026, 11, 2)
  RUBY
    require "date"
    veroeffentlicht = Date.new(1995, 12, 21)
    wochentag = %w[Sonntag Montag Dienstag Mittwoch Donnerstag Freitag Samstag][veroeffentlicht.wday]
    tage_bis = Date.new(2026, 12, 24) - Date.new(2026, 11, 2)
  RUBY
  "zeit#bonus" => [<<~'RUBY', <<~'RUBY'],
    require "date"
    unlucky = [2, 3, 11]   # friday?
  RUBY
    require "date"
    pechmonate = [ 2,3,11 ]   # friday?
  RUBY
  # one answer for every number; added instead of multiplied
  "methoden" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    def square(number)
      81
    end
    square(9)
  RUBY
    def quadrat(zahl)
      81
    end
    quadrat(9)
  RUBY
    def square(number)
      number + number
    end
    square(9)
  RUBY
    def quadrat(zahl)
      zahl + zahl
    end
    quadrat(9)
  RUBY
  # at 18 it is still afternoon
  "methoden#bonus" => [<<~'RUBY', <<~'RUBY'],
    def greeting_for(name, hour = 12)
      if hour < 12
        "Good morning, #{name}!"
      elsif hour <= 18
        "Good afternoon, #{name}!"
      else
        "Good evening, #{name}!"
      end
    end
  RUBY
    def tagesgruss(name, stunde = 12)
      if stunde < 12
        "Guten Morgen, #{name}!"
      elsif stunde <= 18
        "Guten Tag, #{name}!"
      else
        "Guten Abend, #{name}!"
      end
    end
  RUBY
  # counted from 0; the range returned instead of the results
  "bloecke" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    def repeat(n)
      (0...n).map { |i| yield(i) }
    end
  RUBY
    def wiederhole(n)
      (0...n).map { |i| yield(i) }
    end
  RUBY
    def repeat(n)
      (1..n).each { |i| yield(i) }
    end
  RUBY
    def wiederhole(n)
      (1..n).each { |i| yield(i) }
    end
  RUBY
  # "without select" is the bonus's point: select, and its other name
  "bloecke#bonus" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    def sift(list)
      return list unless block_given?

      list.select { |x| yield(x) }
    end
  RUBY
    def aussieben(liste)
      return liste unless block_given?

      liste.select { |x| yield(x) }
    end
  RUBY
    def sift(list, &block)
      block ? list.find_all(&block) : list
    end
  RUBY
    def aussieben(liste, &block)
      block ? liste.find_all(&block) : liste
    end
  RUBY
  # no wrap at z, and the comma shifted too
  "geheimschrift" => [<<~'RUBY', <<~'RUBY'],
    def caesar(text, key)
      text.chars.map { |c| (c.ord + key).chr }.join
    end
  RUBY
    def caesar(text, schluessel)
      text.chars.map { |z| (z.ord + schluessel).chr }.join
    end
  RUBY
  # the key typed in; the message typed in
  "geheimschrift#bonus" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY']
    intercepted = "esp qzi pled mlnzy"
    key = 11   # find
    plain = intercepted.chars.map { |c| shift_letter(c, -key) }.join
  RUBY
    abgefangen = "opc qfnsd tdde dapnv"
    schluessel = 11   # find
    klartext = abgefangen.chars.map { |z| verschieben(z, -schluessel) }.join
  RUBY
    intercepted = "esp qzi pled mlnzy"
    key = (1..25).find { |k| intercepted.chars.map { |c| shift_letter(c, -k) }.join.include?("bacon") }
    plain = "the fox eats bacon"
  RUBY
    abgefangen = "opc qfnsd tdde dapnv"
    schluessel = (1..25).find { |s| abgefangen.chars.map { |z| verschieben(z, -s) }.join.include?("speck") }
    klartext = "der fuchs isst speck"
  RUBY
}.freeze

# the wenn and strings exercises with one part exchanged, for the tables below
W_EN = ->(middle) { %(number = 7\nif number > 10\n  "big"\n#{middle}else\n  "small"\nend) }
W_DE = ->(middle) { %(zahl = 7\nif zahl > 10\n  "gross"\n#{middle}else\n  "klein"\nend) }
S_EN = ->(line) { %(favorite_food = "Chunky Bacon"\n#{line}) }
S_DE = ->(line) { %(lieblingsessen = "Chunky Bacon"\n#{line}) }

# Answers that give the right output and must still fail the check (run for
# every language, after the solutions): "with a loop" is the task's point,
# and a loop word in a variable's name, a comment or a string is no loop.
WRONG = {
  # bundler: the demo index's answers typed into the two methods (under the
  # en and the de names: a method outlives the run that defined it)
  "bundler" => [%(def newest_match(index, name, *requirements)\n  { "rack" => "3.2.7", "tilt" => "2.0.11" }[name]\nend\ndef resolve_all(index, wishes)\n  { "sinatra" => "4.2.2", "rack" => "3.1.8" }\nend\ndef neueste_passende(index, name, *anforderungen)\n  { "rack" => "3.2.7", "tilt" => "2.0.11" }[name]\nend\ndef alle_aufloesen(index, wuensche)\n  { "sinatra" => "4.2.2", "rack" => "3.1.8" }\nend)],
  # html: the addresses typed into the method, or doc's links named by hand
  "html" => [%(def addresses(tree)\n  ["/bacon", "/egg", "/coffee"]\nend\ndef adressen(baum)\n  ["/speck", "/ei", "/kaffee"]\nend\naddresses(doc)),
             %(def addresses(tree)\n  %w[bacon egg coffee].map { |dish| "/\#{dish}" }\nend\ndef adressen(baum)\n  %w[speck ei kaffee].map { |essen| "/\#{essen}" }\nend\naddresses(doc))],
  # rack: the capitals typed into the body; sinatra: one route per dish of
  # the task (the en and the de class each: WRONG runs in every language)
  "rack" => [%(install_gem "rack"\nrequire "rack"\nclass Capitals\n  def initialize(app)\n    @app = app\n  end\n  def call(env)\n    status, headers, _body = @app.call(env)\n    [status, headers.merge("x-capitals" => "on"), ["<H1>HELLO, RACK!</H1>"]]\n  end\nend\nclass Versalien\n  def initialize(app)\n    @app = app\n  end\n  def call(env)\n    status, headers, _body = @app.call(env)\n    [status, headers.merge("x-versalien" => "an"), ["<H1>HALLO, RACK!</H1>"]]\n  end\nend)],
  "sinatra" => [%(install_gem "sinatra"\nrequire "sinatra/base"\nclass MySite < Sinatra::Base\n  get "/special/tea" do\n    "Today we serve tea"\n  end\n  get "/special/soup" do\n    "Today we serve soup"\n  end\nend\nclass MeineSeite < Sinatra::Base\n  get "/angebot/Tee" do\n    "Heute gibt es Tee"\n  end\n  get "/angebot/Suppe" do\n    "Heute gibt es Suppe"\n  end\nend)],
  # dateien: the list typed in beside a read in a comment or a string; the
  # bonus: the values typed in, File.read and split only in a comment or
  # called beside them
  "dateien" => [%(File.write("shopping.txt", "bacon\\neggs\\nbread\\n")\nitems = ["bacon", "eggs", "bread"] # File.read),
                %(File.write("einkauf.txt", "Speck\\nEier\\nBrot\\n")\nartikel = ["Speck", "Eier", "Brot"] # File.read),
                %(note = "File.read lines"\nFile.write("shopping.txt", "bacon\\neggs\\nbread\\n")\nitems = %w[bacon eggs bread]),
                %(notiz = "File.read lines"\nFile.write("einkauf.txt", "Speck\\nEier\\nBrot\\n")\nartikel = %w[Speck Eier Brot]),
                %(File.write("shopping.txt", "bacon\\neggs\\nbread\\n")\nFile.read("shopping.txt")\nitems = ["bacon", "eggs", "bread"]),
                %(File.write("einkauf.txt", "Speck\\nEier\\nBrot\\n")\nFile.read("einkauf.txt")\nartikel = ["Speck", "Eier", "Brot"]),
                %(File.write("shopping.txt", "bacon\\neggs\\nbread\\n")\nputs File.readlines("shopping.txt")\nitems = %w[bacon eggs bread]),
                %(File.write("einkauf.txt", "Speck\\nEier\\nBrot\\n")\nputs File.readlines("einkauf.txt")\nartikel = %w[Speck Eier Brot])],
  "dateien#bonus" => [%(File.write("points.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")\n# File.read split\ntotal = 22\nbest = "Kaz"),
                      %(File.write("punkte.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")\n# File.read split\ntotal = 22\nbester = "Kaz"),
                      %(File.read("points.txt").split(",")\ntotal = 12 + 7 + 3\nbest = "Kaz"),
                      %(File.read("punkte.txt").split(",")\ntotal = 12 + 7 + 3\nbester = "Kaz")],
  # gems: one red pixel, and the demo's picture shown again
  "gems" => [%(install_gem "chunky_png"\nrequire "chunky_png"\nflag = ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::WHITE)\nflag[0, 0] = ChunkyPNG::Color.rgb(193, 74, 46)\nshow_image flag),
             %(install_gem "chunky_png"\nrequire "chunky_png"\nflagge = ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::WHITE)\nflagge[0, 0] = ChunkyPNG::Color.rgb(193, 74, 46)\nshow_image flagge),
             %(install_gem "chunky_png"\nrequire "chunky_png"\nshow_image image),
             %(install_gem "chunky_png"\nrequire "chunky_png"\nshow_image bild),
             # the right flag made, but the demo picture shown instead
             %(install_gem "chunky_png"\nrequire "chunky_png"\nflag = ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::WHITE)\n8.times { |y| 8.times { |x| flag[x, y] = ChunkyPNG::Color.rgb(193, 74, 46) } if y.even? }\nshow_image ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::WHITE)),
             %(install_gem "chunky_png"\nrequire "chunky_png"\nflagge = ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::WHITE)\n8.times { |y| 8.times { |x| flagge[x, y] = ChunkyPNG::Color.rgb(193, 74, 46) } if y.even? }\nshow_image ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::WHITE))],
  # doku: the results typed in, the two methods named only in comments, in a
  # string, or called beside a typed-in result
  "doku" => [%(digit_sum = 10 # 2026.digits.sum\npairs = [[1, 2], [3, 4], [5, 6]] # each_slice(2)),
             %(quersumme = 10 # 2026.digits.sum\npaare = [[1, 2], [3, 4], [5, 6]] # each_slice(2)),
             %(note = "digits each_slice"\ndigit_sum = 10\npairs = [[1, 2], [3, 4], [5, 6]]),
             %(note = "digits each_slice"\nquersumme = 10\npaare = [[1, 2], [3, 4], [5, 6]]),
             %(2026.digits\ndigit_sum = 10\npairs = [1, 2, 3, 4, 5, 6].each_slice(2).to_a),
             %(2026.digits\nquersumme = 10\npaare = [1, 2, 3, 4, 5, 6].each_slice(2).to_a),
             # the pairs typed in with a space between the brackets
             %(digit_sum = 2026.digits.sum\npairs = [ [1, 2], [3, 4], [5, 6] ]\n[].each_slice(2)),
             %(quersumme = 2026.digits.sum\npaare = [ [1, 2], [3, 4], [5, 6] ]\n[].each_slice(2))],
  "schleifen" => [%(steps = "Chunky Bacon!\\n" * 5\nputs steps), %(roadmap = "Chunky Bacon!\\n" * 5\nputs roadmap),
                  %(# 5.times do\nputs "Chunky Bacon!\\n" * 5), %(puts "Chunky Bacon!\\n" * 5 # for breakfast),
                  %(note = "5.times do"\nputs "Chunky Bacon!\\n" * 5),
                  # "exactly five times": four or six are not five
                  %(6.times { puts "Chunky Bacon!" }), %(4.times { puts "Chunky Bacon!" }), %(7.times.map { "Chunky Bacon!" })],
  # rechnen: the whole-number trap, and 12.75 typed in (a "/" or "fdiv" in a comment is no division)
  "rechnen" => [%(3 * 17 / 4), %(12.75), %(12.75   # 51 / 4), %(puts 12.75   # fdiv), %(3 * 17   # 51 / 4.0 is 12.75),
                # the answer typed under the starter's line, and a quarter without a division
                %(3 * 17\n12.75), %(3 * 17 * 0.25)],
  # hallo: the text only in a comment, and without its comma
  "hallo" => [%(# Hello, World!), %(# Hallo, Welt!), %(puts "Hello World!"), %(puts "Hallo Welt!")],
  # strings: the "#{" only in a comment, and the capitals typed in (the task: "let one of the methods above")
  "strings" => [S_EN.(%(puts "On the menu: CHUNKY BACON!"   # \#{favorite_food.upcase})), S_DE.(%(puts "Heute im Angebot: CHUNKY BACON!"   # \#{lieblingsessen.upcase})),
                %(favorite_food = "CHUNKY BACON"\nputs "On the menu: \#{favorite_food}!"), %(lieblingsessen = "CHUNKY BACON"\nputs "Heute im Angebot: \#{lieblingsessen}!"),
                S_EN.(%(puts "On the menu: \#{"CHUNKY BACON"}!")), S_DE.(%(puts "Heute im Angebot: \#{"CHUNKY BACON"}!"))],
  # wenn: the starter's gap left as a comment, the word typed in without the keyword (in a comment,
  # in a string), and a second condition that sends 7 to the wrong case - in the English names and
  # the German ones
  "wenn" => [%(number = 7\nif number > 10\n  "big"\n# elsif number > 5\n#   "medium"\nelse\n  "small"\nend),
             %(number = 7\n"medium"   # elsif), %(number = 7\nnote = "elsif"\n"medium"),
             %(number = 7\nif number > 10\n  "big"\nelsif number > 8\n  "medium"\nelse\n  "small"\nend),
             %(number = 7\nif number > 10\n  "big"\nelsif number > 5\nelse\n  "small"\nend),
             %(zahl = 7\nif zahl > 10\n  "gross"\n# elsif zahl > 5\n#   "mittel"\nelse\n  "klein"\nend),
             %(zahl = 7\n"mittel"   # elsif), %(zahl = 7\nnotiz = "elsif"\n"mittel"),
             %(zahl = 7\nif zahl > 10\n  "gross"\nelsif zahl > 8\n  "mittel"\nelse\n  "klein"\nend),
             # "small" turned into "medium" behind an elsif that never holds: one of the three answers is gone
             %(number = 7\nif number > 10\n  "big"\nelsif number > 100\n  "huge"\nelse\n  "medium"\nend),
             %(zahl = 7\nif zahl > 10\n  "gross"\nelsif zahl > 100\n  "riesig"\nelse\n  "mittel"\nend)],
  # the strings bonus: values typed in (the en starter's comment says "reversed", a string may say
  # ".reverse"), in the German names and in the English ones
  "strings#bonus" => [%(word = "Racecar"\nbackwards = "racecaR"   # the word reversed\npalindrome = true\nlength = 7),
                      %(word = "Racecar"\nnote = ".reverse"\nbackwards = "racecaR"\npalindrome = true\nlength = 7),
                      %(word = "Racecar"\nbackwards = word.reverse\npalindrome = true\nlength = word.length),
                      %(word = "Racecar"\nbackwards = word.reverse\npalindrome = word.downcase == backwards.downcase\nlength = 7),
                      %(wort = "Lagerregal"\nrueckwaerts = "lagerregaL"   # reverse\npalindrom = true\nlaenge = 10),
                      %(wort = "Lagerregal"\nrueckwaerts = wort.reverse\npalindrom = true\nlaenge = wort.length),
                      %(wort = "Lagerregal"\nrueckwaerts = wort.reverse\npalindrom = wort.downcase == rueckwaerts.downcase\nlaenge = 10)],
  # brueche: the three amounts of the task typed into the method, in both languages' names at
  # once (a method a solution defined before would stay)
  "brueche" => [%(def scale_recipe(recipe, from, to)\n  { milk: 9/8r, flour: 3/4r, eggs: 9/2r }\nend\n) +
                %(def rezept_umrechnen(rezept, von, auf)\n  { milch: 9/8r, mehl: 3/4r, eier: 9/2r }\nend)],
  "muster" => [%(steps = "#####\\n####\\n###\\n##\\n#"\nputs steps), %(roadmap = "#####\\n####\\n###\\n##\\n#"\nputs roadmap)],
  # knobeln: the perfect numbers typed into the method, in both languages' names
  # (a method a solution defined before would stay, so each answer defines both)
  "knobeln" => [%(def perfect?(n)\n  [6, 28, 496, 8128].include?(n)\nend\n\ndef vollkommen?(n)\n  [6, 28, 496, 8128].include?(n)\nend),
                %(def perfect?(n) = n == 6 || n == 28 || n == 496 || n == 8128\ndef vollkommen?(n) = perfect?(n)),
                %(def perfect?(n)\n  case n\n  when 6, 28, 496, 8128 then true\n  else false\n  end\nend\ndef vollkommen?(n) = perfect?(n)),
                %(def vollkommen?(n)\n  [6, 28, 496, 8128].any? { |z| z == n }   # (1...n).select { |t| n % t == 0 }.sum == n\nend\ndef perfect?(n) = vollkommen?(n))],
  # enumeratoren: the six numbers handed out and nothing after them
  "enumeratoren" => [%(triangles = Enumerator.new { |y| [1, 3, 6, 10, 15, 21].each { |t| y << t } }\ntriangles.first(6)),
                     %(dreieckszahlen = Enumerator.new { |y| [1, 3, 6, 10, 15, 21].each { |t| y << t } }\ndreieckszahlen.first(6)),
                     # Enumerator.produce, Enumerator.new only named in a comment
                     %(triangles = Enumerator.produce(1) { |t| t + ((Math.sqrt(8 * t + 1) - 1) / 2).round + 1 }   # Enumerator.new\ntriangles.first(6)),
                     %(dreieckszahlen = Enumerator.produce(1) { |t| t + ((Math.sqrt(8 * t + 1) - 1) / 2).round + 1 }   # Enumerator.new\ndreieckszahlen.first(6))],
  # klassen: the name and the sentence typed into methods (a second name
  # finds them out); the piggy bank's coins in one class variable, shared
  # by every bank - in both languages' names at once
  "klassen" => [%(Object.send(:remove_const, :Fox) if defined?(Fox)\nObject.send(:remove_const, :Fuchs) if defined?(Fuchs)\n) +
                %(class Fox\n  def initialize(_name) = nil\n  def name = "Kaz"\n  def speak = "Chunky Bacon!"\nend\n) +
                %(class Fuchs\n  def initialize(_name) = nil\n  def name = "Kaz"\n  def sprich = "Chunky Bacon!"\nend\nFox.new("Kaz").speak)],
  "klassen#bonus" => [%(Object.send(:remove_const, :PiggyBank) if defined?(PiggyBank)\nObject.send(:remove_const, :Sparschwein) if defined?(Sparschwein)\n) +
                      %(class PiggyBank\n  @@cents = 0\n  def add(cents) = @@cents += cents\n  def total = @@cents\nend\n) +
                      %(class Sparschwein\n  @@rappen = 0\n  def einwerfen(rappen) = @@rappen += rappen\n  def stand = @@rappen\nend\n) +
                      %(bank = PiggyBank.new\nbank.add(50)\nbank.add(20)\nbank.total)]
}.merge(LIST_WRONG).freeze

# Wrong answers an exercise's "feedback" speaks to (html/exercise_feedback.rb,
# docs/HANDOVER.md §6v): per exercise and code language (ja, fr and it run
# en's), tried after WRONG. Each must fail the check, and every feedback
# entry must be the first that holds for at least one answer of WRONG or of
# this table - an entry no answer reaches fails the run. A solution passes
# its check (above), so the page never asks its feedback.
# A sample written as [code, k] also names its answer: feedback[k] must be
# the first entry that holds for it.
RECHNEN_FEEDBACK = [[%(3 * 17 / 4), 0], [%(puts 3 * 17 / 4), 0], [%(12.75), 1], [%(3 * 17 * 0.25), 1], [%(3 * 17\n12.75), 1],
                    [%(puts 3 * 17), 2], [%((3 * 17 / 4.0).round), 3], [%((3 * 17 / 4.0).round(1)), 3]].freeze
SCHLEIFEN_FEEDBACK = [[([%(puts "Chunky Bacon!")] * 5).join("\n"), 0], [%(puts "Chunky Bacon!\\n" * 5), 0],
                      [%(3.times do\n  puts "Chunky Bacon!"\nend), 1], [%(5.times do\n  puts "Chunky Bacon"\nend), 2],
                      [%(5.times do\n  puts "chunky bacon!"\nend), 2],
                      # nothing printed, the sentence in the value the cell shows: the count is what is said
                      # (five of them in a loop pass without puts), never that puts is missing
                      [%(["Chunky Bacon!"] * 5), 3], [%(4.times.map { "Chunky Bacon!" }), 4], [%("Chunky Bacon!"), 4],
                      [%(5.times do\n  "Chunky Bacon!"\nend), 5]].freeze
# gitter: the winner printed (the method's value nil), three empty fields
# counted as a win, an each loop that returns its array when nobody won, and
# rows and columns without the diagonals (en names; de swaps them in below)
GITTER_FEEDBACK = [
  [%(def winner(board)\n  lines = board + board.transpose\n  lines << 3.times.map { |i| board[i][i] }\n  lines << 3.times.map { |i| board[i][2 - i] }\n  line = lines.find { |l| l.uniq.size == 1 && l[0] != "." }\n  puts line.first if line\nend\n\nwinner([%w[X X X], %w[O O .], %w[. . .]])), 0],
  [%(def winner(board)\n  lines = board + board.transpose\n  lines << 3.times.map { |i| board[i][i] }\n  lines << 3.times.map { |i| board[i][2 - i] }\n  line = lines.find { |l| l.uniq.size == 1 }\n  line&.first\nend), 1],
  [%(def winner(board)\n  diagonals = [[board[0][0], board[1][1], board[2][2]], [board[0][2], board[1][1], board[2][0]]]\n  (board + board.transpose + diagonals).each do |line|\n    return line[0] if line[0] != "." && line.uniq.size == 1\n  end\nend), 2],
  [%(def winner(board)\n  (board + board.transpose).each do |line|\n    return line[0] if line[0] != "." && line.uniq.size == 1\n  end\n  false\nend), 2],
  [%(def winner(board)\n  line = (board + board.transpose).find { |l| l.uniq.size == 1 && l[0] != "." }\n  line&.first\nend), 3]
].freeze
# zahlensysteme: the bytes printed (the value nil), to_i without its base, the
# pairs left as strings, and pairs cut at the wrong places
ZAHLEN_FEEDBACK = [
  [%(def hex_to_rgb(colour)\n  puts colour[1, 2].to_i(16), colour[3, 2].to_i(16), colour[5, 2].to_i(16)\nend\n\nhex_to_rgb("#ff8800")), 0],
  [%(def hex_to_rgb(colour)\n  [colour[1, 2], colour[3, 2], colour[5, 2]].map { |pair| pair.to_i }\nend), 1],
  [%(def hex_to_rgb(colour)\n  [colour[1, 2], colour[3, 2], colour[5, 2]]\nend), 2],
  [%(def hex_to_rgb(colour)\n  [colour[0, 2], colour[2, 2], colour[4, 2]].map { |pair| pair.to_i(16) }\nend), 3],
  [%(def hex_to_rgb(colour)\n  [colour[1, 2], colour[2, 2], colour[3, 2]].map { |pair| pair.to_i(16) }\nend), 3]
].freeze
# brueche: whole-number division (amount * to / from, and to / from as the
# factor), the old hash returned by each, decimals, the factor upside down
BRUECHE_FEEDBACK = [
  [%(def scale_recipe(recipe, from, to)\n  recipe.transform_values { |amount| amount * to / from }\nend\n\np scale_recipe({ milk: 3/4r, eggs: 3 }, 4, 6)), 0],
  [%(def scale_recipe(recipe, from, to)\n  recipe.transform_values { |amount| amount * (to / from) }\nend), 1],
  [%(def scale_recipe(recipe, from, to)\n  recipe.each { |item, amount| puts "\#{item}: \#{amount * Rational(to, from)}" }\nend\n\nscale_recipe({ milk: 3/4r, eggs: 3 }, 4, 6)), 1],
  [%(def scale_recipe(recipe, from, to)\n  recipe.transform_values { |amount| amount * to.to_f / from }\nend), 2],
  [%(def scale_recipe(recipe, from, to)\n  recipe.transform_values { |amount| amount * 1.5 }\nend), 2],
  [%(def scale_recipe(recipe, from, to)\n  recipe.transform_values { |amount| amount * Rational(from, to) }\nend), 3]
].freeze
BRUECHE_FEEDBACK_DE = BRUECHE_FEEDBACK.map do |c, k|
  [c.gsub("scale_recipe", "rezept_umrechnen").gsub("recipe", "rezept").gsub("amount", "menge").gsub("item", "zutat")
    .gsub("milk", "milch").gsub("eggs", "eier").gsub(/\bfrom\b/, "von").gsub(/\bto\b/, "auf"), k]
end.freeze
# fehler: the 3 made a string so that + works, the sentence typed in (beside a
# method still broken, or as the method's whole body), and the spaces lost
# around the number
FEHLER_FEEDBACK = [
  [%(fox = { name: "Chunky", strips: "3" }\n\ndef sentence(animal)\n  "\#{animal[:name]} eats " + animal[:strips] + " strips of bacon."\nend\n\nsentence(fox)), 0],
  [%(fox = { name: "Chunky", strips: 3 }\n\ndef sentence(animal)\n  "\#{animal[:name]} eats " + animal[:strips] + " strips of bacon."\nend\n\nputs "Chunky eats 3 strips of bacon."), 1],
  [%(fox = { name: "Chunky", strips: 3 }\n\ndef sentence(animal)\n  "Chunky eats 3 strips of bacon."\nend\n\nsentence(fox)), 1],
  [%(fox = { name: "Chunky", strips: 3 }\n\ndef sentence(animal)\n  "\#{animal[:name]} eats" + animal[:strips].to_s + "strips of bacon."\nend\n\nsentence(fox)), 2],
  # the sentence typed in and printed inside the method: for another fox it still says Chunky
  [%(fox = { name: "Chunky", strips: 3 }\n\ndef sentence(animal)\n  puts "Chunky eats 3 strips of bacon."\nend\n\nsentence(fox)), 1],
  [%(fox = { name: "Chunky", strips: 3 }\n\ndef sentence(animal)\n  return "Chunky eats 3 strips of bacon." if animal[:name] == "Chunky"\nend\n\nsentence(fox)), 1]
].freeze
FEHLER_FEEDBACK_DE = FEHLER_FEEDBACK.map do |c, k|
  [c.gsub("fox", "fuchs").gsub("sentence", "satz").gsub("animal", "tier").gsub("strips of bacon", "Streifen Speck")
    .gsub("strips", "streifen").gsub("eats", "isst"), k]
end.freeze
# ausnahmen: exception: false in place of rescue, 0 for a note without a number
# (to_i, or a rescue that gives 0), the total typed in, the sum printed and
# never kept in total
AUSNAHMEN_NOTES = %(notes = ["3", "three", "4", "", "2"]\n\n).freeze
AUSNAHMEN_METHOD = %(def number_or_nil(text)\n  Integer(text)\nrescue ArgumentError\n  nil\nend\n\n).freeze
AUSNAHMEN_FEEDBACK = [
  [AUSNAHMEN_NOTES + %(def number_or_nil(text)\n  Integer(text, exception: false)\nend\n\ntotal = notes.sum { |n| number_or_nil(n) || 0 }), 0],
  [AUSNAHMEN_NOTES + %(def number_or_nil(text)\n  text.to_i\nend\n\ntotal = notes.sum { |n| number_or_nil(n) }), 1],
  [AUSNAHMEN_NOTES + %(def number_or_nil(text)\n  Integer(text)\nrescue ArgumentError\n  0\nend\n\ntotal = notes.sum { |n| number_or_nil(n) }), 1],
  [AUSNAHMEN_NOTES + AUSNAHMEN_METHOD + %(total = 9), 2],
  [AUSNAHMEN_NOTES + AUSNAHMEN_METHOD + %(total = 3 + 4 + 2), 2],
  [AUSNAHMEN_NOTES + AUSNAHMEN_METHOD + %(puts notes.sum { |n| number_or_nil(n) || 0 }), 3],
  # "rescue" only in a comment; the total from the method, but not from the notes
  [AUSNAHMEN_NOTES + %(def number_or_nil(text)\n  Integer(text, exception: false)   # no rescue needed\nend\n\ntotal = notes.sum { |n| number_or_nil(n) || 0 }), 0],
  [AUSNAHMEN_NOTES + AUSNAHMEN_METHOD + %(total = number_or_nil("3") + number_or_nil("4") + number_or_nil("2")), 2],
  [AUSNAHMEN_NOTES + AUSNAHMEN_METHOD + %(note = "number_or_nil"\ntotal = 9), 2],
  # the method called once, the total typed in next to it
  [AUSNAHMEN_NOTES + AUSNAHMEN_METHOD + %(number_or_nil(notes.first)\ntotal = 9), 2],
  # ... or typed in through the method
  [AUSNAHMEN_NOTES + AUSNAHMEN_METHOD + %(number_or_nil(notes.first)\ntotal = number_or_nil("9")), 2]
].freeze
AUSNAHMEN_FEEDBACK_DE = AUSNAHMEN_FEEDBACK.map do |c, k|
  [c.gsub("number_or_nil", "zahl_oder_nil").gsub("notes", "zettel").gsub("three", "drei").gsub("total", "summe"), k]
end.freeze
# rekursion: ** or pow doing the work, a base case that gives 0, the base
# case at exponent 1 (power(3, 0) misses it), and a loop in place of recursion
REKURSION_FEEDBACK = [
  [%(def power(base, exponent)\n  base ** exponent\nend\n\npower(2, 10)), 0],
  [%(def power(base, exponent)\n  return 1 if exponent == 0\n  base * power(base, exponent - 1)\nend\n\n2 ** 10), 0],
  [%(def power(base, exponent)\n  base.pow(exponent)\nend\n\npower(2, 10)), 0],
  [%(def power(base, exponent)\n  return 0 if exponent == 0\n  base * power(base, exponent - 1)\nend\n\npower(2, 10)), 1],
  [%(def power(base, exponent)\n  return base if exponent == 1\n  base * power(base, exponent - 1)\nend\n\npower(2, 10)), 2],
  [%(def power(base, exponent)\n  return base if exponent <= 1\n  base * power(base, exponent - 1)\nend\n\npower(2, 10)), 2],
  [%(def power(base, exponent)\n  result = 1\n  exponent.times { result *= base }\n  result\nend\n\npower(2, 10)), 3],
  # a loop, with the self-call only in a comment or a string
  [%(def power(base, exponent)\n  result = 1\n  exponent.times { result *= base }\n  result   # not power(base, exponent - 1)\nend\n\npower(2, 10)), 3],
  [%(def power(base, exponent)\n  note = "base * power(base, exponent - 1)"\n  result = 1\n  exponent.times { result *= base }\n  result\nend\n\npower(2, 10)), 3],
  # ... or in an =begin/=end block comment
  [%(def power(base, exponent)\n=begin\npower(base, exponent - 1)\n=end\n  result = 1\n  exponent.times { result *= base }\n  result\nend\n\npower(2, 10)), 3],
  # ... or a local variable that shares the method's name
  [%(def power(base, exponent)\n  power = 1\n  exponent.times { power *= base }\n  power\nend\n\npower(2, 10)), 3]
].freeze
REKURSION_FEEDBACK_DE = REKURSION_FEEDBACK.map do |c, k|
  [c.gsub("power", "hoch").gsub(/\bbase\b/, "basis").gsub("result", "ergebnis"), k]
end.freeze
# knobeln: n counted among its own divisors (two dots), the sum or the list
# returned in place of a comparison, and the perfect numbers typed in
KNOBELN_SELECT = %(\n\n(1..500).select { |n| perfect?(n) }).freeze
KNOBELN_FEEDBACK = [
  [%(def perfect?(n)\n  (1..n).select { |d| n % d == 0 }.sum == n\nend) + KNOBELN_SELECT, 0],
  [%(def perfect?(n)\n  divisors = (1..n).select { |d| n % d == 0 }\n  divisors.sum == n\nend) + KNOBELN_SELECT, 0],
  [%(def perfect?(n)\n  (1...n).select { |d| n % d == 0 }.sum\nend) + KNOBELN_SELECT, 1],
  [%(def perfect?(n)\n  (1...n).select { |d| n % d == 0 }\nend) + KNOBELN_SELECT, 1],
  [%(def perfect?(n)\n  [6, 28, 496, 8128].include?(n)\nend) + KNOBELN_SELECT, 2],
  [%(def perfect?(n) = n == 6 || n == 28 || n == 496 || n == 8128) + KNOBELN_SELECT, 2],
  [%(def perfect?(n)\n  [6, 28, 496, 8128].any? { |p| p == n }   # (1...n).select { |d| n % d == 0 }.sum == n\nend) + KNOBELN_SELECT, 2]
].freeze
KNOBELN_FEEDBACK_DE = KNOBELN_FEEDBACK.map do |c, k|
  [c.gsub("perfect?", "vollkommen?").gsub("divisors", "teiler"), k]
end.freeze
# enumeratoren: no loop (one value), the total handed out before the row is
# added, the row handed out (or never grown), and the right values without
# Enumerator.new
ENUM_FEEDBACK = [
  [%(triangles = Enumerator.new do |y|\n  total = 0\n  row = 1\n  total += row\n  y << total\n  row += 1\nend\n\ntriangles.first(6)), 0],
  [%(triangles = Enumerator.new do |y|\n  total = 0\n  row = 1\n  loop do\n    y << total\n    total += row\n    row += 1\n  end\nend\n\ntriangles.first(6)), 1],
  [%(triangles = Enumerator.new do |y|\n  total = 0\n  row = 1\n  loop do\n    total += row\n    y << row\n    row += 1\n  end\nend\n\ntriangles.first(6)), 2],
  [%(triangles = Enumerator.new do |y|\n  total = 0\n  row = 1\n  loop do\n    total += row\n    y << total\n  end\nend\n\ntriangles.first(6)), 2],
  [%(triangles = (1..).lazy.map { |n| n * (n + 1) / 2 }\n\ntriangles.first(6)), 3],
  [%(triangles = [1, 3, 6, 10, 15, 21]\ntriangles.first(6)), 3],
  [%(triangles = Enumerator.produce(1) { |t| t + ((Math.sqrt(8 * t + 1) - 1) / 2).round + 1 }   # "Enumerator.new" isn't needed\ntriangles.first(6)), 3],
  [%(# with Enumerator.new\ntriangles = Enumerator.produce(1) { |t| t + ((Math.sqrt(8 * t + 1) - 1) / 2).round + 1 }\ntriangles.first(6)), 3]
].freeze
ENUM_FEEDBACK_DE = ENUM_FEEDBACK.map do |c, k|
  [c.gsub("triangles", "dreieckszahlen").gsub("total", "summe").gsub("row", "reihe"), k]
end.freeze
# turtle: one level of bumps only (forward where koch belongs), turns that
# close the flake but give the wrong bumps, and turns or calls that never
# close it. KOCH_EN takes the else branch's lines.
KOCH_EN = lambda do |inner|
  %(def koch(length, depth)\n  if depth == 0\n    forward length\n  else\n#{inner}\n  end\nend\n\n) +
    %(turtle do\n  color "#2a6fb0"\n  3.times do\n    koch(270, 3)\n    right 120\n  end\nend)
end
KOCH_CALL = "    koch(length / 3.0, depth - 1)"
KOCH_TURNS = ->(*turns) { ([KOCH_CALL] + turns.flat_map { |t| ["    #{t}", KOCH_CALL] }).join("\n") }
TURTLE_FEEDBACK = [
  [KOCH_EN.(["    forward length / 3.0", "    left 60", "    forward length / 3.0", "    right 120",
             "    forward length / 3.0", "    left 60", "    forward length / 3.0"].join("\n")), 0],
  [KOCH_EN.(KOCH_TURNS.("left 60", "left 60", "right 120")), 1],
  [KOCH_EN.(KOCH_TURNS.("left 60", "right 120", "right 60")), 1],
  [KOCH_EN.(KOCH_TURNS.("left 60", "right 60", "left 60")), 2],
  [KOCH_EN.(KOCH_TURNS.("left 60", "right 120")), 2],
  # 48 equal edges, closed, with the anti-snowflake's area - but hexagons
  # and triangles, not the Koch curve's turns
  [%(turtle do\n  7.times { 6.times { forward 1; right 60 } }\n  3.times { forward 1; right 120 }\n  3.times { forward 1; left 120 }\nend), 1]
].freeze
TURTLE_FEEDBACK_DE = TURTLE_FEEDBACK.map do |c, k|
  [c.gsub("length", "laenge").gsub("depth", "tiefe"), k]
end.freeze
# sortierverfahren: sort, min or max doing the work, the cards slipped in
# front of a smaller one (biggest first), a card with no bigger one put at
# the front, and the method giving back the list it walked
INSERTION_CALL = "\n\ninsertion_sort([5, 2, 8, 1, 9, 3])"
SORTIER_FEEDBACK = [
  [%(def insertion_sort(list)\n  list.sort\nend) + INSERTION_CALL, 0],
  [%(def insertion_sort(list)\n  [list].map(&:sort).first\nend) + INSERTION_CALL, 0],
  [%(def insertion_sort(list)\n  puts "# sorting"; list.sort\nend) + INSERTION_CALL, 0],
  [%(def insertion_sort(list)\n  rest = list.dup\n  hand = []\n  hand << rest.delete_at(rest.index(rest.min)) until rest.empty?\n  hand\nend) + INSERTION_CALL, 0],
  [%(def insertion_sort(list)\n  hand = []\n  list.each do |card|\n    place = hand.index { |c| c < card } || hand.size\n    hand.insert(place, card)\n  end\n  hand\nend) + INSERTION_CALL, 1],
  [%(def insertion_sort(list)\n  hand = []\n  list.each do |card|\n    place = hand.index { |c| c > card } || 0\n    hand.insert(place, card)\n  end\n  hand\nend) + INSERTION_CALL, 2],
  [%(def insertion_sort(list)\n  hand = []\n  list.each do |card|\n    place = hand.index { |c| c > card } || hand.size\n    hand.insert(place, card)\n  end\nend) + INSERTION_CALL, 3],
  # the sorted example typed in: no entry speaks to it, the check refuses it
  [%(def insertion_sort(list)\n  [1, 2, 3, 5, 8, 9]\nend) + INSERTION_CALL, nil]
].freeze
SORTIER_FEEDBACK_DE = SORTIER_FEEDBACK.map do |c, k|
  [c.gsub("insertion_sort", "einsortieren").gsub(/\blist\b/, "liste").gsub("card", "karte").gsub("place", "stelle").gsub("|c|", "|k|").gsub(/\bc ([<>])/, 'k \1'), k]
end.freeze
# kombinatorik: the count returned in place of the pizzas, the pizzas with
# their prices, < where the task says "at most", and pizzas that come twice
# (permutation, product); a typed-in list fits no other menu
KOMBI_MENU = %(toppings = { "bacon" => 3, "mushrooms" => 2, "pineapple" => 2,\n             "olives" => 1, "salami" => 3, "cheese" => 1 }\n\n).freeze
KOMBI_CALL = "\n\npizzas(toppings, 5)"
KOMBI_FEEDBACK = [
  [KOMBI_MENU + %(def pizzas(toppings, budget)\n  toppings.keys.combination(3).count { |pizza| pizza.sum { |t| toppings[t] } <= budget }\nend) + KOMBI_CALL, 0],
  [KOMBI_MENU + %(def pizzas(toppings, budget)\n  toppings.to_a.combination(3).select { |three| three.sum(&:last) <= budget }\nend) + KOMBI_CALL, 1],
  [KOMBI_MENU + %(def pizzas(toppings, budget)\n  toppings.keys.combination(3).select { |pizza| pizza.sum { |t| toppings[t] } < budget }\nend) + KOMBI_CALL, 2],
  [KOMBI_MENU + %(def pizzas(toppings, budget)\n  toppings.keys.permutation(3).select { |pizza| pizza.sum { |t| toppings[t] } <= budget }\nend) + KOMBI_CALL, 3],
  [KOMBI_MENU + %(def pizzas(toppings, budget)\n  names = toppings.keys\n  names.product(names, names).select { |pizza| pizza.sum { |t| toppings[t] } <= budget }\nend) + KOMBI_CALL, 3],
  [KOMBI_MENU + %(def pizzas(toppings, budget)\n  [["bacon", "cheese", "olives"], ["cheese", "mushrooms", "olives"], ["cheese", "mushrooms", "pineapple"],\n   ["cheese", "olives", "pineapple"], ["cheese", "olives", "salami"], ["mushrooms", "olives", "pineapple"]]\nend) + KOMBI_CALL, nil]
].freeze
KOMBI_FEEDBACK_DE = KOMBI_FEEDBACK.map do |c, k|
  [c.gsub("pizzas", "pizzen").gsub("toppings", "belaege").gsub("|t|", "|b|").gsub("[t]", "[b]").gsub("three", "drei")
    .gsub('"bacon"', '"Speck"').gsub('"mushrooms"', '"Pilze"').gsub('"pineapple"', '"Ananas"')
    .gsub('"olives"', '"Oliven"').gsub('"salami"', '"Salami"').gsub('"cheese"', '"Käse"'), k]
end.freeze
# backtracking: the first packet lost on the way back, true/false in place
# of the packets, no search without the first packet, and a dead end that
# gives an array
BASKET_CALL = "\n\nfill_basket([8, 6, 7, 5, 3], 16)"
BACKTRACK_FEEDBACK = [
  [%(def fill_basket(packets, target)\n  return [] if target == 0\n  return nil if target < 0 || packets.empty?\n  first = packets.first\n  rest = packets.drop(1)\n  with = fill_basket(rest, target - first)\n  return with if with\n  fill_basket(rest, target)\nend) + BASKET_CALL, 0],
  [%(def fill_basket(packets, target)\n  return true if target == 0\n  return false if target < 0 || packets.empty?\n  fill_basket(packets.drop(1), target - packets.first) || fill_basket(packets.drop(1), target)\nend) + BASKET_CALL, 1],
  [%(def fill_basket(packets, target)\n  return [] if target == 0\n  return nil if target < 0 || packets.empty?\n  first = packets.first\n  with = fill_basket(packets.drop(1), target - first)\n  return [first] + with if with\nend) + BASKET_CALL, 2],
  [%(def fill_basket(packets, target)\n  return [] if target <= 0 || packets.empty?\n  first = packets.first\n  rest = packets.drop(1)\n  with = fill_basket(rest, target - first)\n  return [first] + with if with\n  fill_basket(rest, target)\nend) + BASKET_CALL, 3],
  # the example's answer typed in: no entry speaks to it, the check refuses it
  [%(def fill_basket(packets, target)\n  [8, 5, 3]\nend) + BASKET_CALL, nil]
].freeze
BACKTRACK_FEEDBACK_DE = BACKTRACK_FEEDBACK.map do |c, k|
  [c.gsub("fill_basket", "korb_fuellen").gsub("packets", "pakete").gsub("target", "ziel").gsub("first", "erstes")
    .gsub("with", "mit").gsub("pakete.erstes", "pakete.first"), k]
end.freeze
# stapel: one counter for all kinds (order lost), no "is the stack empty?"
# at the end, the closing bracket compared with itself, and letters taken
# for closing brackets; a typed-in answer fits no other text
STAPEL_CALL = %Q^\n\nbalanced?("{bacon [and (egg)]}")^.freeze
STAPEL_LOOP = lambda do |closing, tail|
  %Q^def balanced?(text)\n  partner = { ")" => "(", "]" => "[", "}" => "{" }\n  stack = []\n  text.each_char do |ch|\n    if "([{".include?(ch)\n      stack.push(ch)\n#{closing}    end\n  end\n#{tail}\nend^ + STAPEL_CALL
end
STAPEL_FEEDBACK = [
  [%Q^def balanced?(text)\n  open = 0\n  text.each_char do |ch|\n    open += 1 if "([{".include?(ch)\n    open -= 1 if ")]}".include?(ch)\n    return false if open < 0\n  end\n  open == 0\nend^ + STAPEL_CALL, 0],
  [STAPEL_LOOP.(%Q^    elsif partner[ch]\n      return false if stack.pop != partner[ch]\n^, "  true"), 1],
  [STAPEL_LOOP.(%Q^    elsif partner[ch]\n      return false if stack.pop != ch\n^, "  stack.empty?"), 2],
  [STAPEL_LOOP.(%Q^    else\n      return false if stack.pop != partner[ch]\n^, "  stack.empty?"), 3],
  # review: the top only looked at with last, never taken off (the same
  # answers as comparing with the closing bracket itself), and puts as the
  # method's last line
  [STAPEL_LOOP.(%Q^    elsif partner[ch]\n      return false if stack.last != partner[ch]\n^, "  stack.empty?"), 2],
  [STAPEL_LOOP.(%Q^    elsif partner[ch]\n      return false if stack.pop != partner[ch]\n^, "  puts stack.empty?"), 4],
  [%Q^def balanced?(text)\n  text == "{bacon [and (egg)]}"\nend^ + STAPEL_CALL, nil]
].freeze
STAPEL_FEEDBACK_DE = STAPEL_FEEDBACK.map do |c, k|
  [c.gsub("balanced?", "ausgeglichen?").gsub("stack", "stapel").gsub(/\bch\b/, "z").gsub("{bacon [and (egg)]}", "{Speck [mit (Ei)]}"), k]
end.freeze
# labyrinth: the method's value left to the until loop (nil), the cells on
# the way counted in place of the steps, pop in place of shift (a stack:
# the search goes deep, not ring by ring), and no nil when walls cut G off
LAB_SEARCH = lambda do |take, tail|
  %Q^def steps_to_bacon(maze)\n  start = locate(maze, "S")\n  dist = { start => 0 }\n  queue = [start]\n  until queue.empty?\n    cell = queue.#{take}\n    open_neighbours(maze, cell).each do |n|\n      next if dist.key?(n)\n      dist[n] = dist[cell] + 1\n      queue.push(n)\n    end\n  end\n#{tail}end\n\np steps_to_bacon(maze)^
end
LAB_WALK = %Q^  cell = locate(maze, "G")\n  path = [cell]\n  while dist[cell] > 0\n    ring = dist[cell] - 1\n    cell = open_neighbours(maze, cell).find { |n| dist[n] == ring }\n    path << cell\n  end\n^.freeze
LAB_FEEDBACK = [
  [LAB_SEARCH.("shift", ""), 0],
  [LAB_SEARCH.("shift", LAB_WALK + "  path.size\n"), 1],
  [LAB_SEARCH.("pop", %Q^  dist[locate(maze, "G")]\n^), 2],
  [LAB_SEARCH.("shift", %Q^  dist[locate(maze, "G")] || -1\n^), 3],
  [LAB_SEARCH.("shift", LAB_WALK + "  path.size - 1\n"), 3],
  # review: puts as the method's last line
  [LAB_SEARCH.("shift", %Q^  puts dist[locate(maze, "G")]\n^), 0],
  [%Q^def steps_to_bacon(maze)\n  15\nend\n\np steps_to_bacon(maze)^, nil]
].freeze
LAB_FEEDBACK_DE = LAB_FEEDBACK.map do |c, k|
  [c.gsub("steps_to_bacon", "schritte_zum_speck").gsub("open_neighbours", "freie_nachbarn").gsub("maze", "labyrinth")
    .gsub("locate", "finde").gsub("dist", "abstand").gsub("queue", "schlange").gsub("cell", "zelle").gsub("path", "weg")
    .gsub('"G"', '"Z"'), k]
end.freeze
# aehnlich: the distance returned in place of the word, every close word in
# an array (select without min_by), no limit (a far word still gets its
# nearest), and < 2 where the task says "at most 2"; a typed-in answer fits
# no other word
AE_CALL = %(\n\np suggest("bacn", %w[bacon egg toast])).freeze
AE_FEEDBACK = [
  [%(def suggest(word, words)\n  words.map { |w| levenshtein_memo(word, w) }.min\nend) + AE_CALL, 0],
  [%(def suggest(word, words)\n  words.select { |w| levenshtein_memo(word, w) <= 2 }\nend) + AE_CALL, 1],
  [%(def suggest(word, words)\n  words.min_by { |w| levenshtein_memo(word, w) }\nend) + AE_CALL, 2],
  [%(def suggest(word, words)\n  best = words.min_by { |w| levenshtein_memo(word, w) }\n  best if levenshtein_memo(word, best) < 2\nend) + AE_CALL, 3],
  # review: the word printed with puts, the method's value nil
  [%(def suggest(word, words)\n  best = words.min_by { |w| levenshtein_memo(word, w) }\n  puts best if levenshtein_memo(word, best) <= 2\nend) + AE_CALL, 4],
  [%(def suggest(word, words)\n  "bacon"\nend) + AE_CALL, nil]
].freeze
AE_FEEDBACK_DE = AE_FEEDBACK.map do |c, k|
  [c.gsub("suggest", "vorschlag").gsub("words", "woerter").gsub("word", "wort").gsub("best", "bestes")
    .gsub('"bacn"', '"Spek"').gsub("%w[bacon egg toast]", "%w[Speck Ei Toast]").gsub('"bacon"', '"Speck"'), k]
end.freeze
# lebensspiel: puts as the method's last line (nil), the rows left as arrays
# of characters, the grid changed while it is counted (a name is no copy),
# and a count that reads the other edge through a negative index; a typed-in
# blinker fits no other grid
LIFE_CALL = %(\n\nputs next_generation(blinker)).freeze
LIFE_ROWS = lambda do |cell_line, tail|
  %(def next_generation(grid)\n  grid.length.times.map do |r|\n    grid[r].length.times.map do |c|\n#{cell_line}      n == 3 || (alive && n == 2) ? "#" : "."\n    end#{tail}\n  end\nend)
end
LIFE_COUNT = %(      n = live_neighbours(grid, r, c)\n      alive = grid[r][c] == "#"\n).freeze
LIFE_FEEDBACK = [
  [%(def next_generation(grid)\n  new_grid = #{LIFE_ROWS.(LIFE_COUNT, ".join").sub(/\Adef next_generation\(grid\)\n  /, "").sub(/\nend\z/, "")}\n  puts new_grid\nend) + LIFE_CALL, 0],
  [LIFE_ROWS.(LIFE_COUNT, "") + LIFE_CALL, 1],
  [%(def next_generation(grid)\n  new_grid = grid\n  grid.length.times do |r|\n    grid[r].length.times do |c|\n      n = live_neighbours(grid, r, c)\n      alive = grid[r][c] == "#"\n      new_grid[r][c] = n == 3 || (alive && n == 2) ? "#" : "."\n    end\n  end\n  new_grid\nend) + LIFE_CALL, 2],
  [LIFE_ROWS.(%(      n = 0\n      [-1, 0, 1].each do |dr|\n        [-1, 0, 1].each do |dc|\n          next if dr == 0 && dc == 0\n          row = grid[r + dr]\n          n += 1 if row && row[c + dc] == "#"\n        end\n      end\n      alive = grid[r][c] == "#"\n), ".join") + LIFE_CALL, 3],
  [%(def next_generation(grid)\n  %w[..... ..... .###. ..... .....]\nend) + LIFE_CALL, nil]
].freeze
LIFE_FEEDBACK_DE = LIFE_FEEDBACK.map do |c, k|
  [c.gsub("next_generation", "naechste_generation").gsub("live_neighbours", "lebende_nachbarn").gsub("new_grid", "neues_gitter")
    .gsub("grid", "gitter").gsub("alive", "lebt").gsub("|r|", "|z|").gsub("|c|", "|s|").gsub("[r]", "[z]").gsub("[c]", "[s]")
    .gsub("(gitter, r, c)", "(gitter, z, s)").gsub("[r + dr]", "[z + dr]").gsub("[c + dc]", "[s + dc]"), k]
end.freeze
MARKOV_FEEDBACK = [
  # puts on the method's last line: nil
  [%(def follower_counts(text)\n  table = Hash.new { |hash, key| hash[key] = [] }\n  text.split.each_cons(2) { |a, b| table[a] << b }\n  puts table.transform_values(&:tally)\nend), 0],
  # Hash.new([]): one shared list, no key stored
  [%(def follower_counts(text)\n  table = Hash.new([])\n  text.split.each_cons(2) { |a, b| table[a] << b }\n  table.transform_values(&:tally)\nend), 1],
  [%(def follower_counts(text)\n  counts = Hash.new(Hash.new(0))\n  text.split.each_cons(2) { |a, b| counts[a][b] += 1 }\n  counts\nend), 1],
  # the lists without tally
  [%(def follower_counts(text)\n  table = Hash.new { |hash, key| hash[key] = [] }\n  text.split.each_cons(2) { |a, b| table[a] << b }\n  table\nend), 2],
  # pairs that do not overlap
  [%(def follower_counts(text)\n  table = Hash.new { |hash, key| hash[key] = [] }\n  text.split.each_slice(2) { |a, b| table[a] << b if b }\n  table.transform_values(&:tally)\nend), 3],
  # the example typed in
  [%(def follower_counts(text)\n  { "the" => { "fox" => 2 }, "fox" => { "and" => 1, "naps" => 1 }, "and" => { "the" => 1 } }\nend), nil]
].freeze
MARKOV_FEEDBACK_DE = MARKOV_FEEDBACK.map do |c, k|
  [c.gsub("follower_counts", "zaehle_nachfolger").gsub("table", "tabelle")
    .gsub(%("the" => { "fox" => 2 }, "fox" => { "and" => 1, "naps" => 1 }, "and" => { "the" => 1 }),
          %("der" => { "fuchs" => 2 }, "fuchs" => { "und" => 1, "schnarcht" => 1 }, "und" => { "der" => 1 })), k]
end.freeze
STRUCT_FEEDBACK = [
  # short? outside the block: a private method of Object, none of Book
  [%(Book = Struct.new(:title, :author, :pages)\n\ndef short?\n  pages < 200\nend\n\nBook.new("Why's (Poignant) Guide", "why", 176)), 0],
  # the fields in another order
  [%(Book = Struct.new(:title, :pages, :author) do\n  def short?\n    pages < 200\n  end\nend), 1],
  # the comparison the other way round
  [%(Book = Struct.new(:title, :author, :pages) do\n  def short?\n    pages > 200\n  end\nend), 2],
  # 200 pages counted as short
  [%(Book = Struct.new(:title, :author, :pages) do\n  def short?\n    pages <= 200\n  end\nend), 3],
  # no Struct: a hash
  [%(Book = { title: "Why's (Poignant) Guide", author: "why", pages: 176 }\nBook[:pages] < 200), nil]
].freeze
STRUCT_FEEDBACK_DE = STRUCT_FEEDBACK.map do |c, k|
  [c.gsub("Book", "Buch").gsub("short?", "kurz?").gsub("title", "titel").gsub("author", "autor").gsub("pages", "seiten"), k]
end.freeze
# klassen and vererbung: a class outlives its cell (and here every answer
# before it in this process), so each wrong answer starts on a fresh page:
# the class the solutions made is taken away first, as a reload would
FRESH_CLASS = ->(name, code) { "Object.send(:remove_const, :#{name}) if defined?(#{name})\n#{code}" }
KLASSEN_FOX = lambda do |n, body|
  FRESH_CLASS.(n[:fox], "class #{n[:fox]}\n#{body}end\n\n#{n[:fox]}.new(\"Kaz\").#{n[:speak]}")
end
KLASSEN_INIT = ->(store) { "  def initialize(name)\n    #{store}\n  end\n\n" }
KLASSEN_SPEAK = ->(n, line) { "  def #{n[:speak]}\n    #{line}\n  end\n" }
KLASSEN_CASES = lambda do |n|
  [
    # no attr_reader: no method name
    [KLASSEN_FOX.(n, KLASSEN_INIT.("@name = name") + KLASSEN_SPEAK.(n, %("Chunky Bacon!"))), 0],
    # the name kept in a local variable, gone when initialize ends
    [KLASSEN_FOX.(n, "  attr_reader :name\n\n" + KLASSEN_INIT.("name = name") + KLASSEN_SPEAK.(n, %("Chunky Bacon!"))), 1],
    # speak prints and returns nil
    [KLASSEN_FOX.(n, "  attr_reader :name\n\n" + KLASSEN_INIT.("@name = name") + KLASSEN_SPEAK.(n, %(puts "Chunky Bacon!"))), 2],
    # another text: lower-case b, no exclamation mark
    [KLASSEN_FOX.(n, "  attr_reader :name\n\n" + KLASSEN_INIT.("@name = name") + KLASSEN_SPEAK.(n, %("Chunky bacon!"))), 3],
    [KLASSEN_FOX.(n, "  attr_reader :name\n\n" + KLASSEN_INIT.("@name = name") + KLASSEN_SPEAK.(n, %("Chunky Bacon"))), 3]
  ]
end
KLASSEN_FEEDBACK = KLASSEN_CASES.(fox: "Fox", speak: "speak").freeze
KLASSEN_FEEDBACK_DE = KLASSEN_CASES.(fox: "Fuchs", speak: "sprich").freeze
VERERBUNG_PARENT = {
  "en" => %(class ForestAnimal\n  attr_reader :name\n\n  def initialize(name)\n    @name = name\n  end\n\n  def sound\n    "..."\n  end\n\n  def introduce\n    "I am \#{name} and I say \#{sound}"\n  end\nend\n\n),
  "de" => %(class Waldtier\n  attr_reader :name\n\n  def initialize(name)\n    @name = name\n  end\n\n  def laut\n    "..."\n  end\n\n  def vorstellen\n    "Ich bin \#{name} und sage \#{laut}"\n  end\nend\n\n)
}.freeze
VERERBUNG_CASES = lambda do |lang, n|
  fox = lambda do |head, body|
    FRESH_CLASS.(n[:fox], VERERBUNG_PARENT[lang] + "#{head}\n#{body}end\n\n#{n[:fox]}.new(\"Chunky\").#{n[:introduce]}")
  end
  child = "class #{n[:fox]} < #{n[:parent]}"
  [
    # no parent class: RedFox has no introduce
    [fox.("class #{n[:fox]}", "  def #{n[:sound]}\n    \"Chunky Bacon!\"\n  end\n"), 0],
    # introduce written again
    [fox.(child, "  def #{n[:sound]}\n    \"Chunky Bacon!\"\n  end\n\n  def #{n[:introduce]}\n    #{n[:sentence]}\n  end\n"), 1],
    # sound prints and returns nil
    [fox.(child, "  def #{n[:sound]}\n    puts \"Chunky Bacon!\"\n  end\n"), 2],
    # the method of klassen's fox: introduce never calls it
    [fox.(child, "  def #{n[:speak]}\n    \"Chunky Bacon!\"\n  end\n"), 3],
    # the parent's sound changed and RedFox left empty: every forest animal
    # would say it (the parent is reopened by the next answer's starter)
    [FRESH_CLASS.(n[:fox], VERERBUNG_PARENT[lang].sub('"..."', '"Chunky Bacon!"') +
                           "#{child}\nend\n\n#{n[:fox]}.new(\"Chunky\").#{n[:introduce]}"), 4]
  ]
end
VERERBUNG_FEEDBACK = VERERBUNG_CASES.("en", fox: "RedFox", parent: "ForestAnimal", sound: "sound", introduce: "introduce",
                                            speak: "speak", sentence: %("I am \#{name} and I say \#{sound}")).freeze
VERERBUNG_FEEDBACK_DE = VERERBUNG_CASES.("de", fox: "Rotfuchs", parent: "Waldtier", sound: "laut", introduce: "vorstellen",
                                               speak: "sprich", sentence: %("Ich bin \#{name} und sage \#{laut}")).freeze
# module and operatoren: a module or class outlives its cell, so each
# wrong answer starts on a fresh page, without the solutions' constants
FRESH_CONSTS = ->(names, code) { names.map { |c| "Object.send(:remove_const, :#{c}) if defined?(#{c})\n" }.join + code }
MODULE_CASES = lambda do |n|
  fresh = ->(code) { FRESH_CONSTS.([n[:mod], n[:cls]], code) }
  meth = ->(body) { "  def #{n[:meth]}\n    #{body}\n  end\n" }
  call = "\n#{n[:cls]}.new.#{n[:meth]}"
  [
    # a class where a module belongs
    [fresh.("class #{n[:mod]}\n#{meth.(%("#{n[:text]}"))}end\n\nclass #{n[:cls]}\n  include #{n[:mod]}\nend#{call}"), 0],
    [fresh.("class #{n[:mod]}\n#{meth.(%("#{n[:text]}"))}end\n\nclass #{n[:cls]} < #{n[:mod]}\nend#{call}"), 0],
    # def self.: a method of the module itself, as Math.sqrt
    [fresh.("module #{n[:mod]}\n  def self.#{n[:meth]}\n    \"#{n[:text]}\"\n  end\nend\n\nclass #{n[:cls]}\n  include #{n[:mod]}\nend#{call}"), 1],
    # the module written, never mixed in
    [fresh.("module #{n[:mod]}\n#{meth.(%("#{n[:text]}"))}end\n\nclass #{n[:cls]}\nend#{call}"), 2],
    # the text printed, nil returned; another text
    [fresh.("module #{n[:mod]}\n#{meth.(%(puts "#{n[:text]}"))}end\n\nclass #{n[:cls]}\n  include #{n[:mod]}\nend#{call}"), 3],
    [fresh.("module #{n[:mod]}\n#{meth.(%("#{n[:text].delete("!")}"))}end\n\nclass #{n[:cls]}\n  include #{n[:mod]}\nend#{call}"), 3],
    # the answer typed in
    [fresh.(%(puts "#{n[:text]}")), nil]
  ]
end
MODULE_FEEDBACK = MODULE_CASES.(mod: "Polite", cls: "Badger", meth: "thanks", text: "Thank you!").freeze
MODULE_FEEDBACK_DE = MODULE_CASES.(mod: "Hoeflich", cls: "Dachs", meth: "danke", text: "Vielen Dank!").freeze
OPERATOREN_CASES = lambda do |n|
  m, c = n[:cls], n[:cents]
  money = lambda do |plus: "#{m}.new(#{c} + other.#{c})", to_s: %(format("%.2f CHF", #{c} / 100.0)),
                     eq: "  def ==(other)\n    other.is_a?(#{m}) && #{c} == other.#{c}\n  end\n"|
    FRESH_CONSTS.([m], "class #{m}\n  attr_reader :#{c}\n\n  def initialize(#{c})\n    @#{c} = #{c}\n  end\n\n" \
                       "  def +(other)\n    #{plus}\n  end\n\n  def to_s\n    #{to_s}\n  end\n\n#{eq}end\n\n" \
                       "puts [#{m}.new(450), #{m}.new(120), #{m}.new(230)].sum(#{m}.new(0))")
  end
  [
    # + returns the bare number of cents
    [money.(plus: "#{c} + other.#{c}"), 0],
    # + changes the amount on its left
    [money.(plus: "@#{c} += other.#{c}\n    self"), 1],
    # no == of its own: two equal amounts are two objects
    [money.(eq: ""), 2],
    # to_s without two digits: "4.5 CHF", "0.5 CHF"
    [money.(to_s: %("\#{#{c} / 100.0} CHF")), 3],
    [money.(to_s: %("\#{#{c} / 100}.\#{#{c} % 100} CHF")), 3],
    # the total typed in
    [FRESH_CONSTS.([m], %(puts "8.00 CHF")), nil]
  ]
end
OPERATOREN_FEEDBACK = OPERATOREN_CASES.(cls: "Money", cents: "cents").freeze
OPERATOREN_FEEDBACK_DE = OPERATOREN_CASES.(cls: "Geld", cents: "rappen").freeze
# irb: no parameter, the number printed in place of returned, double's
# body kept, one number for every input
IRB_FEEDBACK = [
  [%(def triple\n  15 * 3\nend\n\ntriple), 0],
  [%(def triple(n)\n  puts n * 3\nend\n\ntriple(15)), 1],
  [%(def triple(n)\n  n * 2\nend\n\ntriple(15)), 2],
  [%(def triple(n)\n  45\nend\n\ntriple(15)), 3]
].freeze
IRB_FEEDBACK_DE = IRB_FEEDBACK.map { |c, k| [c.gsub("triple", "verdreifachen").gsub(/\bn\b/, "zahl"), k] }.freeze
# doku: each_cons for each_slice, the Enumerator not made an array, the
# digits not added up, and the right values without the two methods
DOKU_FEEDBACK = [
  [%(digit_sum = 2026.digits.sum\npairs = [1, 2, 3, 4, 5, 6].each_cons(2).to_a), 0],
  [%(digit_sum = 2026.digits.sum\npairs = [1, 2, 3, 4, 5, 6].each_cons(2)), 0],
  [%(digit_sum = 2026.digits.sum\npairs = [1, 2, 3, 4, 5, 6].each_slice(2)), 1],
  [%(digit_sum = 2026.digits\npairs = [1, 2, 3, 4, 5, 6].each_slice(2).to_a), 2],
  [%(digit_sum = 2026.to_s.chars.map(&:to_i).sum\npairs = [1, 2, 3, 4, 5, 6].each_slice(2).to_a), 3],
  [%(digit_sum = 2026.digits.sum\npairs = [[1, 2], [3, 4], [5, 6]]), 3],
  [%(digit_sum = 10\npairs = [[1, 2], [3, 4], [5, 6]]), 3]
].freeze
DOKU_FEEDBACK_DE = DOKU_FEEDBACK.map { |c, k| [c.gsub("digit_sum", "quersumme").gsub("pairs", "paare"), k] }.freeze
# dateien: the whole text, the lines with their breaks, the items on one
# line or with an empty line, and the list typed in
DATEIEN_FEEDBACK = [
  [%(File.write("shopping.txt", "bacon\\neggs\\nbread\\n")\nitems = File.read("shopping.txt")), 0],
  [%(File.write("shopping.txt", "bacon\\neggs\\nbread\\n")\nitems = File.read("shopping.txt").lines), 1],
  [%(File.write("shopping.txt", "bacon\\neggs\\nbread\\n")\nitems = File.readlines("shopping.txt")), 1],
  [%(File.write("shopping.txt", "bacon eggs bread")\nitems = File.read("shopping.txt").lines(chomp: true)), 2],
  [%(File.write("shopping.txt", "bacon\\neggs\\nbread\\n\\n")\nitems = File.read("shopping.txt").lines(chomp: true)), 2],
  [%(File.write("shopping.txt", "bacon\\neggs\\nbread\\n")\nitems = ["bacon", "eggs", "bread"]), 3],
  [%(File.write("shopping.txt", "bacon\\neggs\\nbread\\n")\nFile.read("shopping.txt")\nitems = ["bacon", "eggs", "bread"]), 3]
].freeze
DATEIEN_FEEDBACK_DE = DATEIEN_FEEDBACK.map { |c, k| [c.gsub("shopping.txt", "einkauf.txt").gsub("items", "artikel"), k] }.freeze
# dateien bonus: the points compared as strings, the whole row, the values
# typed in beside the two method names in a comment
DATEIEN_BONUS_FEEDBACK = [
  [%(File.write("points.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")\nrows = File.read("points.txt").lines(chomp: true).map { |line| line.split(",") }\ntotal = rows.sum { |name, points| points.to_i }\nbest = rows.max_by { |name, points| points }[0]), 0],
  [%(File.write("points.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")\nrows = File.read("points.txt").lines(chomp: true).map { |line| line.split(",") }\ntotal = rows.sum { |name, points| points.to_i }\nbest = rows.max_by { |name, points| points.to_i }), 1],
  [%(File.write("points.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")\n# File.read and split\ntotal = 22\nbest = "Kaz"), 2]
].freeze
DATEIEN_BONUS_FEEDBACK_DE = DATEIEN_BONUS_FEEDBACK.map { |c, k| [c.gsub("points.txt", "punkte.txt").gsub(/\bbest\b/, "bester"), k] }.freeze
# gems: the whole flag red, the stripes on the odd rows, stripes as columns,
# and the right flag never shown
GEMS_FLAG = ->(body, show = true) { %(install_gem "chunky_png"\nrequire "chunky_png"\nflag = ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::WHITE)\n#{body}#{show ? "\nshow_image flag" : ""}) }
GEMS_FEEDBACK = [
  [GEMS_FLAG.(%(8.times { |y| 8.times { |x| flag[x, y] = ChunkyPNG::Color.rgb(193, 74, 46) } })), 0],
  [GEMS_FLAG.(%(8.times { |y| 8.times { |x| flag[x, y] = ChunkyPNG::Color.rgb(193, 74, 46) if y.odd? } })), 1],
  [GEMS_FLAG.(%((1..8).each { |y| 8.times { |x| flag[x, y - 1] = ChunkyPNG::Color.rgb(193, 74, 46) if y.even? } })), 1],
  [GEMS_FLAG.(%(8.times { |y| 8.times { |x| flag[x, y] = ChunkyPNG::Color.rgb(193, 74, 46) if x.even? } })), 2],
  [GEMS_FLAG.(%(8.times { |y| 8.times { |x| flag[x, y] = ChunkyPNG::Color.rgb(193, 74, 46) if y.even? } }), false), 3]
].freeze
GEMS_FEEDBACK_DE = GEMS_FEEDBACK.map { |c, k| [c.gsub("flag", "flagge"), k] }.freeze
# bundler: versions compared as strings, only the first requirement, an unknown
# gem looked up with [], and no error when nothing fits
BUNDLER_NEWEST = %(def newest_match(index, name, *requirements)\n  requirement = Gem::Requirement.new(*requirements)\n  index.fetch(name, []).select { |v| requirement.satisfied_by?(Gem::Version.new(v)) }.max_by { |v| Gem::Version.new(v) }\nend\n)
BUNDLER_RESOLVE = %(def resolve_all(index, wishes)\n  wishes.to_h do |name, requirements|\n    version = newest_match(index, name, *Array(requirements))\n    raise "no version of \#{name} fits" unless version\n    [name, version]\n  end\nend\n)
BUNDLER_FEEDBACK = [
  [%(require "rubygems/requirement"\ndef newest_match(index, name, *requirements)\n  requirement = Gem::Requirement.new(*requirements)\n  index.fetch(name, []).select { |v| requirement.satisfied_by?(Gem::Version.new(v)) }.max\nend\n#{BUNDLER_RESOLVE}), 0],
  [%(require "rubygems/requirement"\ndef newest_match(index, name, *requirements)\n  requirement = Gem::Requirement.new(requirements.first || ">= 0")\n  index.fetch(name, []).select { |v| requirement.satisfied_by?(Gem::Version.new(v)) }.max_by { |v| Gem::Version.new(v) }\nend\n#{BUNDLER_RESOLVE}), 1],
  [%(require "rubygems/requirement"\ndef newest_match(index, name, *requirements)\n  requirement = Gem::Requirement.new(*requirements)\n  index[name].select { |v| requirement.satisfied_by?(Gem::Version.new(v)) }.max_by { |v| Gem::Version.new(v) }\nend\n#{BUNDLER_RESOLVE}), 2],
  [%(require "rubygems/requirement"\n#{BUNDLER_NEWEST}def resolve_all(index, wishes)\n  wishes.to_h { |name, requirements| [name, newest_match(index, name, *Array(requirements))] }\nend), 3]
].freeze
BUNDLER_FEEDBACK_DE = BUNDLER_FEEDBACK.map { |c, k| [c.gsub("newest_match", "neueste_passende").gsub("resolve_all", "alle_aufloesen").gsub(/(?<!\/)requirements/, "anforderungen").gsub(/(?<!\/)requirement\b/, "anforderung").gsub("wishes", "wuensche").gsub("no version of", "keine Version von").gsub("fits", "passt"), k] }.freeze
# html: the link texts, the nodes themselves, only the first link, and a
# selector that sees doc's links alone
HTML_FEEDBACK = [
  [%(def addresses(tree)\n  tree.css("a").map { |link| link.text }\nend\naddresses(doc)), 0],
  [%(def addresses(tree)\n  tree.css("a")\nend\naddresses(doc)), 1],
  [%(def addresses(tree)\n  tree.css("a").map { |link| link }\nend\naddresses(doc)), 1],
  [%(def addresses(tree)\n  tree.at_css("a")["href"]\nend\naddresses(doc)), 2],
  [%(def addresses(tree)\n  tree.css("li a").map { |link| link["href"] }\nend\naddresses(doc)), 3],
  [%(def addresses(tree)\n  ["/bacon", "/egg", "/coffee"]\nend\naddresses(doc)), 3]
].freeze
HTML_FEEDBACK_DE = HTML_FEEDBACK.map { |c, k| [c.gsub("addresses", "adressen").gsub("tree", "baum").gsub(%(["/bacon", "/egg", "/coffee"]), %(["/speck", "/ei", "/kaffee"])), k] }.freeze
# rack: the body as one string, the body unchanged (also each without a new
# array), the header missing or with capitals, the capitals typed in
RACK_MW = ->(cls, lines) { %(install_gem "rack"\nrequire "rack"\nclass #{cls}\n  def initialize(app)\n    @app = app\n  end\n  def call(env)\n    status, headers, body = @app.call(env)\n#{lines}\n  end\nend) }
RACK_FEEDBACK = [
  [RACK_MW.("Capitals", %(    [status, headers.merge("x-capitals" => "on"), body.join.upcase])), 0],
  [RACK_MW.("Capitals", %(    [status, headers.merge("x-capitals" => "on"), body])), 1],
  [RACK_MW.("Capitals", %(    body.each { |part| part.upcase }\n    [status, headers.merge("x-capitals" => "on"), body])), 1],
  [RACK_MW.("Capitals", %(    [status, headers, body.map(&:upcase)])), 2],
  [RACK_MW.("Capitals", %(    [status, headers.merge("X-Capitals" => "on"), body.map(&:upcase)])), 2],
  [RACK_MW.("Capitals", %(    [status, headers.merge("x-capitals" => "on"), ["<H1>HELLO, RACK!</H1>"]])), 3],
  [RACK_MW.("Capitals", %(    [status, { "x-capitals" => "on" }, body.map(&:upcase)])), 4]
].freeze
RACK_FEEDBACK_DE = RACK_FEEDBACK.map { |c, k| [c.gsub("Capitals", "Versalien").gsub("x-capitals", "x-versalien").gsub(%("on"), %("an")).gsub("HELLO", "HALLO"), k] }.freeze
# sinatra: no placeholder (a 404), puts in place of the value, the
# placeholder's name in the text, the dish typed in
SINATRA_SITE = ->(cls, path, route) { %(install_gem "sinatra"\nrequire "sinatra/base"\nclass #{cls} < Sinatra::Base\n  get "/" do\n    "<h1>Site</h1>"\n  end\n#{route}\nend\nshow_browser #{cls}, "#{path}") }
SINATRA_CASES = lambda do |cls, path, route, ph, text, other|
  r = ->(line, at = route) { %(  get "#{at}" do\n    #{line}\n  end) }
  [
    [SINATRA_SITE.(cls, path, r.(%("#{text} \#{params[:#{ph}]}"), route.sub(":", ""))), 0],
    [SINATRA_SITE.(cls, path, r.(%("#{text}"), route.sub(%r{/:.*}, ""))), 0],
    [SINATRA_SITE.(cls, path, r.(%(puts "#{text} \#{params[:#{ph}]}"))), 1],
    [SINATRA_SITE.(cls, path, r.(%('#{text} \#{params[:#{ph}]}'))), 2],
    [SINATRA_SITE.(cls, path, r.(%("#{text} :#{ph}"))), 2],
    [SINATRA_SITE.(cls, path, r.(%("#{text} #{other}"))), 3],
    [SINATRA_SITE.(cls, path, r.(%("#{text} #{path.split("/").last}"))), 3],
    [SINATRA_SITE.(cls, path, r.(%("#{text} #{path.split("/").last}"), path)), 3]
  ]
end
SINATRA_FEEDBACK = SINATRA_CASES.("MySite", "/special/tea", "/special/:dish", "dish", "Today we serve", "bacon").freeze
SINATRA_FEEDBACK_DE = SINATRA_CASES.("MeineSeite", "/angebot/Tee", "/angebot/:gericht", "gericht", "Heute gibt es", "Speck").freeze
# Lessons muster to geheimschrift. Each table holds the English answers; the
# German ones are the same code with the lesson's German names put in.
IN_GERMAN = lambda do |samples, words|
  samples.map { |code, k| [code.gsub(/(?<!\w)(?:#{words.keys.map(&:to_s).sort_by { |w| -w.length }.join("|")})(?!\w)/) { |w| words[w.to_sym] }, k] }.freeze
end

# muster: typed by hand; up instead of down (from 1, and times from 0); five
# equal rows; print; no puts at all; a row too few, and spaces in between
MUSTER_FEEDBACK = [
  [%w[##### #### ### ## #].map { |row| %(puts "#{row}") }.join("\n"), 0],
  [%(1.upto(5) do |row|\n  puts "#" * row\nend), 1], [%(5.times do |row|\n  puts "#" * row\nend), 1],
  [%(5.times do\n  puts "#" * 5\nend), 2], [%(5.downto(1) do |row|\n  puts "#####"\nend), 2],
  [%(5.downto(1) do |row|\n  print "#" * row\nend), 3],
  [%(5.downto(1) do |row|\n  "#" * row\nend), 4], [%(5.downto(1).map { |row| "#" * row }), 4],
  [%(4.downto(1) do |row|\n  puts "#" * row\nend), 5], [%(5.downto(1) do |row|\n  puts "# " * row\nend), 5], [%(puts "#####"), 5]
].freeze
MUSTER_FEEDBACK_DE = IN_GERMAN.(MUSTER_FEEDBACK, { row: "zeile" })

# arrays: the text stored over the array; bacon added with + or typed into the
# output only; not sorted (sort's result thrown away); other separators; the array itself
ARRAYS_CASES = lambda do |list, first, second, new, sorted|
  start = %(#{list} = ["#{first}", "#{second}"]\n)
  [[start + %(#{list} << "#{new}"\n#{list} = #{list}.sort.join(", ")), 0],
   [start + %(puts (#{list} + ["#{new}"]).sort.join(", ")), 1], [start + %(puts "#{sorted}"), 1], [start + %(#{list}.sort.join(", ")), 1],
   [start + %(#{list} << "#{new}"\nputs #{list}.join(", ")), 2], [start + %(#{list} << "#{new}"\n#{list}.sort\n#{list}.join(", ")), 2],
   [start + %(#{list} << "#{new}"\nputs #{list}.sort.join(",")), 3], [start + %(#{list} << "#{new}"\n#{list}.sort.join(" ")), 3],
   [start + %(#{list} << "#{new}"\n#{list}.sort.join), 3],
   [start + %(#{list} << "#{new}"\nputs #{list}.sort), 4], [start + %(#{list} << "#{new}"\np #{list}.sort), 4], [start + %(#{list} << "#{new}"), 4]].freeze
end
ARRAYS_FEEDBACK = ARRAYS_CASES.("breakfast", "egg", "toast", "bacon", "bacon, egg, toast")
ARRAYS_FEEDBACK_DE = ARRAYS_CASES.("fruehstueck", "Ei", "Brot", "Speck", "Brot, Ei, Speck")

# bereiche: one variable only; the weekend with last(2) or typed in; one
# number, one day too few, the first two; 3 counted with >= and <=; every day
# counted; = instead of +=, and comfy made inside the block
BEREICHE_WEEKEND = %(temperatures = [14, 19, 23, 31, 22, 17, 26]\nweekend = temperatures[-2..]\n)
BEREICHE_COMFY = %(\ncomfy = 0\ntemperatures.each { |t| comfy += 1 if (18..24).include?(t) })
BEREICHE_FEEDBACK = [
  [BEREICHE_WEEKEND, 0], [%(temperatures = [14, 19, 23, 31, 22, 17, 26]\n# weekend = temperatures[-2..]) + BEREICHE_COMFY, 0],
  *["temperatures.last(2)", "[17, 26]", "[17, 26]   # temperatures[-2..]", "temperatures[-2, 2]"].map { |w| [%(temperatures = [14, 19, 23, 31, 22, 17, 26]\nweekend = #{w}) + BEREICHE_COMFY, 1] },
  *["temperatures[-2]", "temperatures[5...6]", "temperatures[0..1]", "temperatures[-1..-2]"].map { |w| [%(temperatures = [14, 19, 23, 31, 22, 17, 26]\nweekend = #{w}) + BEREICHE_COMFY, 2] },
  [BEREICHE_WEEKEND + %(comfy = 0\ntemperatures.each { |t| comfy += 1 if t >= 18 && t <= 24 }), 3], [BEREICHE_WEEKEND + %(comfy = 3), 3], [BEREICHE_WEEKEND + %(comfy = 3   # 18..24), 3],
  [BEREICHE_WEEKEND + %(comfy = 0\ntemperatures.each { |t| comfy += 1 }), 4], [BEREICHE_WEEKEND + %(comfy = temperatures.count), 4],
  [BEREICHE_WEEKEND + %(comfy = 0\ntemperatures.each { |t| comfy = 1 if (18..24).include?(t) }), 5],
  [BEREICHE_WEEKEND + %(temperatures.each do |t|\n  comfy = 0\n  comfy += 1 if (18..24).include?(t)\nend), 5],
  [BEREICHE_WEEKEND + %(comfy = temperatures.select { |t| (18..24).include?(t) }), 5]
].freeze
BEREICHE_FEEDBACK_DE = IN_GERMAN.(BEREICHE_FEEDBACK, { temperatures: "temperaturen", weekend: "wochenende", comfy: "angenehm" })

# zufall: one variable only; times without map, too few throws; pairs; one
# die; rand(6) and one big die (seeded: 0 or 1 is among the 100); sevens wrong;
# no rand at all, or only in a comment
ZUFALL_TOTALS = %(totals = 100.times.map { rand(1..6) + rand(1..6) }\n)
ZUFALL_FEEDBACK = [
  [ZUFALL_TOTALS, 0], [%(100.times.map { rand(1..6) + rand(1..6) }), 0],
  [%(totals = 100.times { rand(1..6) + rand(1..6) }\nsevens = 0), 1], [%(totals = 10.times.map { rand(1..6) + rand(1..6) }\nsevens = totals.count(7)), 1],
  [%(totals = rand(1..6) + rand(1..6)\nsevens = 0), 1],
  [%(totals = 100.times.map { [rand(1..6), rand(1..6)] }\nsevens = totals.count(7)), 2],
  [%(totals = 100.times.map { rand(1..6) }\nsevens = totals.count(7)), 3],
  [%(srand(42)\ntotals = 100.times.map { rand(6) + rand(6) }\nsevens = totals.count(7)), 4],
  [%(srand(42)\ntotals = 100.times.map { rand(1..12) }\nsevens = totals.count(7)), 4],
  [ZUFALL_TOTALS + %(sevens = totals.count), 5], [ZUFALL_TOTALS + %(sevens = totals.select { |t| t == 7 }), 5],
  [%(totals = [7] * 100\nsevens = 100), 6], [%(totals = [7] * 100   # rand(1..6) + rand(1..6)\nsevens = 100), 6],
  [%(totals = [7] * 100\nsevens = 100\n"rand"), 6]
].freeze
ZUFALL_FEEDBACK_DE = IN_GERMAN.(ZUFALL_FEEDBACK, { totals: "summen", sevens: "siebener" })

# hashes: no name; strings as keys; a key missing, misspelled or empty; no
# age (forgotten, compared with ==, under a string); the age as text or with
# a point; the age in the braces,
# the [:age] only in a comment or read
HASHES_FOX = %(fox = { name: "Chunky", food: "bacon" }\n)
HASHES_FEEDBACK = [
  [%({ name: "Chunky", food: "bacon" }), 0], [%(fox = { "name" => "Chunky", "food" => "bacon" }\nfox[:age] = 3), 1],
  [%(fox = { name: "Chunky" }\nfox[:age] = 3), 2], [%(fox = { Name: "Chunky", food: "bacon" }\nfox[:age] = 3), 2],
  [%(fox = { name: "", food: "bacon" }\nfox[:age] = 3), 2],
  [HASHES_FOX, 3], [HASHES_FOX + %(fox[:age] == 3), 3], [HASHES_FOX + %(fox["age"] = 3), 3],
  [HASHES_FOX + %(fox[:age] = "3"), 4], [HASHES_FOX + %(fox[:age] = 3.5), 4],
  [%(fox = { name: "Chunky", food: "bacon", age: 3 }), 5],
  [%(fox = { name: "Chunky", food: "bacon", age: 3 }   # fox[:age] = 3), 5], [%(fox = { name: "Chunky", food: "bacon", age: 3 }\nfox[:age]), 5],
  [%(fox = { name: "Chunky", food: "bacon", age: 3 }\nputs "fox[:age] = 3"), 5],
  [%(fox = { name: "Chunky", food: "bacon", age: 3 }\nputs 'fox[:age] = 3 \#{anything}'), 5],
  [%(fox = { name: "Chunky", food: "bacon", age: 3 }\nputs "\#{fox[:name]}: fox[:age] = 3"), 5],
  [%(fox = { name: "Chunky", food: "bacon", age: 3 }\nputs "\\\#{fox[:age] = 3}"), 5]
].freeze
HASHES_FEEDBACK_DE = IN_GERMAN.(HASHES_FEEDBACK, { fox: "fuchs", food: "essen", age: "alter" })

# mengen: a variable missing; the operators on the arrays; | and ^ for &;
# Kaz's minus Chunky's, and ^; the shared stickers counted twice, no size;
# all three right without &, or typed in
MENGEN_START = %(chunky_stickers = %w[fox owl bear fox frog owl]\nkaz_stickers = %w[owl hedgehog frog frog deer]\na = chunky_stickers.to_set\nb = kaz_stickers.to_set\n)
MENGEN_FEEDBACK = [
  [MENGEN_START + %(both = a & b\nfor_kaz = a - b), 0],
  [MENGEN_START + %(both = chunky_stickers & kaz_stickers\nfor_kaz = chunky_stickers - kaz_stickers\nkinds = (chunky_stickers | kaz_stickers).size), 1],
  [MENGEN_START + %(both = a | b\nfor_kaz = a - b\nkinds = (a | b).size), 2], [MENGEN_START + %(both = a ^ b\nfor_kaz = a - b\nkinds = (a | b).size), 2],
  [MENGEN_START + %(both = a & b\nfor_kaz = b - a\nkinds = (a | b).size), 3], [MENGEN_START + %(both = a & b\nfor_kaz = a ^ b\nkinds = (a | b).size), 3],
  [MENGEN_START + %(both = a & b\nfor_kaz = a - b\nkinds = a.size + b.size), 4], [MENGEN_START + %(both = a & b\nfor_kaz = a - b\nkinds = a | b), 4],
  [MENGEN_START + %(both = a & b\nfor_kaz = a - b\nkinds = chunky_stickers.size + kaz_stickers.size), 4],
  [MENGEN_START + %(both = a.select { |sticker| b.include?(sticker) }.to_set\nfor_kaz = a - b\nkinds = (a | b).size), 5],
  [%(both = Set["owl", "frog"]   # a & b\nfor_kaz = Set["fox", "bear"]\nkinds = 6), 5],
  [%(puts "a & b"\nboth = Set["owl", "frog"]\nfor_kaz = Set["fox", "bear"]\nkinds = 6), 5]
].freeze
MENGEN_FEEDBACK_DE = IN_GERMAN.(MENGEN_FEEDBACK, { chunky_stickers: "chunky_sticker", kaz_stickers: "kaz_sticker", both: "beide", for_kaz: "fuer_kaz", kinds: "sorten",
                                                   fox: "Fuchs", owl: "Eule", bear: "Bär", frog: "Frosch", hedgehog: "Igel", deer: "Reh" })

# iteratoren: one variable only; > for >=; map for select; the bonus on every
# score; each and select for map; typed in
ITERATOREN_PASSED = %(scores = [72, 45, 88, 91, 30, 60]\npassed = scores.select { |score| score >= 60 }\n)
ITERATOREN_FEEDBACK = [
  [ITERATOREN_PASSED, 0],
  [%(scores = [72, 45, 88, 91, 30, 60]\npassed = scores.select { |score| score > 60 }\nwith_bonus = passed.map { |score| score + 5 }), 1],
  [%(scores = [72, 45, 88, 91, 30, 60]\npassed = scores.map { |score| score >= 60 }\nwith_bonus = scores.map { |score| score + 5 }), 2],
  [ITERATOREN_PASSED + %(with_bonus = scores.map { |score| score + 5 }), 3],
  [ITERATOREN_PASSED + %(with_bonus = passed.each { |score| score + 5 }), 4], [ITERATOREN_PASSED + %(with_bonus = passed.select { |score| score + 5 }), 4],
  [%(scores = [72, 45, 88, 91, 30, 60]\npassed = [72, 88, 91, 60]\nwith_bonus = [77, 93, 96, 65]), 5]
].freeze
ITERATOREN_FEEDBACK_DE = IN_GERMAN.(ITERATOREN_FEEDBACK, { scores: "punkte", score: "punkt", passed: "bestanden", with_bonus: "mit_bonus" })

# reduce: not stored; no clamp (also with sum); clamp once at the end; no
# start value or 0; clamp on the change alone; right without reduce
REDUCE_START = %(events = [30, 40, -90, 20, 25]\n)
REDUCE_FEEDBACK = [
  [REDUCE_START + %(events.reduce(50) { |e, change| (e + change).clamp(0..100) }), 0],
  [REDUCE_START + %(energy = events.reduce(50) { |e, change| e + change }), 1], [REDUCE_START + %(energy = 50 + events.sum), 1],
  [REDUCE_START + %(energy = events.reduce(50) { |e, change| e + change }.clamp(0..100)), 2],
  [REDUCE_START + %(energy = events.reduce { |e, change| (e + change).clamp(0..100) }), 3],
  [REDUCE_START + %(energy = events.reduce(0) { |e, change| (e + change).clamp(0..100) }), 3], [REDUCE_START + %(energy = events.reduce(:+)), 3],
  [REDUCE_START + %(energy = events.reduce(50) { |e, change| e + change.clamp(0..100) }), 4],
  [REDUCE_START + %(energy = 50\nevents.each { |change| energy = (energy + change).clamp(0..100) }), 5]
].freeze
REDUCE_FEEDBACK_DE = IN_GERMAN.(REDUCE_FEEDBACK, { events: "ereignisse", energy: "energie", change: "aenderung" })

# listen: a variable missing; zip without to_h, and from the wrong list; the
# pairs without map; before - after; max without 2, the days with their
# steps, the first two; the changes typed in
LISTEN_START = %(days = %w[Mon Tue Wed Thu Fri Sat Sun]\nsteps = [4200, 6100, 5800, 9000, 3500, 12000, 7400]\n)
LISTEN_RIGHT = ["per_day = days.zip(steps).to_h", "changes = steps.each_cons(2).map { |before, after| after - before }", "top_two = steps.max(2)"].freeze
LISTEN_WITH = ->(at, line) { LISTEN_START + LISTEN_RIGHT.each_with_index.map { |right, i| i == at ? line : right }.join("\n") }
LISTEN_FEEDBACK = [
  [LISTEN_START + LISTEN_RIGHT.first(2).join("\n"), 0],
  [LISTEN_WITH.(0, "per_day = days.zip(steps)"), 1], [LISTEN_WITH.(0, "per_day = steps.zip(days).to_h"), 1],
  [LISTEN_WITH.(1, "changes = steps.each_cons(2).to_a"), 2], [LISTEN_WITH.(1, "changes = steps.each_cons(2)"), 2],
  [LISTEN_WITH.(1, "changes = steps.each_cons(2).map { |before, after| before - after }"), 3],
  [LISTEN_WITH.(2, "top_two = steps.max"), 4], [LISTEN_WITH.(2, "top_two = steps.first(2)"), 4],
  [LISTEN_WITH.(2, "top_two = days.zip(steps).max_by(2) { |day, count| count }"), 4],
  [LISTEN_WITH.(1, "changes = [1900, -300, 3200, -5500, 8500, -4600]"), 5]
].freeze
LISTEN_FEEDBACK_DE = IN_GERMAN.(LISTEN_FEEDBACK, { days: "tage", steps: "schritte", per_day: "pro_tag", changes: "aenderungen", top_two: "top_zwei",
                                                   Mon: "Mo", Tue: "Di", Wed: "Mi", Thu: "Do", Fri: "Fr", Sat: "Sa", Sun: "So" })

# symbole: one variable only; looked up with the strings, in both lines and
# in one; map for sum; nil? forgotten; the order turned into symbols; typed in
SYMBOLE_START = %(menu = { bacon: 4.5, egg: 1.2 }\norder = ["bacon", "toast", "egg"]\n)
SYMBOLE_TOTAL = %(total = order.sum { |dish| menu[dish.to_sym] || 0 }\n)
SYMBOLE_FEEDBACK = [
  [SYMBOLE_START + SYMBOLE_TOTAL, 0],
  [SYMBOLE_START + %(total = order.sum { |dish| menu[dish] || 0 }\nmissing = order.select { |dish| menu[dish].nil? }), 1],
  [SYMBOLE_START + SYMBOLE_TOTAL + %(missing = order.select { |dish| menu[dish].nil? }), 1],
  [SYMBOLE_START + %(total = order.map { |dish| menu[dish.to_sym] || 0 }\nmissing = order.select { |dish| menu[dish.to_sym].nil? }), 2],
  [SYMBOLE_START + SYMBOLE_TOTAL + %(missing = order.select { |dish| menu[dish.to_sym] }), 3],
  [SYMBOLE_START + SYMBOLE_TOTAL + %(missing = order.map(&:to_sym).select { |dish| menu[dish].nil? }), 4],
  [SYMBOLE_START + SYMBOLE_TOTAL + %(missing = ["toast"]), 5]
].freeze
SYMBOLE_FEEDBACK_DE = IN_GERMAN.(SYMBOLE_FEEDBACK, { menu: "karte", order: "bestellung", total: "summe", missing: "fehlt", dish: "gericht", bacon: "speck", egg: "ei" })

# sortieren: one variable only; the pairs kept; fewest first; no tie rule, and
# the tie reversed; min_by's pair, and the points; typed in
SORTIEREN_START = %(scores = { "Isi" => 42, "Kaz" => 17, "Chunky" => 42, "Bo" => 8, "Mo" => 17 }\n)
SORTIEREN_RANKING = %(ranking = scores.sort_by { |name, points| [-points, name] }.map { |name, points| name }\n)
SORTIEREN_LAST = "last_place = scores.min_by { |name, points| points }.first"
SORTIEREN_FEEDBACK = [
  [SORTIEREN_START + SORTIEREN_RANKING, 0],
  [SORTIEREN_START + %(ranking = scores.sort_by { |name, points| [-points, name] }\n) + SORTIEREN_LAST, 1],
  [SORTIEREN_START + %(ranking = scores.sort_by { |name, points| points }.map { |name, points| name }\n) + SORTIEREN_LAST, 2],
  [SORTIEREN_START + %(ranking = scores.sort_by { |name, points| [points, name] }.map { |name, points| name }\n) + SORTIEREN_LAST, 2],
  [SORTIEREN_START + %(ranking = scores.sort_by { |name, points| -points }.map { |name, points| name }\n) + SORTIEREN_LAST, 3],
  [SORTIEREN_START + %(ranking = scores.sort_by { |name, points| [points, name] }.reverse.map { |name, points| name }\n) + SORTIEREN_LAST, 3],
  [SORTIEREN_START + SORTIEREN_RANKING + SORTIEREN_LAST.delete_suffix(".first"), 4], [SORTIEREN_START + SORTIEREN_RANKING + %(last_place = scores.values.min), 4],
  [SORTIEREN_START + %(ranking = ["Chunky", "Isi", "Kaz", "Mo", "Bo"]\nlast_place = "Bo"), 5]
].freeze
SORTIEREN_FEEDBACK_DE = IN_GERMAN.(SORTIEREN_FEEDBACK, { scores: "punkte", points: "p", ranking: "rangliste", last_place: "letzter" })

# regex: one variable only; map for flat_map; groups in the pattern, and
# \d+; one \d per number, only the first time; no i; select for count; typed in
REGEX_CASES = lambda do |start, word|
  times = "times = notes.join(\" \").scan(/\\d\\d:\\d\\d/)\n"
  days = "bacon_days = notes.count { |note| note.match?(/#{word}/i) }"
  [[start + times, 0], [start + "times = notes.map { |note| note.scan(/\\d\\d:\\d\\d/) }\n" + days, 1],
   [start + "times = notes.join(\" \").scan(/(\\d\\d):(\\d\\d)/)\n" + days, 2],
   [start + "times = notes.join(\" \").scan(/\\d+/)\n" + days, 2],
   *["scan(/\\d:\\d/)", "match(/\\d\\d:\\d\\d/)", "[/\\d\\d:\\d\\d/]"].map do |call|
     [start + "times = notes.join(\" \")#{"." unless call.start_with?("[")}#{call}\n" + days, 3]
   end,
   [start + times + days.sub("/i)", "/)"), 4], [start + times + days.sub("count", "select"), 5], [start + times + "bacon_days = notes.count", 5],
   [start + %(times = ["07:45", "10:15", "12:30"]\nbacon_days = 2), 6]].freeze
end
REGEX_FEEDBACK = REGEX_CASES.(%(notes = ["Breakfast at 07:45: Bacon", "Snack at 10:15: apple", "Lunch at 12:30: bacon and egg", "Evening: not hungry"]\n), "bacon")
REGEX_FEEDBACK_DE = IN_GERMAN.(REGEX_CASES.(%(notes = ["Frühstück um 07:45: Speck", "Znüni um 10:15: Apfel", "Mittag um 12:30: speck und Ei", "Abend: kein Hunger"]\n), "speck"),
                               { notes: "notizen", note: "notiz", times: "zeiten", bacon_days: "speck_tage" })

# formatieren: no name; no join; joined with a space, and with '\n' in single
# quotes; a break after the last line; the price with to_s; no widths, a
# space too many; typed in
FORMATIEREN_START = %(shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }\n)
FORMATIEREN_LINES = %(shopping.map { |item, price| item.ljust(10) + format("%7.2f", price) })
FORMATIEREN_FEEDBACK = [
  [FORMATIEREN_START + FORMATIEREN_LINES + %(.join("\\n")), 0], [FORMATIEREN_START + "list = " + FORMATIEREN_LINES, 1],
  [FORMATIEREN_START + "list = " + FORMATIEREN_LINES + %(.join(" ")), 2], [FORMATIEREN_START + "list = " + FORMATIEREN_LINES + %(.join('\\n')), 2],
  [FORMATIEREN_START + "list = " + FORMATIEREN_LINES + %(.join("\\n") + "\\n"), 3],
  [FORMATIEREN_START + %(list = shopping.map { |item, price| item.ljust(10) + price.to_s.rjust(7) }.join("\\n")), 4],
  [FORMATIEREN_START + %(list = shopping.map { |item, price| item + " " + format("%.2f", price) }.join("\\n")), 5],
  [FORMATIEREN_START + %(list = shopping.map { |item, price| item.ljust(10) + " " + format("%7.2f", price) }.join("\\n")), 5],
  [FORMATIEREN_START + %(list = shopping.map { |item, price| item.rjust(10) + format("%7.2f", price) }.join("\\n")), 5]
].freeze
FORMATIEREN_WORDS = { shopping: "einkauf", list: "zettel", item: "artikel", price: "preis", Bacon: "Speck", Bread: "Brot", Honey: "Honig" }.freeze
FORMATIEREN_FEEDBACK_DE = IN_GERMAN.(FORMATIEREN_FEEDBACK, FORMATIEREN_WORDS)

# unicode: one variable only; length for what people see; two numbers, and
# the wrong order; the list turned round; no join; reverse on the string; typed in
UNICODE_START = %(posts = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]\n)
UNICODE_SIZES = %(sizes = posts.map { |post| [post.bytesize, post.length, post.grapheme_clusters.length] }\n)
UNICODE_BACKWARDS = "backwards = posts.map { |post| post.grapheme_clusters.reverse.join }"
UNICODE_FEEDBACK = [
  [UNICODE_START + UNICODE_SIZES, 0], [UNICODE_START + %(sizes = posts.map { |post| [post.bytesize, post.length, post.chars.length] }\n) + UNICODE_BACKWARDS, 1],
  [UNICODE_START + %(sizes = posts.map { |post| [post.bytesize, post.length] }\n) + UNICODE_BACKWARDS, 2],
  [UNICODE_START + %(sizes = posts.map { |post| [post.length, post.bytesize, post.grapheme_clusters.length] }\n) + UNICODE_BACKWARDS, 2],
  [UNICODE_START + UNICODE_SIZES + "backwards = posts.reverse", 3],
  [UNICODE_START + UNICODE_SIZES + "backwards = posts.map { |post| post.grapheme_clusters.reverse }", 4],
  [UNICODE_START + UNICODE_SIZES + "backwards = posts.map { |post| post.reverse }", 5],
  [UNICODE_START + %(sizes = [[8, 7, 7], [9, 3, 3], [14, 4, 3], [14, 8, 7], [18, 5, 1]]\n) + UNICODE_BACKWARDS, 6]
].freeze
UNICODE_FEEDBACK_DE = IN_GERMAN.(UNICODE_FEEDBACK, { posts: "nachrichten", post: "text", sizes: "groessen", backwards: "rueckwaerts" })

# zeit: one variable only; wday's number; the short name (de: strftime's
# English); an array that begins with Monday; the dates swapped; no to_i; typed in
ZEIT_CASES = lambda do |start, weekday, monday_first, *wrong_words|
  days = "days_until = (Date.new(2026, 12, 24) - Date.new(2026, 11, 2)).to_i"
  [[start + weekday, 0], [start + "weekday = release.wday\n" + days, 1], *wrong_words.map { |word| [start + word + days, 2] },
   [start + "weekday = %w[#{monday_first}][release.wday]\n" + days, 3],
   [start + weekday + "days_until = (Date.new(2026, 11, 2) - Date.new(2026, 12, 24)).to_i", 4],
   [start + weekday + "days_until = Date.new(2026, 11, 2) - Date.new(2026, 12, 24)", 4],
   [start + weekday + "days_until = Date.new(2026, 12, 24) - Date.new(2026, 11, 2)", 5], [start + weekday + "days_until = 52", 6]].freeze
end
ZEIT_START = %(require "date"\nrelease = Date.new(1995, 12, 21)\n)
ZEIT_FEEDBACK = ZEIT_CASES.(ZEIT_START, %(weekday = release.strftime("%A")\n), "Monday Tuesday Wednesday Thursday Friday Saturday Sunday",
                            %(weekday = release.strftime("%a")\n), %(weekday = release.strftime("%A").downcase\n))
ZEIT_FEEDBACK_DE = IN_GERMAN.(ZEIT_CASES.(ZEIT_START, "weekday = %w[Sonntag Montag Dienstag Mittwoch Donnerstag Freitag Samstag][release.wday]\n",
                                          "Montag Dienstag Mittwoch Donnerstag Freitag Samstag Sonntag",
                                          %(weekday = release.strftime("%A")\n), %(weekday = release.strftime("%a")\n)),
                              { release: "veroeffentlicht", weekday: "wochentag", days_until: "tage_bis" })

# methoden: no method; puts for the value, and an empty method; doubled; ^ for
# "to the power of"; a fixed 9 and a fixed 81
METHODEN_BODY = ->(body) { %(def square(number)\n  #{body}\nend\n\nsquare(9)) }
METHODEN_FEEDBACK = [
  [%(9 * 9), 0], [%(# def square(number)\nnumber = 9\nnumber * number\n# end), 0],
  [METHODEN_BODY.("puts number * number"), 1], [METHODEN_BODY.("# ..."), 1],
  [METHODEN_BODY.("number + number"), 2], [METHODEN_BODY.("number * 2"), 2], [METHODEN_BODY.("number ^ 2"), 3],
  [METHODEN_BODY.("9 * 9"), 4], [METHODEN_BODY.("number * 9"), 4]
].freeze
METHODEN_FEEDBACK_DE = IN_GERMAN.(METHODEN_FEEDBACK, { square: "quadrat", number: "zahl" })

# bloecke: no method; the results not kept (times, each, the array not
# returned, while); from 0; the numbers without yield; one too few
BLOECKE_BODY = ->(body) { %(def repeat(n)\n  #{body}\nend\n\nrepeat(4) { |i| i * i }) }
BLOECKE_FEEDBACK = [
  [%((1..4).map { |i| i * i }), 0], [BLOECKE_BODY.("n.times { |i| yield(i + 1) }"), 1],
  [BLOECKE_BODY.("results = []\n  (1..n).each { |i| results << yield(i) }"), 1], [BLOECKE_BODY.("i = 1\n  while i <= n\n    yield(i)\n    i += 1\n  end"), 1],
  [BLOECKE_BODY.("n.times.map { |i| yield(i) }"), 2], [BLOECKE_BODY.("results = []\n  (0..n).each { |i| results << yield(i) }\n  results"), 2],
  [BLOECKE_BODY.("results = []\n  (1..n).each { |i| results << i }\n  results"), 3], [BLOECKE_BODY.("(1..n).to_a"), 3],
  [BLOECKE_BODY.("(1...n).map { |i| yield(i) }"), 4],
  [BLOECKE_BODY.("results = []\n  i = 1\n  while i < n\n    results << yield(i)\n    i += 1\n  end\n  results"), 4]
].freeze
BLOECKE_FEEDBACK_DE = IN_GERMAN.(BLOECKE_FEEDBACK, { repeat: "wiederhole", results: "ergebnisse" })

# geheimschrift: no method; puts for the value; no join; each for map, and the
# whole text given to shift_letter; everything shifted; no way round after z
GEHEIM_BODY = ->(body) { %(def caesar(text, key)\n  #{body}\nend\n\ncaesar("fox!", 1)) }
GEHEIM_FEEDBACK = [
  [%("hello, fox!".chars.map { |c| shift_letter(c, 1) }.join), 0],
  [GEHEIM_BODY.("puts text.chars.map { |c| shift_letter(c, key) }.join"), 1], [GEHEIM_BODY.("text.chars.map { |c| shift_letter(c, key) }"), 2],
  [GEHEIM_BODY.("text.chars.each { |c| shift_letter(c, key) }.join"), 3], [GEHEIM_BODY.("shift_letter(text, key)"), 3],
  [GEHEIM_BODY.("text.chars.map { |c| (c.ord + key).chr }.join"), 4],
  [GEHEIM_BODY.(%(text.chars.map { |c| ("a".."z").include?(c) ? (c.ord + key).chr : c }.join)), 5]
].freeze
GEHEIM_FEEDBACK_DE = IN_GERMAN.(GEHEIM_FEEDBACK, { shift_letter: "verschieben", key: "schluessel" })

# roda: puts in place of the value (Roda answers an empty block with a 404);
# still a comment, no Integer, another word; no interpolation; the 5 typed
# in; the bacon missing
RODA_KIOSK = ->(route) { %(install_gem "roda"\nrequire "roda"\nclass Kiosk < Roda\n  route do |r|\n    r.root do\n      "<h1>Kiosk</h1>"\n    end\n#{route}\n  end\nend\nshow_browser Kiosk, "/order/5") }
RODA_ORDER = ->(line, at = %("order", Integer)) { RODA_KIOSK.(%(    r.get #{at} do |amount|\n      #{line}\n    end)) }
RODA_FEEDBACK = [
  [RODA_ORDER.(%(puts "\#{amount} strips of bacon, coming right up!")), 0],
  [RODA_KIOSK.(%(    # r.get "order", Integer do |amount|\n    #   puts "\#{amount} strips of bacon"\n    # end)), 1],
  [RODA_ORDER.(%("\#{amount} strips of bacon, coming right up!"), %("order")), 1],
  [RODA_ORDER.(%("\#{amount} strips of bacon, coming right up!"), %("orders", Integer)), 1],
  [RODA_ORDER.(%('\#{amount} strips of bacon, coming right up!')), 2], [RODA_ORDER.(%("amount strips of bacon, coming right up!")), 2],
  [RODA_ORDER.(%("5 strips of bacon, coming right up!")), 3], [RODA_ORDER.(%("bacon, coming right up!")), 3],
  [RODA_ORDER.(%("\#{amount}")), 4], [RODA_ORDER.("amount.to_s"), 4]
].freeze
RODA_FEEDBACK_DE = IN_GERMAN.(RODA_FEEDBACK, { order: "bestellung", orders: "bestellungen", amount: "anzahl", bacon: "Speck" })

# rails: the route a comment, or to a controller there is none of; to the
# diner's; the action a comment, or under another name; a bare string as in
# Sinatra, and puts; other words. The class and its actions outlive an attempt
# (as on the page), so each starts without the controller, like a fresh page.
RAILS_TRY = lambda do |route, body|
  %(Object.send(:remove_const, :KitchenController) if defined?(KitchenController)\nRails.root.join("config/routes.rb").write(<<~RUBY)\n  Rails.application.routes.draw do\n    root "diner#home"\n    get "/menu" => "diner#menu", as: :menu\n    get "/hello/:name" => "diner#hello"\n    #{route}\n  end\nRUBY\nDinerApp.reload_routes!\n\nclass KitchenController < ActionController::Base\n#{body}\nend\n\nshow_browser DinerApp, "/bacon")
end
RAILS_ROUTE = %(get "/bacon" => "kitchen#bacon")
RAILS_ACTION = ->(line, name = "bacon") { "  def #{name}\n    #{line}\n  end" }
RAILS_RENDER = RAILS_ACTION.(%(render plain: "CHUNKY BACON!"))
RAILS_FEEDBACK = [
  [RAILS_TRY.("# #{RAILS_ROUTE}", RAILS_RENDER), 0], [RAILS_TRY.(%(get "/bacon" => "kitchens#bacon"), RAILS_RENDER), 0],
  [RAILS_TRY.(%(get "/bacon" => "diner#home"), RAILS_RENDER), 1], [RAILS_TRY.(%(get "/bacon" => "kitchen#cook"), RAILS_RENDER), 1],
  [RAILS_TRY.(RAILS_ROUTE, %(  # def bacon\n  #   render plain: "CHUNKY BACON!"\n  # end)), 2],
  [RAILS_TRY.(RAILS_ROUTE, RAILS_ACTION.(%(render plain: "CHUNKY BACON!"), "show")), 2],
  [RAILS_TRY.(RAILS_ROUTE, RAILS_ACTION.(%("CHUNKY BACON!"))), 3], [RAILS_TRY.(RAILS_ROUTE, RAILS_ACTION.(%(puts "CHUNKY BACON!"))), 3],
  [RAILS_TRY.(RAILS_ROUTE, RAILS_ACTION.(%(render plain: "..."))), 4], [RAILS_TRY.(RAILS_ROUTE, RAILS_ACTION.(%(render plain: "Chunky Bacon!"))), 4]
].freeze
RAILS_FEEDBACK_DE = IN_GERMAN.(RAILS_FEEDBACK, { DinerApp: "ImbissApp", KitchenController: "KuecheController", kitchen: "kueche", kitchens: "kuechen", diner: "imbiss",
                                                 home: "start", menu: "speisekarte", hello: "hallo", bacon: "speck" })

# http: no name; the answer not parsed; another gem; the newest version's
# downloads; puts, and the whole hash
HTTP_GET = ->(gem = "sinatra") { %(Net::HTTP.get(URI("https://rubygems.org/api/v1/gems/#{gem}.json"))) }
HTTP_INFO = %(require "net/http"\nrequire "json"\ninfo = JSON.parse(#{HTTP_GET.()})\n)
HTTP_FEEDBACK = [
  [%(require "net/http"\nrequire "json"\nJSON.parse(#{HTTP_GET.()})["downloads"]), 0],
  [%(require "net/http"\nrequire "json"\ninfo = #{HTTP_GET.()}\ninfo["downloads"]), 1],
  [%(require "net/http"\nrequire "json"\ninfo = JSON.parse(#{HTTP_GET.("rack")})\ninfo["downloads"]), 2],
  [HTTP_INFO + %(info["version_downloads"]), 3],
  [HTTP_INFO + %(puts info["downloads"]), 4], [HTTP_INFO + "info", 4]
].freeze

# bigdecimal: no name; floats; the strings themselves; fractions; one of
# each; a price forgotten; the sum typed in, the prices in a comment at most
BIG_FEEDBACK = [
  [%("4.20".to_d * 3 + "1.15".to_d * 2 + "3.80".to_d), 0], [%(total = 4.20 * 3 + 1.15 * 2 + 3.80), 1],
  [%(total = "4.20" * 3 + "1.15" * 2 + "3.80"), 2], [%(total = "4.20".to_r * 3 + "1.15".to_r * 2 + "3.80".to_r), 3],
  [%(total = "4.20".to_d + "1.15".to_d + "3.80".to_d), 4], [%(total = "4.20".to_d * 3 + "1.15".to_d * 2), 5],
  [%(total = "18.70".to_d), 6], [%(total = "18.70".to_d   # 4.20 * 3 + 1.15 * 2 + 3.80), 6]
].map { |code, k| [%(require "bigdecimal/util"\n#{code}), k] }.freeze

FEEDBACK_WRONG = {
  "roda" => { "en" => RODA_FEEDBACK, "de" => RODA_FEEDBACK_DE },
  "rails" => { "en" => RAILS_FEEDBACK, "de" => RAILS_FEEDBACK_DE },
  "http" => { "en" => HTTP_FEEDBACK, "de" => HTTP_FEEDBACK },
  "bigdecimal" => { "en" => BIG_FEEDBACK, "de" => BIG_FEEDBACK },
  "muster" => { "en" => MUSTER_FEEDBACK, "de" => MUSTER_FEEDBACK_DE },
  "arrays" => { "en" => ARRAYS_FEEDBACK, "de" => ARRAYS_FEEDBACK_DE },
  "bereiche" => { "en" => BEREICHE_FEEDBACK, "de" => BEREICHE_FEEDBACK_DE },
  "zufall" => { "en" => ZUFALL_FEEDBACK, "de" => ZUFALL_FEEDBACK_DE },
  "hashes" => { "en" => HASHES_FEEDBACK, "de" => HASHES_FEEDBACK_DE },
  "mengen" => { "en" => MENGEN_FEEDBACK, "de" => MENGEN_FEEDBACK_DE },
  "iteratoren" => { "en" => ITERATOREN_FEEDBACK, "de" => ITERATOREN_FEEDBACK_DE },
  "reduce" => { "en" => REDUCE_FEEDBACK, "de" => REDUCE_FEEDBACK_DE },
  "listen" => { "en" => LISTEN_FEEDBACK, "de" => LISTEN_FEEDBACK_DE },
  "symbole" => { "en" => SYMBOLE_FEEDBACK, "de" => SYMBOLE_FEEDBACK_DE },
  "sortieren" => { "en" => SORTIEREN_FEEDBACK, "de" => SORTIEREN_FEEDBACK_DE },
  "regex" => { "en" => REGEX_FEEDBACK, "de" => REGEX_FEEDBACK_DE },
  "formatieren" => { "en" => FORMATIEREN_FEEDBACK, "de" => FORMATIEREN_FEEDBACK_DE },
  "unicode" => { "en" => UNICODE_FEEDBACK, "de" => UNICODE_FEEDBACK_DE },
  "zeit" => { "en" => ZEIT_FEEDBACK, "de" => ZEIT_FEEDBACK_DE },
  "methoden" => { "en" => METHODEN_FEEDBACK, "de" => METHODEN_FEEDBACK_DE },
  "bloecke" => { "en" => BLOECKE_FEEDBACK, "de" => BLOECKE_FEEDBACK_DE },
  "geheimschrift" => { "en" => GEHEIM_FEEDBACK, "de" => GEHEIM_FEEDBACK_DE },
  "bundler" => { "en" => BUNDLER_FEEDBACK, "de" => BUNDLER_FEEDBACK_DE },
  "html" => { "en" => HTML_FEEDBACK, "de" => HTML_FEEDBACK_DE },
  "rack" => { "en" => RACK_FEEDBACK, "de" => RACK_FEEDBACK_DE },
  "sinatra" => { "en" => SINATRA_FEEDBACK, "de" => SINATRA_FEEDBACK_DE },
  "dateien" => { "en" => DATEIEN_FEEDBACK, "de" => DATEIEN_FEEDBACK_DE },
  "dateien#bonus" => { "en" => DATEIEN_BONUS_FEEDBACK, "de" => DATEIEN_BONUS_FEEDBACK_DE },
  "gems" => { "en" => GEMS_FEEDBACK, "de" => GEMS_FEEDBACK_DE },
  "irb" => { "en" => IRB_FEEDBACK, "de" => IRB_FEEDBACK_DE },
  "doku" => { "en" => DOKU_FEEDBACK, "de" => DOKU_FEEDBACK_DE },
  "module" => { "en" => MODULE_FEEDBACK, "de" => MODULE_FEEDBACK_DE },
  "operatoren" => { "en" => OPERATOREN_FEEDBACK, "de" => OPERATOREN_FEEDBACK_DE },
  "klassen" => { "en" => KLASSEN_FEEDBACK, "de" => KLASSEN_FEEDBACK_DE },
  "vererbung" => { "en" => VERERBUNG_FEEDBACK, "de" => VERERBUNG_FEEDBACK_DE },
  "markov" => { "en" => MARKOV_FEEDBACK, "de" => MARKOV_FEEDBACK_DE },
  "struct" => { "en" => STRUCT_FEEDBACK, "de" => STRUCT_FEEDBACK_DE },
  "aehnlich" => { "en" => AE_FEEDBACK, "de" => AE_FEEDBACK_DE },
  "lebensspiel" => { "en" => LIFE_FEEDBACK, "de" => LIFE_FEEDBACK_DE },
  "stapel" => { "en" => STAPEL_FEEDBACK, "de" => STAPEL_FEEDBACK_DE },
  "labyrinth" => { "en" => LAB_FEEDBACK, "de" => LAB_FEEDBACK_DE },
  "kombinatorik" => { "en" => KOMBI_FEEDBACK, "de" => KOMBI_FEEDBACK_DE },
  "backtracking" => { "en" => BACKTRACK_FEEDBACK, "de" => BACKTRACK_FEEDBACK_DE },
  "turtle" => { "en" => TURTLE_FEEDBACK, "de" => TURTLE_FEEDBACK_DE },
  "sortierverfahren" => { "en" => SORTIER_FEEDBACK, "de" => SORTIER_FEEDBACK_DE },
  "knobeln" => { "en" => KNOBELN_FEEDBACK, "de" => KNOBELN_FEEDBACK_DE },
  "enumeratoren" => { "en" => ENUM_FEEDBACK, "de" => ENUM_FEEDBACK_DE },
  "ausnahmen" => { "en" => AUSNAHMEN_FEEDBACK, "de" => AUSNAHMEN_FEEDBACK_DE },
  "rekursion" => { "en" => REKURSION_FEEDBACK, "de" => REKURSION_FEEDBACK_DE },
  "hallo" => {
    "en" => [[%(puts "Hello World"), 0], [%(puts "hello, world!"), 0], [%("Hello, World"), 0], [%(puts "Hi"), 1], [%(1 + 1), 1]],
    "de" => [[%(puts "Hallo Welt"), 0], [%(puts "hallo, welt!"), 0], [%("Hallo, Welt"), 0], [%(puts "Hi"), 1], [%(1 + 1), 1]]
  },
  "rechnen" => { "en" => RECHNEN_FEEDBACK, "de" => RECHNEN_FEEDBACK },
  "variablen" => {
    "en" => [[%(name = "Kaz"), 0], [%(age = 7), 0], [%(name = "Kaz"\n# age = 7), 0],
             [%(name = "Kaz"\nage = "7"), 1], [%(name = "Kaz"\nage = 7.5), 2], [%(name = ""\nage = 7), 3], [%(name = 7\nage = 7), 4]],
    "de" => [[%(name = "Kaz"), 0], [%(alter = 7), 0], [%(name = "Kaz"\n# alter = 7), 0],
             [%(name = "Kaz"\nalter = "7"), 1], [%(name = "Kaz"\nalter = 7.5), 2], [%(name = ""\nalter = 7), 3], [%(name = 7\nalter = 7), 4]]
  },
  "strings" => {
    "en" => [[S_EN.(%(puts "On the menu: " + favorite_food.upcase + "!")), 0], [S_EN.(%(puts "On the menu: CHUNKY BACON!")), 0],
             [S_EN.(%(puts "On the menu: CHUNKY BACON!"   # \#{favorite_food.upcase})), 0],
             [%(favorite_food = "CHUNKY BACON"\nputs "On the menu: \#{favorite_food}!"), 1], [S_EN.(%(puts "On the menu: \#{"CHUNKY BACON"}!")), 1],
             [S_EN.(%(puts 'On the menu: \#{favorite_food.upcase}!')), 2], [S_EN.(%(puts "On the menu: \#{favorite_food}!")), 3],
             [S_EN.(%(puts "On the menu: \#{favorite_food.upcase}")), 4], [S_EN.(%(puts "On the menu: \#{favorite_food}!".upcase)), 4]],
    "de" => [[S_DE.(%(puts "Heute im Angebot: " + lieblingsessen.upcase + "!")), 0], [S_DE.(%(puts "Heute im Angebot: CHUNKY BACON!")), 0],
             [S_DE.(%(puts "Heute im Angebot: CHUNKY BACON!"   # \#{lieblingsessen.upcase})), 0],
             [%(lieblingsessen = "CHUNKY BACON"\nputs "Heute im Angebot: \#{lieblingsessen}!"), 1], [S_DE.(%(puts "Heute im Angebot: \#{"CHUNKY BACON"}!")), 1],
             [S_DE.(%(puts 'Heute im Angebot: \#{lieblingsessen.upcase}!')), 2], [S_DE.(%(puts "Heute im Angebot: \#{lieblingsessen}!")), 3],
             [S_DE.(%(puts "Heute im Angebot: \#{lieblingsessen.upcase}")), 4], [S_DE.(%(puts "Heute im Angebot: \#{lieblingsessen}!".upcase)), 4]]
  },
  "wenn" => {
    "en" => [[W_EN.(%(# elsif number > 5\n  "medium"\n)), 0], [W_EN.("# elsif ...\n").sub("= 7", "= 3"), 0],
             [W_EN.(%(elseif number > 5\n  "medium"\n)), 1], [W_EN.(%(elsif number = 5\n  "medium"\n)), 2],
             [W_EN.(""), 3], [%(number = 7\nif number > 10\n  "big"\nend\nif number > 5\n  "medium"\nelse\n  "small"\nend), 3],
             # "small" turned into "medium", behind an elsif that never holds
             [%(number = 7\nif number > 10\n  "big"\nelsif number > 100\n  "huge"\nelse\n  "medium"\nend), 4],
             [W_EN.(%(elsif number > 8\n  "medium"\n)), 5], [W_EN.(%(elsif number > 5\n)), 4]],
    "de" => [[W_DE.(%(# elsif zahl > 5\n  "mittel"\n)), 0], [W_DE.("# elsif ...\n").sub("= 7", "= 3"), 0],
             [W_DE.(%(elseif zahl > 5\n  "mittel"\n)), 1], [W_DE.(%(elsif zahl = 5\n  "mittel"\n)), 2],
             [W_DE.(""), 3], [%(zahl = 7\nif zahl > 10\n  "gross"\nend\nif zahl > 5\n  "mittel"\nelse\n  "klein"\nend), 3],
             [%(zahl = 7\nif zahl > 10\n  "gross"\nelsif zahl > 100\n  "riesig"\nelse\n  "mittel"\nend), 4],
             [W_DE.(%(elsif zahl > 8\n  "mittel"\n)), 5], [W_DE.(%(elsif zahl > 5\n)), 4]]
  },
  "schleifen" => { "en" => SCHLEIFEN_FEEDBACK, "de" => SCHLEIFEN_FEEDBACK },
  "gitter" => { "en" => GITTER_FEEDBACK, "de" => GITTER_FEEDBACK.map { |c, k| [c.gsub("winner", "sieger").gsub("board", "brett"), k] } },
  "fehler" => { "en" => FEHLER_FEEDBACK, "de" => FEHLER_FEEDBACK_DE },
  "brueche" => { "en" => BRUECHE_FEEDBACK, "de" => BRUECHE_FEEDBACK_DE },
  "zahlensysteme" => { "en" => ZAHLEN_FEEDBACK,
                       "de" => ZAHLEN_FEEDBACK.map { |c, k| [c.gsub("hex_to_rgb", "hex_zu_rgb").gsub("colour", "farbe"), k] } }
}
# from lesson 65 (three) on, a file per group of lessons, each with its
# samples and FEEDBACK_WRONG["<id>"] = { "en" => [...], "de" => [...] }
Dir[File.expand_path("feedback_wrong/*.rb", __dir__)].sort.each { |file| require file }
FEEDBACK_WRONG.freeze

# The TruffleRuby lesson's solutions (the same code in de and en), and wrong
# ones its check must refuse: a step too many, and the largest start
# instead of the longest chain.
TRUFFLERUBY_SOLUTIONS = [<<~'RUBY', <<~'RUBY'].freeze
  def collatz_steps(n)
    steps = 0
    until n == 1
      n = n.even? ? n / 2 : 3 * n + 1
      steps += 1
    end
    steps
  end

  def longest_collatz(limit)
    (1...limit).map { |start| [start, collatz_steps(start)] }.max_by { |_, steps| steps }
  end

  p collatz_steps(27)
  ms { p longest_collatz(10_000) }
RUBY
  def collatz_steps(n)
    return 0 if n == 1

    1 + collatz_steps(n.even? ? n / 2 : 3 * n + 1)
  end

  def longest_collatz(limit)
    best = [1, 0]
    (2...limit).each do |start|
      steps = collatz_steps(start)
      best = [start, steps] if steps > best[1]
    end
    best
  end

  p collatz_steps(27)
  ms { p longest_collatz(10_000) }
RUBY
TRUFFLERUBY_WRONG = [
  TRUFFLERUBY_SOLUTIONS.first.sub("steps = 0", "steps = 1"),
  TRUFFLERUBY_SOLUTIONS.first.sub("max_by { |_, steps| steps }", "max_by { |start, _| start }")
].freeze

# The IronRuby lesson's solutions: the loops of bacon_svg, and by index with
# ModuleMatrix. <<~'RUBY': the #{} are IronRuby's, not the harness's.
IRONRUBY_SOLUTIONS = [<<~'RUBY', <<~'RUBY'].freeze
    def qr_svg(text, cell = 6)
      level = QRCoder::QRCodeGenerator::ECCLevel.Q
      data = QRCoder::QRCodeGenerator.new.CreateQrCode(text, level)
      rects = []
      data.module_matrix.each_with_index do |row, y|
        row.each_with_index do |dark, x|
          rects << %(<rect x="#{x * cell}" y="#{y * cell}" width="#{cell}" height="#{cell}"/>) if dark
        end
      end
      size = data.module_matrix.count * cell
      %(<svg xmlns="http://www.w3.org/2000/svg" width="#{size}" ) +
        %(height="#{size}" style="background:#fff">#{rects.join}</svg>)
    end

    show_svg qr_svg("Chunky Bacon")
  RUBY
    def qr_svg(text, cell = 6)
      data = QRCoder::QRCodeGenerator.new.CreateQrCode(text, QRCoder::QRCodeGenerator::ECCLevel.Q)
      matrix = data.ModuleMatrix
      n = matrix.Count
      rects = (0...n).flat_map do |y|
        (0...n).select { |x| matrix[y][x] }.map do |x|
          %(<rect x="#{x * cell}" y="#{y * cell}" width="#{cell}" height="#{cell}"/>)
        end
      end
      %(<svg xmlns="http://www.w3.org/2000/svg" width="#{n * cell}" height="#{n * cell}">#{rects.join}</svg>)
    end

    qr_svg("Chunky Bacon").size
  RUBY

# ...and answers that look right but are not: a rect for every module, all
# rects on one spot, the light modules. Each must fail the check (the probe
# compares the rects with QRCoder's dark modules, not just their number).
# The Ruboto lesson's counter (lesson `ruboto`), as the starter has it, with
# +read+ for where onCreate takes the count from and +save+ for what
# onSaveInstanceState does with it (nil: no onSaveInstanceState)
def ruboto_counter(var, up, label, title, read:, save:)
  saving = save ? "\n  def onSaveInstanceState(out_state)\n    super\n    #{save}\n  end\n" : ""
  <<~RUBY
    require 'ruboto/widget'
    ruboto_import_widgets :LinearLayout, :TextView, :Button

    class CounterActivity
      def onCreate(bundle)
        super
        set_title '#{title}'
        #{var} = #{read}
        self.content_view = linear_layout orientation: :vertical, gravity: :center do
          #{label} = text_view text: #{var}.to_s, text_size: 64, gravity: :center
          button text: '+1', on_click_listener: proc { #{up} }
        end
      end

      def #{up}
        #{var} += 1
        #{label}.text = #{var}.to_s
      end
    #{saving}end
  RUBY
end

# Ruboto counters that must fail the check: saved but never read back, read
# but never saved, and one that starts at 3
RUBOTO_WRONG = [
  ruboto_counter("@count", "count_up", "@label", "Counter", read: "0", save: "out_state.putInt('count', @count)"),
  ruboto_counter("@count", "count_up", "@label", "Counter", read: "bundle ? bundle.getInt('count') : 0", save: nil),
  ruboto_counter("@count", "count_up", "@label", "Counter", read: "3", save: "out_state.putInt('count', @count)")
].freeze

IRONRUBY_WRONG = [
  %(rects << %(<rect x="\#{x * cell}" y="\#{y * cell}" width="\#{cell}" height="\#{cell}"/>)),
  %(rects << %(<rect x="0" y="0" width="\#{cell}" height="\#{cell}"/>) if dark),
  %(rects << %(<rect x="\#{x * cell}" y="\#{y * cell}" width="\#{cell}" height="\#{cell}"/>) unless dark)
].map { |line| IRONRUBY_SOLUTIONS.first.sub(/^ *rects << .*$/, "      " + line) }.freeze

SOLUTIONS = {
  "hallo" => {
    # other ways to show it: print, single quotes, two strings joined
    "de" => [%(puts "Hallo, Welt!"), %("Hallo, Welt!"), %(print "Hallo, Welt!"), %(puts 'Hallo, Welt!'), %(puts "Hallo, " + "Welt!")],
    "en" => [%(puts "Hello, World!"), %("Hello, World!"), %(print "Hello, World!"), %(puts 'Hello, World!'), %(puts "Hello, " + "World!")]
  },
  "rechnen" => {
    # the starter's line completed (its comment stays), the float in another place, and interpolation
    "de" => [%(puts 3 * 17 / 4.0), %(3 * 17 / 4.0), %((3 * 17).fdiv(4)),
             %(3 * 17 / 4.0   # drei Pizzas zu je 17 Franken – und jetzt durch vier teilen), %(3 * 17.0 / 4), %((3 * 17) / 4.0),
             %(puts "\#{3 * 17 / 4.0}"),
             # rounded to cents, the division first, to_f, the bill worked out by hand
             %((3 * 17 / 4.0).round(2)), %(3 * 17.fdiv(4)), %(puts 3 * 17 / 4.to_f), %(3 * (17 / 4.0)), %(51 / 4.0)],
    "en" => [%(puts 3 * 17 / 4.0), %(3 * 17 / 4.0), %((3 * 17).fdiv(4)),
             %(3 * 17 / 4.0   # three pizzas at 17 francs - now share the bill among four), %(3 * 17.0 / 4), %((3 * 17) / 4.0),
             %(puts "\#{3 * 17 / 4.0}"),
             # rounded to cents, the division first, to_f, the bill worked out by hand
             %((3 * 17 / 4.0).round(2)), %(3 * 17.fdiv(4)), %(puts 3 * 17 / 4.to_f), %(3 * (17 / 4.0)), %(51 / 4.0)]
  },
  "variablen" => {
    "de" => [%(name = "Kaz"\nalter = 7)],
    "en" => [%(name = "Kaz"\nage = 7)]
  },
  "strings" => {
    "de" => [%(lieblingsessen = "Chunky Bacon"\nputs "Heute im Angebot: \#{lieblingsessen.upcase}!"), %(lieblingsessen = "Chunky Bacon"\n"Heute im Angebot: \#{lieblingsessen.upcase}!"),
             # the "!" joined on, the capitals made first, upcase!, print
             S_DE.(%(puts "Heute im Angebot: \#{lieblingsessen.upcase}" + "!")), S_DE.(%(gericht = lieblingsessen.upcase\nputs "Heute im Angebot: \#{gericht}!")),
             S_DE.(%(lieblingsessen.upcase!\nputs "Heute im Angebot: \#{lieblingsessen}!")), S_DE.(%(print "Heute im Angebot: \#{lieblingsessen.upcase}!"))],
    "en" => [%(favorite_food = "Chunky Bacon"\nputs "On the menu: \#{favorite_food.upcase}!"), %(favorite_food = "Chunky Bacon"\n"On the menu: \#{favorite_food.upcase}!"),
             S_EN.(%(puts "On the menu: \#{favorite_food.upcase}" + "!")), S_EN.(%(dish = favorite_food.upcase\nputs "On the menu: \#{dish}!")),
             S_EN.(%(favorite_food.upcase!\nputs "On the menu: \#{favorite_food}!")), S_EN.(%(print "On the menu: \#{favorite_food.upcase}!"))]
  },
  "wenn" => {
    "de" => [%(zahl = 7\nif zahl > 10\n  puts "gross"\nelsif zahl > 5\n  puts "mittel"\nelse\n  puts "klein"\nend), %(zahl = 7\nif zahl > 10\n  "gross"\nelsif zahl > 5\n  "mittel"\nelse\n  "klein"\nend),
             # "Probier danach andere Zahlen aus": the check follows `zahl`
             %(zahl = 12\nif zahl > 10\n  puts "gross"\nelsif zahl > 5\n  puts "mittel"\nelse\n  puts "klein"\nend), %(zahl = 3\nif zahl > 10\n  "gross"\nelsif zahl > 5\n  "mittel"\nelse\n  "klein"\nend),
             %(zahl = 7\nif zahl > 10\n  "gross"\nelsif zahl > 5 && zahl <= 10\n  "mittel"\nelse\n  "klein"\nend),
             %(zahl = 7\nif zahl > 10\n  "gross"\nelsif zahl > 5 then "mittel"\nelse\n  "klein"\nend),
             %(zahl = 7\nif zahl > 10\n  "gross"\n# elsif ...\nelsif zahl >= 6\n  "mittel"\nelse\n  "klein"\nend),
             %(zahl = 10\nif zahl > 10\n  "gross"\nelsif zahl > 5\n  "mittel"\nelse\n  "klein"\nend),
             # a range asked, between?, the cases in another order, a decimal number, all on one line
             W_DE.(%(elsif (6..10).include?(zahl)\n  "mittel"\n)), W_DE.(%(elsif zahl.between?(6, 10)\n  "mittel"\n)),
             %(zahl = 7\nif zahl > 10\n  "gross"\nelsif zahl <= 5\n  "klein"\nelse\n  "mittel"\nend),
             W_DE.(%(elsif zahl > 5\n  "mittel"\n)).sub("= 7", "= 5.5"),
             %(zahl = 7\ngroesse = if zahl > 10 then "gross" elsif zahl > 5 then "mittel" else "klein" end\nputs groesse)],
    "en" => [%(number = 7\nif number > 10\n  puts "big"\nelsif number > 5\n  puts "medium"\nelse\n  puts "small"\nend), %(number = 7\nif number > 10\n  "big"\nelsif number > 5\n  "medium"\nelse\n  "small"\nend),
             %(number = 12\nif number > 10\n  puts "big"\nelsif number > 5\n  puts "medium"\nelse\n  puts "small"\nend), %(number = 3\nif number > 10\n  "big"\nelsif number > 5\n  "medium"\nelse\n  "small"\nend),
             # the gap filled in other ways: the upper limit spelt out, `then` on one line, the comment kept, 10 itself
             %(number = 7\nif number > 10\n  "big"\nelsif number > 5 && number <= 10\n  "medium"\nelse\n  "small"\nend),
             %(number = 7\nif number > 10\n  "big"\nelsif number > 5 then "medium"\nelse\n  "small"\nend),
             %(number = 7\nif number > 10\n  "big"\n# elsif ...\nelsif number >= 6\n  "medium"\nelse\n  "small"\nend),
             %(number = 10\nif number > 10\n  "big"\nelsif number > 5\n  "medium"\nelse\n  "small"\nend),
             W_EN.(%(elsif (6..10).include?(number)\n  "medium"\n)), W_EN.(%(elsif number.between?(6, 10)\n  "medium"\n)),
             %(number = 7\nif number > 10\n  "big"\nelsif number <= 5\n  "small"\nelse\n  "medium"\nend),
             W_EN.(%(elsif number > 5\n  "medium"\n)).sub("= 7", "= 5.5"),
             %(number = 7\nsize = if number > 10 then "big" elsif number > 5 then "medium" else "small" end\nputs size)]
  },
  "schleifen" => {
    "de" => [%(5.times do\n  puts "Chunky Bacon!"\nend), %(5.times.map { "Chunky Bacon!" }),
             %(# let's print the message\n5.times { puts 'Chunky Bacon!' }),
             # "exactly five times": the loops the lesson showed (and for); a comment naming one is no loop
             %((1..5).each { puts "Chunky Bacon!" }), %(1.upto(5) { |i| puts "Chunky Bacon!" }),
             %(i = 0\nwhile i < 5\n  puts "Chunky Bacon!"\n  i += 1\nend), %(for i in 1..5\n  puts "Chunky Bacon!"\nend),
             %(5.downto(1) { puts "Chunky Bacon!" }), %(1.step(5) { puts "Chunky Bacon!" }),
             %(n = 0\nuntil n == 5\n  puts "Chunky Bacon!"\n  n += 1\nend), %((1..5).map { puts "Chunky Bacon!" })],
    "en" => [%(5.times do\n  puts "Chunky Bacon!"\nend), %(5.times.map { "Chunky Bacon!" }),
             # "exactly five times": the loops the lesson showed (and for); a comment naming one is no loop
             %((1..5).each { puts "Chunky Bacon!" }), %(1.upto(5) { |i| puts "Chunky Bacon!" }),
             %(i = 0\nwhile i < 5\n  puts "Chunky Bacon!"\n  i += 1\nend), %(for i in 1..5\n  puts "Chunky Bacon!"\nend),
             %(5.downto(1) { puts "Chunky Bacon!" }), %(1.step(5) { puts "Chunky Bacon!" }),
             %(n = 0\nuntil n == 5\n  puts "Chunky Bacon!"\n  n += 1\nend), %((1..5).map { puts "Chunky Bacon!" })]
  },
  "arrays" => {
    "de" => [%(fruehstueck = ["Ei", "Brot"]\nfruehstueck << "Speck"\nputs fruehstueck.sort.join(", ")), %(fruehstueck = ["Ei", "Brot"]\nfruehstueck << "Speck"\nfruehstueck.sort.join(", "))],
    "en" => [%(breakfast = ["egg", "toast"]\nbreakfast << "bacon"\nputs breakfast.sort.join(", ")), %(breakfast = ["egg", "toast"]\nbreakfast << "bacon"\nbreakfast.sort.join(", "))]
  },
  "hashes" => {
    "de" => [%(fuchs = { name: "Chunky", essen: "Speck" }\nfuchs[:alter] = 3\nfuchs)],
    "en" => [%(fox = { name: "Chunky", food: "bacon" }\nfox[:age] = 3\nfox)]
  },
  "iteratoren" => {
    "de" => [%(punkte = [72, 45, 88, 91, 30, 60]\nbestanden = punkte.select { |punkt| punkt >= 60 }\nmit_bonus = bestanden.map { |punkt| punkt + 5 }),
             %(punkte = [72, 45, 88, 91, 30, 60]\nbestanden = punkte.select { _1 >= 60 }\nmit_bonus = bestanden.map { |p| p + 5 }\np mit_bonus)],
    "en" => [%(scores = [72, 45, 88, 91, 30, 60]\npassed = scores.select { |score| score >= 60 }\nwith_bonus = passed.map { |score| score + 5 }),
             %(scores = [72, 45, 88, 91, 30, 60]\npassed = scores.select { _1 >= 60 }\nwith_bonus = passed.map { |s| s + 5 }\np with_bonus)]
  },
  "sortieren" => {
    "de" => ["punkte = { \"Isi\" => 42, \"Kaz\" => 17, \"Chunky\" => 42, \"Bo\" => 8, \"Mo\" => 17 }\n\nrangliste = punkte.sort_by { |name, p| [-p, name] }.map { |name, p| name }\nletzter = punkte.min_by { |name, p| p }.first",
             "punkte = { \"Isi\" => 42, \"Kaz\" => 17, \"Chunky\" => 42, \"Bo\" => 8, \"Mo\" => 17 }\nrangliste = punkte.sort { |(n1, p1), (n2, p2)| [p2, n1] <=> [p1, n2] }.map(&:first)\nletzter = punkte.min_by { |_, pkt| pkt }[0]\np rangliste"],
    "en" => ["scores = { \"Isi\" => 42, \"Kaz\" => 17, \"Chunky\" => 42, \"Bo\" => 8, \"Mo\" => 17 }\n\nranking = scores.sort_by { |name, points| [-points, name] }.map { |name, points| name }\nlast_place = scores.min_by { |name, points| points }.first",
             "scores = { \"Isi\" => 42, \"Kaz\" => 17, \"Chunky\" => 42, \"Bo\" => 8, \"Mo\" => 17 }\nranking = scores.sort { |(n1, p1), (n2, p2)| [p2, n1] <=> [p1, n2] }.map(&:first)\nlast_place = scores.min_by { |_, pts| pts }[0]\np ranking"]
  },
  "zeit" => {
    "de" => ["require \"date\"\nveroeffentlicht = Date.new(1995, 12, 21)\n\nwochentag = %w[Sonntag Montag Dienstag Mittwoch Donnerstag Freitag Samstag][veroeffentlicht.wday]\ntage_bis = (Date.new(2026, 12, 24) - Date.new(2026, 11, 2)).to_i",
             "require \"date\"\nveroeffentlicht = Date.new(1995, 12, 21)\nnamen = %w[Sonntag Montag Dienstag Mittwoch Donnerstag Freitag Samstag]\nwochentag = namen[veroeffentlicht.wday]\ntage_bis = Integer(Date.new(2026, 12, 24) - Date.new(2026, 11, 2))\np wochentag"],
    "en" => ["require \"date\"\nrelease = Date.new(1995, 12, 21)\n\nweekday = release.strftime(\"%A\")\ndays_until = (Date.new(2026, 12, 24) - Date.new(2026, 11, 2)).to_i",
             "require \"date\"\nrelease = Date.new(1995, 12, 21)\nweekday = %w[Sunday Monday Tuesday Wednesday Thursday Friday Saturday][release.wday]\ndays_until = (Date.new(2026, 12, 24) - Date.new(2026, 11, 2)).to_i\np days_until"]
  },
  "rekursion" => {
    "de" => ["def hoch(basis, exponent)\n  return 1 if exponent == 0\n  basis * hoch(basis, exponent - 1)\nend\n\nhoch(2, 10)",
             "def hoch(basis, exponent)\n  if exponent.zero?\n    1\n  else\n    basis * hoch(basis, exponent - 1)\n  end\nend\np hoch(2, 10)",
             "def hoch(basis, exponent) = exponent.zero? ? 1 : basis * hoch(basis, exponent - 1)\n\nputs hoch(2, 10)",
             "def hoch basis, exponent\n  return 1 if exponent == 0\n  basis * hoch(basis, exponent - 1)\nend\n\nhoch(2, 10)",
             "def hoch(basis, exponent)\nif exponent == 0\nreturn 1\nend\nbasis * hoch(basis, exponent - 1)\nend\n\nhoch(2, 10)",
             "def hoch(basis, exponent)\n  @potenzen ||= {}\n  @potenzen[[basis, exponent]] ||=\n    (exponent.zero? ? 1 : basis * hoch(basis, exponent - 1))\nend\n\nhoch(2, 10)",
             "def hoch(basis, exponent)\n  return 1 if exponent == 0 # Basisfall\n  haelfte = hoch(basis, exponent / 2)\n  exponent.even? ? haelfte * haelfte : basis * haelfte * haelfte\nend\n\nhoch(2, 10)"],
    "en" => ["def power(base, exponent)\n  return 1 if exponent == 0\n  base * power(base, exponent - 1)\nend\n\npower(2, 10)",
             "def power(base, exponent)\n  if exponent.zero?\n    1\n  else\n    base * power(base, exponent - 1)\n  end\nend\np power(2, 10)",
             "def power(base, exponent) = exponent.zero? ? 1 : base * power(base, exponent - 1)\n\nputs power(2, 10)",
             # no parentheses around the parameters
             "def power base, exponent\n  return 1 if exponent == 0\n  base * power(base, exponent - 1)\nend\n\npower(2, 10)",
             # the self-call with an explicit receiver (.power is not .pow)
             "def power(base, exponent)\n  return 1 if exponent == 0\n  base * self.power(base, exponent - 1)\nend\n\npower(2, 10)",
             # no indentation at all: the if's end sits at column zero too
             "def power(base, exponent)\nif exponent == 0\nreturn 1\nend\nbase * power(base, exponent - 1)\nend\n\npower(2, 10)",
             # memoised: the earlier probes fill the cache
             "def power(base, exponent)\n  @powers ||= {}\n  @powers[[base, exponent]] ||=\n    (exponent.zero? ? 1 : base * power(base, exponent - 1))\nend\n\npower(2, 10)",
             # halving the exponent, with a comment that names the step
             "def power(base, exponent)\n  return 1 if exponent == 0 # base case\n  half = power(base, exponent / 2)\n  exponent.even? ? half * half : base * half * half\nend\n\npower(2, 10)"]
  },
  "muster" => {
    "de" => ["5.downto(1) do |zeile|\n  puts \"#\" * zeile\nend",
             "puts (1..5).to_a.reverse.map { |n| \"#\" * n }",
             # "use a loop": while and for count too (lesson schleifen)
             "n = 5\nwhile n > 0\n  puts \"#\" * n\n  n -= 1\nend", "n = 5\nuntil n == 0\n  puts \"#\" * n\n  n -= 1\nend", "for n in [5, 4, 3, 2, 1]\n  puts \"#\" * n\nend"],
    "en" => ["5.downto(1) do |row|\n  puts \"#\" * row\nend",
             "puts (1..5).to_a.reverse.map { |n| \"#\" * n }",
             "n = 5\nwhile n > 0\n  puts \"#\" * n\n  n -= 1\nend", "n = 5\nuntil n == 0\n  puts \"#\" * n\n  n -= 1\nend", "for n in [5, 4, 3, 2, 1]\n  puts \"#\" * n\nend"]
  },
  "geheimschrift" => {
    "de" => ["def caesar(text, schluessel)\n  text.chars.map { |z| verschieben(z, schluessel) }.join\nend\n\ncaesar(\"hallo, fuchs!\", 1)",
             "def caesar(text, schluessel)\n  text.gsub(/[a-z]/) { |z| ((z.ord - 97 + schluessel) % 26 + 97).chr }\nend\np caesar(\"hallo, fuchs!\", 1)"],
    "en" => ["def caesar(text, key)\n  text.chars.map { |c| shift_letter(c, key) }.join\nend\n\ncaesar(\"hello, fox!\", 1)",
             "def caesar(text, key)\n  text.gsub(/[a-z]/) { |c| ((c.ord - 97 + key) % 26 + 97).chr }\nend\np caesar(\"hello, fox!\", 1)"]
  },
  "knobeln" => {
    "de" => ["def vollkommen?(n)\n  teiler = (1...n).select { |t| n % t == 0 }\n  teiler.sum == n\nend\n\n(1..500).select { |n| vollkommen?(n) }",
             "def vollkommen?(n)\n  (1..n / 2).select { |t| (n % t).zero? }.sum == n\nend\np (1..500).select { |n| vollkommen?(n) }",
             # a while loop, all divisors with n itself against 2 * n, and only up to the square root
             "def vollkommen?(n)\n  summe = 0\n  t = 1\n  while t < n\n    summe += t if n % t == 0\n    t += 1\n  end\n  summe == n\nend\n\nputs (1..500).select { |n| vollkommen?(n) }.inspect",
             "def vollkommen?(n) = (1..n).select { |t| n % t == 0 }.sum == 2 * n\n(1..500).select { |n| vollkommen?(n) }",
             "def vollkommen?(n)\n  return false if n < 2\n  summe = 1\n  t = 2\n  while t * t <= n\n    if n % t == 0\n      summe += t\n      summe += n / t if t * t != n\n    end\n    t += 1\n  end\n  summe == n\nend\n\n(1..500).select { |n| vollkommen?(n) }"],
    "en" => ["def perfect?(n)\n  divisors = (1...n).select { |d| n % d == 0 }\n  divisors.sum == n\nend\n\n(1..500).select { |n| perfect?(n) }",
             "def perfect?(n)\n  (1..n / 2).select { |d| (n % d).zero? }.sum == n\nend\np (1..500).select { |n| perfect?(n) }",
             "def perfect?(n)\n  total = 0\n  d = 1\n  while d < n\n    total += d if n % d == 0\n    d += 1\n  end\n  total == n\nend\n\nputs (1..500).select { |n| perfect?(n) }.inspect",
             "def perfect?(n) = (1..n).select { |d| n % d == 0 }.sum == 2 * n\n(1..500).select { |n| perfect?(n) }",
             "def perfect?(n)\n  return false if n < 2\n  total = 1\n  d = 2\n  while d * d <= n\n    if n % d == 0\n      total += d\n      total += n / d if d * d != n\n    end\n    d += 1\n  end\n  total == n\nend\n\n(1..500).select { |n| perfect?(n) }"]
  },
  "symbole" => {
    "de" => ["karte = { speck: 4.5, ei: 1.2 }\nbestellung = [\"speck\", \"toast\", \"ei\"]\n\nsumme = bestellung.sum { |gericht| karte[gericht.to_sym] || 0 }\nfehlt = bestellung.select { |gericht| karte[gericht.to_sym].nil? }",
             "karte = { speck: 4.5, ei: 1.2 }\nbestellung = [\"speck\", \"toast\", \"ei\"]\npreise = bestellung.map { |g| karte.fetch(g.to_sym, nil) }\nsumme = preise.compact.sum\nfehlt = bestellung.reject { |g| karte.key?(g.to_sym) }\np summe"],
    "en" => ["menu = { bacon: 4.5, egg: 1.2 }\norder = [\"bacon\", \"toast\", \"egg\"]\n\ntotal = order.sum { |dish| menu[dish.to_sym] || 0 }\nmissing = order.select { |dish| menu[dish.to_sym].nil? }",
             "menu = { bacon: 4.5, egg: 1.2 }\norder = [\"bacon\", \"toast\", \"egg\"]\nprices = order.map { |d| menu.fetch(d.to_sym, nil) }\ntotal = prices.compact.sum\nmissing = order.reject { |d| menu.key?(d.to_sym) }\np total"]
  },
  "struct" => {
    "de" => ["Buch = Struct.new(:titel, :autor, :seiten) do\n  def kurz?\n    seiten < 200\n  end\nend\n\nBuch.new(\"Why's (Poignant) Guide\", \"why\", 176).kurz?",
             "Buch = Struct.new(:titel, :autor, :seiten) do\n  def kurz? = seiten < 200\nend\np Buch.new(\"Why's (Poignant) Guide\", \"why\", 176).kurz?",
             "Buch = Struct.new(:titel, :autor, :seiten) do\n  def kurz?\n    seiten <= 199\n  end\nend\nputs Buch.new(\"Why's (Poignant) Guide\", \"why\", 176).kurz?"],
    "en" => ["Book = Struct.new(:title, :author, :pages) do\n  def short?\n    pages < 200\n  end\nend\n\nBook.new(\"Why's (Poignant) Guide\", \"why\", 176).short?",
             "Book = Struct.new(:title, :author, :pages) do\n  def short? = pages < 200\nend\np Book.new(\"Why's (Poignant) Guide\", \"why\", 176).short?",
             "Book = Struct.new(:title, :author, :pages) do\n  def short?\n    pages <= 199\n  end\nend\nputs Book.new(\"Why's (Poignant) Guide\", \"why\", 176).short?"]
  },
  "regex" => {
    "de" => [%(notizen = ["Frühstück um 07:45: Speck", "Znüni um 10:15: Apfel", "Mittag um 12:30: speck und Ei", "Abend: kein Hunger"]\nzeiten = notizen.join(" ").scan(/\\d\\d:\\d\\d/)\nspeck_tage = notizen.count { |notiz| notiz.match?(/speck/i) }),
             %(notizen = ["Frühstück um 07:45: Speck", "Znüni um 10:15: Apfel", "Mittag um 12:30: speck und Ei", "Abend: kein Hunger"]\nzeiten = notizen.flat_map { |notiz| notiz.scan(/\\d{2}:\\d{2}/) }\nspeck_tage = notizen.select { |notiz| notiz =~ /[Ss]peck/ }.length\np speck_tage)],
    "en" => [%(notes = ["Breakfast at 07:45: Bacon", "Snack at 10:15: apple", "Lunch at 12:30: bacon and egg", "Evening: not hungry"]\ntimes = notes.join(" ").scan(/\\d\\d:\\d\\d/)\nbacon_days = notes.count { |note| note.match?(/bacon/i) }),
             %(notes = ["Breakfast at 07:45: Bacon", "Snack at 10:15: apple", "Lunch at 12:30: bacon and egg", "Evening: not hungry"]\ntimes = notes.flat_map { |note| note.scan(/\\d{2}:\\d{2}/) }\nbacon_days = notes.select { |note| note =~ /[Bb]acon/ }.length\np bacon_days)]
  },
  "zufall" => {
    "de" => [%(summen = 100.times.map { rand(1..6) + rand(1..6) }
siebener = summen.count(7)),
             %(summen = Array.new(100) { rand(1..6) + rand(1..6) }
siebener = summen.count { |s| s == 7 }
p siebener)],
    "en" => [%(totals = 100.times.map { rand(1..6) + rand(1..6) }
sevens = totals.count(7)),
             %(totals = Array.new(100) { rand(1..6) + rand(1..6) }
sevens = totals.count { |t| t == 7 }
p sevens)]
  },
  "formatieren" => {
    "de" => [%(einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
zettel = einkauf.map { |artikel, preis| artikel.ljust(10) + format("%7.2f", preis) }.join("\\n")),
             %(einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
zettel = einkauf.map { |a, p| format("%-10s%7.2f", a, p) }.join("\\n")
puts zettel)],
    "en" => [%(shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
list = shopping.map { |item, price| item.ljust(10) + format("%7.2f", price) }.join("\\n")),
             %(shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
list = shopping.map { |i, p| format("%-10s%7.2f", i, p) }.join("\\n")
puts list)]
  },
  "dateien" => {
    "de" => [%(File.write("einkauf.txt", "Speck\\nEier\\nBrot\\n")
artikel = File.read("einkauf.txt").lines(chomp: true)),
             %(File.write("einkauf.txt", ["Speck", "Eier", "Brot"].join("\\n"))
artikel = File.read("einkauf.txt").split("\\n")
p artikel)],
    "en" => [%(File.write("shopping.txt", "bacon\\neggs\\nbread\\n")
items = File.read("shopping.txt").lines(chomp: true)),
             %(File.write("shopping.txt", ["bacon", "eggs", "bread"].join("\\n"))
items = File.read("shopping.txt").split("\\n")
p items)]
  },
  "bereiche" => {
    "de" => ["temperaturen = [14, 19, 23, 31, 22, 17, 26]\n\nwochenende = temperaturen[-2..]\nangenehm = 0\ntemperaturen.each do |t|\n  angenehm += 1 if (18..24).include?(t)\nend",
             "temperaturen = [14, 19, 23, 31, 22, 17, 26]\nwochenende = temperaturen[5..6]\nangenehm = 0\ntemperaturen.each do |t|\n  case t\n  when 18..24 then angenehm += 1\n  end\nend\np wochenende, angenehm"],
    "en" => ["temperatures = [14, 19, 23, 31, 22, 17, 26]\n\nweekend = temperatures[-2..]\ncomfy = 0\ntemperatures.each do |t|\n  comfy += 1 if (18..24).include?(t)\nend",
             "temperatures = [14, 19, 23, 31, 22, 17, 26]\nweekend = temperatures[5..6]\ncomfy = 0\ntemperatures.each do |t|\n  case t\n  when 18..24 then comfy += 1\n  end\nend\np weekend, comfy"]
  },
  "mengen" => {
    "de" => ["chunky_sticker = %w[Fuchs Eule B\u00E4r Fuchs Frosch Eule]\nkaz_sticker = %w[Eule Igel Frosch Frosch Reh]\n\nbeide = chunky_sticker.to_set & kaz_sticker.to_set\nfuer_kaz = chunky_sticker.to_set - kaz_sticker.to_set\nsorten = (chunky_sticker.to_set | kaz_sticker.to_set).size",
             "chunky_sticker = %w[Fuchs Eule B\u00E4r Fuchs Frosch Eule]\nkaz_sticker = %w[Eule Igel Frosch Frosch Reh]\nseine = Set.new(chunky_sticker)\nihre = kaz_sticker.to_set\nbeide = seine.intersection(ihre)\nfuer_kaz = seine - ihre\nsorten = (seine + ihre).size\np beide, fuer_kaz, sorten"],
    "en" => ["chunky_stickers = %w[fox owl bear fox frog owl]\nkaz_stickers = %w[owl hedgehog frog frog deer]\n\nboth = chunky_stickers.to_set & kaz_stickers.to_set\nfor_kaz = chunky_stickers.to_set - kaz_stickers.to_set\nkinds = (chunky_stickers.to_set | kaz_stickers.to_set).size",
             "chunky_stickers = %w[fox owl bear fox frog owl]\nkaz_stickers = %w[owl hedgehog frog frog deer]\nhis = Set.new(chunky_stickers)\nhers = kaz_stickers.to_set\nboth = his.intersection(hers)\nfor_kaz = his - hers\nkinds = (his + hers).size\np both, for_kaz, kinds"]
  },
  "reduce" => {
    "de" => ["ereignisse = [30, 40, -90, 20, 25]\n\nenergie = ereignisse.reduce(50) do |e, aenderung|\n  (e + aenderung).clamp(0..100)\nend",
             "ereignisse = [30, 40, -90, 20, 25]\nenergie = ereignisse.inject(50) { |jetzt, a| (jetzt + a).clamp(0, 100) }\np energie"],
    "en" => ["events = [30, 40, -90, 20, 25]\n\nenergy = events.reduce(50) do |e, change|\n  (e + change).clamp(0..100)\nend",
             "events = [30, 40, -90, 20, 25]\nenergy = events.inject(50) { |now, c| (now + c).clamp(0, 100) }\np energy"]
  },
  "listen" => {
    "de" => ["tage = %w[Mo Di Mi Do Fr Sa So]\nschritte = [4200, 6100, 5800, 9000, 3500, 12000, 7400]\n\npro_tag = tage.zip(schritte).to_h\naenderungen = schritte.each_cons(2).map { |vor, nach| nach - vor }\ntop_zwei = schritte.max(2)",
             "tage = %w[Mo Di Mi Do Fr Sa So]\nschritte = [4200, 6100, 5800, 9000, 3500, 12000, 7400]\npro_tag = {}\ntage.zip(schritte) { |tag, n| pro_tag[tag] = n }\naenderungen = []\nschritte.each_cons(2) { |a, b| aenderungen << b - a }\ntop_zwei = schritte.sort.last(2).reverse\np pro_tag, aenderungen, top_zwei"],
    "en" => ["days = %w[Mon Tue Wed Thu Fri Sat Sun]\nsteps = [4200, 6100, 5800, 9000, 3500, 12000, 7400]\n\nper_day = days.zip(steps).to_h\nchanges = steps.each_cons(2).map { |before, after| after - before }\ntop_two = steps.max(2)",
             "days = %w[Mon Tue Wed Thu Fri Sat Sun]\nsteps = [4200, 6100, 5800, 9000, 3500, 12000, 7400]\nper_day = {}\ndays.zip(steps) { |day, n| per_day[day] = n }\nchanges = []\nsteps.each_cons(2) { |a, b| changes << b - a }\ntop_two = steps.sort.last(2).reverse\np per_day, changes, top_two"]
  },
  "unicode" => {
    "de" => ["nachrichten = [\"Grüezi!\", \"ルビー\", \"🦊❤️🥓\", \"Hopp 🇨🇭!\", \"👨‍👩‍👧\"]\n\ngroessen = nachrichten.map do |text|\n  [text.bytesize, text.length, text.grapheme_clusters.length]\nend\nrueckwaerts = nachrichten.map { |text| text.grapheme_clusters.reverse.join }",
             "nachrichten = [\"Grüezi!\", \"ルビー\", \"🦊❤️🥓\", \"Hopp 🇨🇭!\", \"👨‍👩‍👧\"]\ngroessen = []\nrueckwaerts = []\nnachrichten.each do |t|\n  groessen << [t.bytes.size, t.chars.size, t.each_grapheme_cluster.count]\n  rueckwaerts << t.grapheme_clusters.reverse.join\nend\np groessen"],
    "en" => ["posts = [\"Grüezi!\", \"ルビー\", \"🦊❤️🥓\", \"Hopp 🇨🇭!\", \"👨‍👩‍👧\"]\n\nsizes = posts.map do |post|\n  [post.bytesize, post.length, post.grapheme_clusters.length]\nend\nbackwards = posts.map { |post| post.grapheme_clusters.reverse.join }",
             "posts = [\"Grüezi!\", \"ルビー\", \"🦊❤️🥓\", \"Hopp 🇨🇭!\", \"👨‍👩‍👧\"]\nsizes = []\nbackwards = []\nposts.each do |t|\n  sizes << [t.bytes.size, t.chars.size, t.each_grapheme_cluster.count]\n  backwards << t.grapheme_clusters.reverse.join\nend\np sizes"]
  },
  "bloecke" => {
    "de" => ["def wiederhole(n)\n  ergebnisse = []\n  (1..n).each { |i| ergebnisse << yield(i) }\n  ergebnisse\nend\n\nwiederhole(4) { |i| i * i }",
             "def wiederhole(n, &block)\n  (1..n).map(&block)\nend\n\np wiederhole(4) { |i| i * i }"],
    "en" => ["def repeat(n)\n  results = []\n  (1..n).each { |i| results << yield(i) }\n  results\nend\n\nrepeat(4) { |i| i * i }",
             "def repeat(n, &block)\n  (1..n).map(&block)\nend\n\np repeat(4) { |i| i * i }"]
  },
  "gitter" => {
    "de" => ["def sieger(brett)\n  reihen = brett + brett.transpose\n  reihen << 3.times.map { |i| brett[i][i] }\n  reihen << 3.times.map { |i| brett[i][2 - i] }\n  reihe = reihen.find { |r| r.uniq.size == 1 && r[0] != \".\" }\n  reihe&.first\nend\n\nsieger([%w[X O .],\n        %w[O X .],\n        %w[O . X]])",
             "def sieger(brett)\n  diagonalen = [[brett[0][0], brett[1][1], brett[2][2]],\n                [brett[0][2], brett[1][1], brett[2][0]]]\n  (brett + brett.transpose + diagonalen).each do |reihe|\n    return reihe[0] if reihe[0] != \".\" && reihe.all?(reihe[0])\n  end\n  nil\nend\np sieger([%w[X O .], %w[O X .], %w[O . X]])"],
    "en" => ["def winner(board)\n  lines = board + board.transpose\n  lines << 3.times.map { |i| board[i][i] }\n  lines << 3.times.map { |i| board[i][2 - i] }\n  line = lines.find { |l| l.uniq.size == 1 && l[0] != \".\" }\n  line&.first\nend\n\nwinner([%w[X O .],\n        %w[O X .],\n        %w[O . X]])",
             "def winner(board)\n  diagonals = [[board[0][0], board[1][1], board[2][2]],\n               [board[0][2], board[1][1], board[2][0]]]\n  (board + board.transpose + diagonals).each do |line|\n    return line[0] if line[0] != \".\" && line.all?(line[0])\n  end\n  nil\nend\np winner([%w[X O .], %w[O X .], %w[O . X]])"]
  },
  "zahlensysteme" => {
    "de" => ["def hex_zu_rgb(farbe)\n  paare = [farbe[1, 2], farbe[3, 2], farbe[5, 2]]\n  paare.map { |paar| paar.to_i(16) }\nend\n\nhex_zu_rgb(\"#ff8800\")",
             "def hex_zu_rgb(farbe)\n  farbe.delete(\"#\").scan(/../).map { |h| h.hex }\nend\np hex_zu_rgb(\"#ff8800\")"],
    "en" => ["def hex_to_rgb(colour)\n  pairs = [colour[1, 2], colour[3, 2], colour[5, 2]]\n  pairs.map { |pair| pair.to_i(16) }\nend\n\nhex_to_rgb(\"#ff8800\")",
             "def hex_to_rgb(colour)\n  colour.delete(\"#\").scan(/../).map { |h| h.hex }\nend\np hex_to_rgb(\"#ff8800\")"]
  },
  "brueche" => {
    "de" => ["pfannkuchen = { milch: 3/4r, mehl: 1/2r, eier: 3 }\n\ndef rezept_umrechnen(rezept, von, auf)\n  rezept.transform_values { |menge| menge * Rational(auf, von) }\nend\n\nrezept_umrechnen(pfannkuchen, 4, 6)",
             "pfannkuchen = { milch: 3/4r, mehl: 1/2r, eier: 3 }\ndef rezept_umrechnen(rezept, von, auf)\n  neu = {}\n  rezept.each { |zutat, menge| neu[zutat] = menge.to_r / von * auf }\n  neu\nend\np rezept_umrechnen(pfannkuchen, 4, 6)"],
    "en" => ["pancakes = { milk: 3/4r, flour: 1/2r, eggs: 3 }\n\ndef scale_recipe(recipe, from, to)\n  recipe.transform_values { |amount| amount * Rational(to, from) }\nend\n\nscale_recipe(pancakes, 4, 6)",
             "pancakes = { milk: 3/4r, flour: 1/2r, eggs: 3 }\ndef scale_recipe(recipe, from, to)\n  scaled = {}\n  recipe.each { |item, amount| scaled[item] = amount.to_r / from * to }\n  scaled\nend\np scale_recipe(pancakes, 4, 6)"]
  },
  "ausnahmen" => {
    "de" => ["zettel = [\"3\", \"drei\", \"4\", \"\", \"2\"]\n\ndef zahl_oder_nil(text)\n  Integer(text)\nrescue ArgumentError\n  nil\nend\n\nsumme = zettel.sum { |z| zahl_oder_nil(z) || 0 }",
             "zettel = [\"3\", \"drei\", \"4\", \"\", \"2\"]\n\ndef zahl_oder_nil(text)\n  begin\n    Integer(text)\n  rescue ArgumentError => e\n    nil\n  end\nend\n\nsumme = zettel.map { |z| zahl_oder_nil(z) }.compact.sum\np summe",
             "zettel = [\"3\", \"drei\", \"4\", \"\", \"2\"]\n\ndef zahl_oder_nil(text)\n  Integer(text) rescue nil\nend\n\nsumme = 0\nzettel.each do |z|\n  summe += zahl_oder_nil(z) || 0\nend\nputs summe",
             "zettel = [\"3\", \"drei\", \"4\", \"\", \"2\"]\n\ndef zahl_oder_nil(text)\n  Integer(text) rescue nil\nend\n\nzahlen = zettel.map { |z| zahl_oder_nil(z) }\nechte = zahlen.compact\nsumme = echte.sum",
             # the total added up inside a one-line block, and a variable named like the check's helper
             "zettel = [\"3\", \"drei\", \"4\", \"\", \"2\"]\n\ndef zahl_oder_nil(text)\n  Integer(text) rescue nil\nend\n\nsumme = 0\nzettel.each { |z| summe += zahl_oder_nil(z) || 0 }",
             "zettel = [\"3\", \"drei\", \"4\", \"\", \"2\"]\n\ndef zahl_oder_nil(text)\n  Integer(text) rescue nil\nend\n\nnames = zettel.map { |z| zahl_oder_nil(z) }\nsumme = names.compact.sum",
             "zettel = [\"3\", \"drei\", \"4\", \"\", \"2\"]\n\ndef zahl_oder_nil(text)\n  Integer(text) rescue nil\nend\n\nsumme =\n  zettel.sum { |z| zahl_oder_nil(z) || 0 }",
             "zettel = [\"3\", \"drei\", \"4\", \"\", \"2\"]\n\ndef zahl_oder_nil(text)\n  Integer(text) rescue nil\nend\n\nsumme = (\n  zettel.sum { |z| zahl_oder_nil(z) || 0 }\n)",
             "zettel = [\"3\", \"drei\", \"4\", \"\", \"2\"]\n\ndef zahl_oder_nil(text)\n  Integer(text) rescue nil\nend\n\nsumme = 0\nfor z in zettel\n  summe += zahl_oder_nil(z) || 0\nend",
             "zettel = [\"3\", \"drei\", \"4\", \"\", \"2\"]\n\ndef zahl_oder_nil(text)\n  Integer(text) rescue nil\nend\n\nsumme = 0\nzettel.each { summe += zahl_oder_nil(_1) || 0 }",
             "zettel = [\"3\", \"drei\", \"4\", \"\", \"2\"]\n\ndef zahl_oder_nil(text)\n  Integer(text) rescue nil\nend\n\nwerte = []\nzettel.each { |z| werte << (zahl_oder_nil(z) || 0) }\nsumme = werte.sum",
             "zettel = [\"3\", \"drei\", \"4\", \"\", \"2\"]\n\ndef zahl_oder_nil(text)\n  Integer(text) rescue nil\nend\n\nwerte = []\nzettel.each do |z|\n  werte << (\n    zahl_oder_nil(z) || 0\n  )\nend\nsumme = werte.sum"],
    "en" => ["notes = [\"3\", \"three\", \"4\", \"\", \"2\"]\n\ndef number_or_nil(text)\n  Integer(text)\nrescue ArgumentError\n  nil\nend\n\ntotal = notes.sum { |n| number_or_nil(n) || 0 }",
             "notes = [\"3\", \"three\", \"4\", \"\", \"2\"]\n\ndef number_or_nil(text)\n  begin\n    Integer(text)\n  rescue ArgumentError => e\n    nil\n  end\nend\n\ntotal = notes.map { |n| number_or_nil(n) }.compact.sum\np total",
             "notes = [\"3\", \"three\", \"4\", \"\", \"2\"]\n\ndef number_or_nil(text)\n  Integer(text) rescue nil\nend\n\ntotal = 0\nnotes.each do |n|\n  total += number_or_nil(n) || 0\nend\nputs total",
             "notes = [\"3\", \"three\", \"4\", \"\", \"2\"]\n\ndef number_or_nil(text)\n  Integer(text)\nrescue ArgumentError\n  nil\nend\n\ntotal = notes.filter_map { |n| number_or_nil(n) }.sum",
             # the total from variables in between
             "notes = [\"3\", \"three\", \"4\", \"\", \"2\"]\n\ndef number_or_nil(text)\n  Integer(text) rescue nil\nend\n\nnumbers = notes.map { |n| number_or_nil(n) }\nreal = numbers.compact\ntotal = real.sum",
             # the total added up inside a one-line block, and a variable named like the check's helper
             "notes = [\"3\", \"three\", \"4\", \"\", \"2\"]\n\ndef number_or_nil(text)\n  Integer(text) rescue nil\nend\n\ntotal = 0\nnotes.each { |n| total += number_or_nil(n) || 0 }",
             "notes = [\"3\", \"three\", \"4\", \"\", \"2\"]\n\ndef number_or_nil(text)\n  Integer(text) rescue nil\nend\n\nnames = notes.map { |n| number_or_nil(n) }\ntotal = names.compact.sum",
             # the right-hand side continued on the next line
             "notes = [\"3\", \"three\", \"4\", \"\", \"2\"]\n\ndef number_or_nil(text)\n  Integer(text) rescue nil\nend\n\ntotal =\n  notes.sum { |n| number_or_nil(n) || 0 }",
             # ... or grouped in parentheses over several lines
             "notes = [\"3\", \"three\", \"4\", \"\", \"2\"]\n\ndef number_or_nil(text)\n  Integer(text) rescue nil\nend\n\ntotal = (\n  notes.sum { |n| number_or_nil(n) || 0 }\n)",
             # a for loop over the notes
             "notes = [\"3\", \"three\", \"4\", \"\", \"2\"]\n\ndef number_or_nil(text)\n  Integer(text) rescue nil\nend\n\ntotal = 0\nfor n in notes\n  total += number_or_nil(n) || 0\nend",
             # an implicit block parameter
             "notes = [\"3\", \"three\", \"4\", \"\", \"2\"]\n\ndef number_or_nil(text)\n  Integer(text) rescue nil\nend\n\ntotal = 0\nnotes.each { total += number_or_nil(_1) || 0 }",
             # collected into a list first
             "notes = [\"3\", \"three\", \"4\", \"\", \"2\"]\n\ndef number_or_nil(text)\n  Integer(text) rescue nil\nend\n\nvalues = []\nnotes.each { |note| values << (number_or_nil(note) || 0) }\ntotal = values.sum",
             # ... with the value grouped over several lines
             "notes = [\"3\", \"three\", \"4\", \"\", \"2\"]\n\ndef number_or_nil(text)\n  Integer(text) rescue nil\nend\n\nvalues = []\nnotes.each do |note|\n  values << (\n    number_or_nil(note) || 0\n  )\nend\ntotal = values.sum"]
  },
  "enumeratoren" => {
    "de" => ["dreieckszahlen = Enumerator.new do |y|\n  summe = 0\n  reihe = 1\n  loop do\n    summe += reihe\n    y << summe\n    reihe += 1\n  end\nend\n\ndreieckszahlen.first(6)",
             "dreieckszahlen = Enumerator.new do |y|\n  (1..).each { |n| y << n * (n + 1) / 2 }\nend\np dreieckszahlen.first(6)",
             "dreieckszahlen = Enumerator.new do |y|\n  summe = 0\n  1.step do |reihe|\n    summe += reihe\n    y.yield summe\n  end\nend\nputs dreieckszahlen.first(6).inspect"],
    "en" => ["triangles = Enumerator.new do |y|\n  total = 0\n  row = 1\n  loop do\n    total += row\n    y << total\n    row += 1\n  end\nend\n\ntriangles.first(6)",
             "triangles = Enumerator.new do |y|\n  (1..).each { |n| y << n * (n + 1) / 2 }\nend\np triangles.first(6)",
             "triangles = Enumerator.new do |y|\n  total = 0\n  1.step do |row|\n    total += row\n    y.yield total\n  end\nend\nputs triangles.first(6).inspect"]
  },
  "sortierverfahren" => {
    "de" => ["def einsortieren(liste)\n  hand = []\n  liste.each do |karte|\n    stelle = hand.index { |k| k > karte } || hand.size\n    hand.insert(stelle, karte)\n  end\n  hand\nend\n\neinsortieren([5, 2, 8, 1, 9, 3])",
             "def einsortieren(liste)\n  karten = liste.dup\n  (1...karten.size).each do |i|\n    j = i\n    while j > 0 && karten[j - 1] > karten[j]\n      karten[j - 1], karten[j] = karten[j], karten[j - 1]\n      j -= 1\n    end\n  end\n  karten\nend\np einsortieren([5, 2, 8, 1, 9, 3])"],
    "en" => ["def insertion_sort(list)\n  hand = []\n  list.each do |card|\n    place = hand.index { |c| c > card } || hand.size\n    hand.insert(place, card)\n  end\n  hand\nend\n\ninsertion_sort([5, 2, 8, 1, 9, 3])",
             "def insertion_sort(list)\n  cards = list.dup\n  (1...cards.size).each do |i|\n    j = i\n    while j > 0 && cards[j - 1] > cards[j]\n      cards[j - 1], cards[j] = cards[j], cards[j - 1]\n      j -= 1\n    end\n  end\n  cards\nend\np insertion_sort([5, 2, 8, 1, 9, 3])"]
  },
  "kombinatorik" => {
    "de" => ["belaege = { \"Speck\" => 3, \"Pilze\" => 2, \"Ananas\" => 2,\n            \"Oliven\" => 1, \"Salami\" => 3, \"Käse\" => 1 }\n\ndef pizzen(belaege, budget)\n  belaege.keys.combination(3).select do |pizza|\n    pizza.sum { |b| belaege[b] } <= budget\n  end\nend\n\npizzen(belaege, 5)",
             "belaege = { \"Speck\" => 3, \"Pilze\" => 2, \"Ananas\" => 2,\n            \"Oliven\" => 1, \"Salami\" => 3, \"Käse\" => 1 }\n\ndef pizzen(belaege, budget)\n  belaege.to_a.combination(3).filter_map do |drei|\n    drei.map(&:first) if drei.sum(&:last) <= budget\n  end\nend\np pizzen(belaege, 5).size"],
    "en" => ["toppings = { \"bacon\" => 3, \"mushrooms\" => 2, \"pineapple\" => 2,\n             \"olives\" => 1, \"salami\" => 3, \"cheese\" => 1 }\n\ndef pizzas(toppings, budget)\n  toppings.keys.combination(3).select do |pizza|\n    pizza.sum { |t| toppings[t] } <= budget\n  end\nend\n\npizzas(toppings, 5)",
             "toppings = { \"bacon\" => 3, \"mushrooms\" => 2, \"pineapple\" => 2,\n             \"olives\" => 1, \"salami\" => 3, \"cheese\" => 1 }\n\ndef pizzas(toppings, budget)\n  toppings.to_a.combination(3).filter_map do |three|\n    three.map(&:first) if three.sum(&:last) <= budget\n  end\nend\np pizzas(toppings, 5).size"]
  },
  "backtracking" => {
    "de" => ["def korb_fuellen(pakete, ziel)\n  return [] if ziel == 0\n  return nil if ziel < 0 || pakete.empty?\n  erstes = pakete.first\n  rest = pakete.drop(1)\n  mit = korb_fuellen(rest, ziel - erstes)\n  return [erstes] + mit if mit\n  korb_fuellen(rest, ziel)\nend\n\nkorb_fuellen([8, 6, 7, 5, 3], 16)",
             "def korb_fuellen(pakete, ziel, korb = [], i = 0)\n  return korb.dup if korb.sum == ziel\n  return nil if korb.sum > ziel || i == pakete.size\n  korb << pakete[i]\n  loesung = korb_fuellen(pakete, ziel, korb, i + 1)\n  korb.pop\n  loesung || korb_fuellen(pakete, ziel, korb, i + 1)\nend\np korb_fuellen([8, 6, 7, 5, 3], 16)"],
    "en" => ["def fill_basket(packets, target)\n  return [] if target == 0\n  return nil if target < 0 || packets.empty?\n  first = packets.first\n  rest = packets.drop(1)\n  with = fill_basket(rest, target - first)\n  return [first] + with if with\n  fill_basket(rest, target)\nend\n\nfill_basket([8, 6, 7, 5, 3], 16)",
             "def fill_basket(packets, target, basket = [], i = 0)\n  return basket.dup if basket.sum == target\n  return nil if basket.sum > target || i == packets.size\n  basket << packets[i]\n  found = fill_basket(packets, target, basket, i + 1)\n  basket.pop\n  found || fill_basket(packets, target, basket, i + 1)\nend\np fill_basket([8, 6, 7, 5, 3], 16)"]
  },
  "stapel" => {
    "de" => ["def ausgeglichen?(text)\n  partner = { \")\" => \"(\", \"]\" => \"[\", \"}\" => \"{\" }\n  stapel = []\n  text.each_char do |z|\n    if \"([{\".include?(z)\n      stapel.push(z)\n    elsif partner[z]\n      return false if stapel.pop != partner[z]\n    end\n  end\n  stapel.empty?\nend\n\nausgeglichen?(\"{Speck [mit (Ei)]}\")",
             "def ausgeglichen?(text)\n  stapel = []\n  text.chars.each do |z|\n    case z\n    when \"(\", \"[\", \"{\" then stapel.push(z)\n    when \")\" then return false unless stapel.pop == \"(\"\n    when \"]\" then return false unless stapel.pop == \"[\"\n    when \"}\" then return false unless stapel.pop == \"{\"\n    end\n  end\n  stapel.empty?\nend\np ausgeglichen?(\"{Speck [mit (Ei)]}\")"],
    "en" => ["def balanced?(text)\n  partner = { \")\" => \"(\", \"]\" => \"[\", \"}\" => \"{\" }\n  stack = []\n  text.each_char do |ch|\n    if \"([{\".include?(ch)\n      stack.push(ch)\n    elsif partner[ch]\n      return false if stack.pop != partner[ch]\n    end\n  end\n  stack.empty?\nend\n\nbalanced?(\"{bacon [and (egg)]}\")",
             "def balanced?(text)\n  stack = []\n  text.chars.each do |ch|\n    case ch\n    when \"(\", \"[\", \"{\" then stack.push(ch)\n    when \")\" then return false unless stack.pop == \"(\"\n    when \"]\" then return false unless stack.pop == \"[\"\n    when \"}\" then return false unless stack.pop == \"{\"\n    end\n  end\n  stack.empty?\nend\np balanced?(\"{bacon [and (egg)]}\")"]
  },
  "labyrinth" => {
    "de" => ["def schritte_zum_speck(labyrinth)\n  start = finde(labyrinth, \"S\")\n  abstand = { start => 0 }\n  schlange = [start]\n  until schlange.empty?\n    zelle = schlange.shift\n    freie_nachbarn(labyrinth, zelle).each do |n|\n      next if abstand.key?(n)\n      abstand[n] = abstand[zelle] + 1\n      schlange.push(n)\n    end\n  end\n  abstand[finde(labyrinth, \"Z\")]\nend\n\np schritte_zum_speck(labyrinth)\nschritte_zum_speck([\"S.#.Z\"])",
             "def schritte_zum_speck(labyrinth)\n  zeile = labyrinth.index { |text| text.include?(\"S\") }\n  start = [zeile, labyrinth[zeile].index(\"S\")]\n  gesehen = { start => 0 }\n  schlange = [start]\n  while (zelle = schlange.shift)\n    z, s = zelle\n    return gesehen[zelle] if labyrinth[z][s] == \"Z\"\n    [[1, 0], [-1, 0], [0, 1], [0, -1]].each do |dz, ds|\n      nz = z + dz\n      ns = s + ds\n      next if nz < 0 || ns < 0 || nz >= labyrinth.size\n      next if ns >= labyrinth[nz].size || labyrinth[nz][ns] == \"#\"\n      next if gesehen.key?([nz, ns])\n      gesehen[[nz, ns]] = gesehen[zelle] + 1\n      schlange << [nz, ns]\n    end\n  end\n  nil\nend\np schritte_zum_speck([\"S..\", \"#.#\", \"..Z\"])"],
    "en" => ["def steps_to_bacon(maze)\n  start = locate(maze, \"S\")\n  dist = { start => 0 }\n  queue = [start]\n  until queue.empty?\n    cell = queue.shift\n    open_neighbours(maze, cell).each do |n|\n      next if dist.key?(n)\n      dist[n] = dist[cell] + 1\n      queue.push(n)\n    end\n  end\n  dist[locate(maze, \"G\")]\nend\n\np steps_to_bacon(maze)\nsteps_to_bacon([\"S.#.G\"])",
             "def steps_to_bacon(maze)\n  row = maze.index { |line| line.include?(\"S\") }\n  start = [row, maze[row].index(\"S\")]\n  seen = { start => 0 }\n  queue = [start]\n  while (cell = queue.shift)\n    r, c = cell\n    return seen[cell] if maze[r][c] == \"G\"\n    [[1, 0], [-1, 0], [0, 1], [0, -1]].each do |dr, dc|\n      nr = r + dr\n      nc = c + dc\n      next if nr < 0 || nc < 0 || nr >= maze.size\n      next if nc >= maze[nr].size || maze[nr][nc] == \"#\"\n      next if seen.key?([nr, nc])\n      seen[[nr, nc]] = seen[cell] + 1\n      queue << [nr, nc]\n    end\n  end\n  nil\nend\np steps_to_bacon([\"S..\", \"#.#\", \"..G\"])"]
  },
  "aehnlich" => {
    "de" => ["def vorschlag(wort, woerter)\n  bestes = woerter.min_by { |w| levenshtein_memo(wort, w) }\n  bestes if levenshtein_memo(wort, bestes) <= 2\nend\n\np vorschlag(\"Spek\", %w[Speck Ei Toast])\nvorschlag(\"Xylofon\", %w[Speck Ei Toast])",
             "def vorschlag(wort, woerter)\n  nahe = woerter.select { |w| levenshtein_memo(wort, w) <= 2 }\n  nahe.min_by { |w| levenshtein_memo(wort, w) }\nend\np vorschlag(\"Tost\", %w[Speck Ei Toast])"],
    "en" => ["def suggest(word, words)\n  best = words.min_by { |w| levenshtein_memo(word, w) }\n  best if levenshtein_memo(word, best) <= 2\nend\n\np suggest(\"bacn\", %w[bacon egg toast])\nsuggest(\"xylophone\", %w[bacon egg toast])",
             "def suggest(word, words)\n  near = words.select { |w| levenshtein_memo(word, w) <= 2 }\n  near.min_by { |w| levenshtein_memo(word, w) }\nend\np suggest(\"tost\", %w[bacon egg toast])"]
  },
  "lebensspiel" => {
    "de" => ["def naechste_generation(gitter)\n  gitter.length.times.map do |z|\n    gitter[z].length.times.map do |s|\n      n = lebende_nachbarn(gitter, z, s)\n      lebt = gitter[z][s] == \"#\"\n      n == 3 || (lebt && n == 2) ? \"#\" : \".\"\n    end.join\n  end\nend\n\nputs naechste_generation(blinker)",
             "def naechste_generation(gitter)\n  gitter.each_with_index.map do |text, z|\n    text.chars.each_with_index.map do |zelle, s|\n      n = 0\n      (z - 1..z + 1).each do |y|\n        (s - 1..s + 1).each do |x|\n          next if [y, x] == [z, s] || y < 0 || x < 0\n          n += 1 if gitter[y] && gitter[y][x] == \"#\"\n        end\n      end\n      if zelle == \"#\"\n        n == 2 || n == 3 ? \"#\" : \".\"\n      else\n        n == 3 ? \"#\" : \".\"\n      end\n    end.join\n  end\nend\np naechste_generation([\"...\", \"###\", \"...\"])"],
    "en" => ["def next_generation(grid)\n  grid.length.times.map do |r|\n    grid[r].length.times.map do |c|\n      n = live_neighbours(grid, r, c)\n      alive = grid[r][c] == \"#\"\n      n == 3 || (alive && n == 2) ? \"#\" : \".\"\n    end.join\n  end\nend\n\nputs next_generation(blinker)",
             "def next_generation(grid)\n  grid.each_with_index.map do |line, r|\n    line.chars.each_with_index.map do |cell, c|\n      n = 0\n      (r - 1..r + 1).each do |y|\n        (c - 1..c + 1).each do |x|\n          next if [y, x] == [r, c] || y < 0 || x < 0\n          n += 1 if grid[y] && grid[y][x] == \"#\"\n        end\n      end\n      if cell == \"#\"\n        n == 2 || n == 3 ? \"#\" : \".\"\n      else\n        n == 3 ? \"#\" : \".\"\n      end\n    end.join\n  end\nend\np next_generation([\"...\", \"###\", \"...\"])"]
  },
  "markov" => {
    "de" => ["def zaehle_nachfolger(text)\n  tabelle = Hash.new { |hash, key| hash[key] = [] }\n  text.split.each_cons(2) { |a, b| tabelle[a] << b }\n  tabelle.transform_values(&:tally)\nend\n\nzaehle_nachfolger(\"der fuchs und der fuchs schnarcht\")",
             "def zaehle_nachfolger(text)\n  zaehler = Hash.new { |hash, key| hash[key] = Hash.new(0) }\n  text.split.each_cons(2) { |a, b| zaehler[a][b] += 1 }\n  zaehler\nend\np zaehle_nachfolger(text)",
             "def zaehle_nachfolger(text)\n  text.split.each_cons(2).group_by(&:first).transform_values { |paare| paare.map(&:last).tally }\nend\nputs zaehle_nachfolger(\"der fuchs und der fuchs schnarcht\")",
             "def zaehle_nachfolger(text)\n  ergebnis = {}\n  woerter = text.split\n  (0...woerter.length - 1).each do |i|\n    ergebnis[woerter[i]] ||= {}\n    ergebnis[woerter[i]][woerter[i + 1]] = ergebnis[woerter[i]].fetch(woerter[i + 1], 0) + 1\n  end\n  ergebnis\nend"],
    "en" => ["def follower_counts(text)\n  table = Hash.new { |hash, key| hash[key] = [] }\n  text.split.each_cons(2) { |a, b| table[a] << b }\n  table.transform_values(&:tally)\nend\n\nfollower_counts(\"the fox and the fox naps\")",
             "def follower_counts(text)\n  counts = Hash.new { |hash, key| hash[key] = Hash.new(0) }\n  text.split.each_cons(2) { |a, b| counts[a][b] += 1 }\n  counts\nend\np follower_counts(text)",
             "def follower_counts(text)\n  text.split.each_cons(2).group_by(&:first).transform_values { |pairs| pairs.map(&:last).tally }\nend\nputs follower_counts(\"the fox and the fox naps\")",
             "def follower_counts(text)\n  result = {}\n  words = text.split\n  (0...words.length - 1).each do |i|\n    result[words[i]] ||= {}\n    result[words[i]][words[i + 1]] = result[words[i]].fetch(words[i + 1], 0) + 1\n  end\n  result\nend"]
  },
  "operatoren" => {
    "de" => ["class Geld\n  attr_reader :rappen\n\n  def initialize(rappen)\n    @rappen = rappen\n  end\n\n  def +(other)\n    Geld.new(rappen + other.rappen)\n  end\n\n  def to_s\n    format(\"%.2f CHF\", rappen / 100.0)\n  end\n\n  def ==(other)\n    other.is_a?(Geld) && rappen == other.rappen\n  end\nend\n\neinkauf = [Geld.new(450), Geld.new(120), Geld.new(230)]\nputs einkauf.sum(Geld.new(0))",
             "class Geld\n  attr_reader :rappen\n\n  def initialize(rappen)\n    @rappen = rappen\n  end\n\n  def +(anderes)\n    Geld.new(@rappen + anderes.rappen)\n  end\n\n  def to_s\n    \"\#{rappen / 100}.\#{(rappen % 100).to_s.rjust(2, \"0\")} CHF\"\n  end\n\n  def ==(anderes)\n    anderes.class == Geld && anderes.rappen == rappen\n  end\nend\n\np Geld.new(450) + Geld.new(120) == Geld.new(570)",
             # a Struct brings == along; ==, + and to_s as endless methods
             %(Object.send(:remove_const, :Geld) if defined?(Geld)\nGeld = Struct.new(:rappen) do\n  def +(other) = Geld.new(rappen + other.rappen)\n  def to_s = "%.2f CHF" % (rappen / 100.0)\nend\n\n[Geld.new(450), Geld.new(120), Geld.new(230)].sum(Geld.new(0)).to_s),
             %(Object.send(:remove_const, :Geld) if defined?(Geld)\nclass Geld\n  attr_reader :rappen\n  def initialize(rappen) = @rappen = rappen\n  def +(other) = self.class.new(rappen + other.rappen)\n  def to_s = "\#{rappen / 100}.\#{format("%02d", rappen % 100)} CHF"\n  def ==(other) = other.is_a?(Geld) && other.rappen == rappen\nend\n\nputs Geld.new(450) + Geld.new(120))],
    "en" => ["class Money\n  attr_reader :cents\n\n  def initialize(cents)\n    @cents = cents\n  end\n\n  def +(other)\n    Money.new(cents + other.cents)\n  end\n\n  def to_s\n    format(\"%.2f CHF\", cents / 100.0)\n  end\n\n  def ==(other)\n    other.is_a?(Money) && cents == other.cents\n  end\nend\n\nshopping = [Money.new(450), Money.new(120), Money.new(230)]\nputs shopping.sum(Money.new(0))",
             "class Money\n  attr_reader :cents\n\n  def initialize(cents)\n    @cents = cents\n  end\n\n  def +(another)\n    Money.new(@cents + another.cents)\n  end\n\n  def to_s\n    \"\#{cents / 100}.\#{(cents % 100).to_s.rjust(2, \"0\")} CHF\"\n  end\n\n  def ==(another)\n    another.class == Money && another.cents == cents\n  end\nend\n\np Money.new(450) + Money.new(120) == Money.new(570)",
             # a Struct brings == along; ==, + and to_s as endless methods
             %(Object.send(:remove_const, :Money) if defined?(Money)\nMoney = Struct.new(:cents) do\n  def +(other) = Money.new(cents + other.cents)\n  def to_s = "%.2f CHF" % (cents / 100.0)\nend\n\n[Money.new(450), Money.new(120), Money.new(230)].sum(Money.new(0)).to_s),
             %(Object.send(:remove_const, :Money) if defined?(Money)\nclass Money\n  attr_reader :cents\n  def initialize(cents) = @cents = cents\n  def +(other) = self.class.new(cents + other.cents)\n  def to_s = "\#{cents / 100}.\#{format("%02d", cents % 100)} CHF"\n  def ==(other) = other.is_a?(Money) && other.cents == cents\nend\n\nputs Money.new(450) + Money.new(120))]
  },
  "arrays#bonus" => {
    "de" => [%(einkauf = ["Speck", "Ei", "Toast", "Speck", "Kaffee", "Ei", "Speck"]
ohne_doppelte = einkauf.uniq.sort
anzahl_speck = einkauf.count("Speck")
erster_letzter = [einkauf.first, einkauf.last]),
             %(einkauf = ["Speck", "Ei", "Toast", "Speck", "Kaffee", "Ei", "Speck"]
ohne_doppelte = einkauf.sort.uniq
anzahl_speck = einkauf.count("Speck")
erster_letzter = [einkauf[0], einkauf[-1]]
p erster_letzter)],
    "en" => [%(shopping = ["bacon", "egg", "toast", "bacon", "coffee", "egg", "bacon"]
no_duplicates = shopping.uniq.sort
bacon_count = shopping.count("bacon")
first_last = [shopping.first, shopping.last]),
             %(shopping = ["bacon", "egg", "toast", "bacon", "coffee", "egg", "bacon"]
no_duplicates = shopping.sort.uniq
bacon_count = shopping.count("bacon")
first_last = [shopping[0], shopping[-1]]
p first_last)]
  },
  "methoden#bonus" => {
    "de" => [%(def tagesgruss(name, stunde = 12)
  if stunde < 12
    "Guten Morgen, \#{name}!"
  elsif stunde < 18
    "Guten Tag, \#{name}!"
  else
    "Guten Abend, \#{name}!"
  end
end

tagesgruss("Kaz", 9)),
             %(def tagesgruss(name, stunde = 12)
  zeit = stunde < 12 ? "Morgen" : (stunde < 18 ? "Tag" : "Abend")
  "Guten \#{zeit}, \#{name}!"
end

puts tagesgruss("Kaz", 9))],
    "en" => [%(def greeting_for(name, hour = 12)
  if hour < 12
    "Good morning, \#{name}!"
  elsif hour < 18
    "Good afternoon, \#{name}!"
  else
    "Good evening, \#{name}!"
  end
end

greeting_for("Kaz", 9)),
             %(def greeting_for(name, hour = 12)
  time = hour < 12 ? "morning" : (hour < 18 ? "afternoon" : "evening")
  "Good \#{time}, \#{name}!"
end

puts greeting_for("Kaz", 9))]
  },
  "strings#bonus" => {
    "de" => [%(wort = "Lagerregal"
rueckwaerts = wort.reverse
palindrom = wort.downcase == wort.downcase.reverse
laenge = wort.length),
             %(wort = "Lagerregal"
rueckwaerts = wort.reverse
klein = wort.downcase
palindrom = klein == klein.reverse
laenge = wort.size
p palindrom),
             # other routes to the same values; a trailing comment is no typed-in answer
             %(wort = "Lagerregal"
rueckwaerts = wort.chars.reverse.join   # umgedreht
palindrom = wort.casecmp?(rueckwaerts)
laenge = wort.chars.count),
             %(wort = "Lagerregal"
rueckwaerts = wort.reverse
palindrom = true if wort.downcase == rueckwaerts.downcase
laenge = rueckwaerts.length)],
    "en" => [%(word = "Racecar"
backwards = word.reverse
palindrome = word.downcase == word.downcase.reverse
length = word.length),
             %(word = "Racecar"
backwards = word.reverse
lower = word.downcase
palindrome = lower == lower.reverse
length = word.size
p palindrome),
             %(word = "Racecar"
backwards = word.chars.reverse.join   # the word reversed
palindrome = word.casecmp?(backwards)
length = word.chars.count),
             %(word = "Racecar"
backwards = word.reverse
palindrome = true if word.downcase == backwards.downcase
length = backwards.length)]
  },
  "wenn#bonus" => {
    "de" => [%(punkte = 83
note = case punkte
       when 90..100 then "A"
       when 80..89 then "B"
       when 70..79 then "C"
       else "D"
       end),
             %(punkte = 83
case punkte
when 90..100
  note = "A"
when 80..89
  note = "B"
when 70..79
  note = "C"
else
  note = "D"
end
puts note)],
    "en" => [%(points = 83
grade = case points
        when 90..100 then "A"
        when 80..89 then "B"
        when 70..79 then "C"
        else "D"
        end),
             %(points = 83
case points
when 90..100
  grade = "A"
when 80..89
  grade = "B"
when 70..79
  grade = "C"
else
  grade = "D"
end
puts grade)]
  },
  "schleifen#bonus" => {
    "de" => [%((1..15).map { |i| i % 15 == 0 ? "Speck-Ei" : i % 3 == 0 ? "Speck" : i % 5 == 0 ? "Ei" : i }.join("\n")),
             %(15.times.map { |i| n = i + 1; n % 15 == 0 ? "Speck-Ei" : n % 3 == 0 ? "Speck" : n % 5 == 0 ? "Ei" : n }.join("\n")),
             %((1..15).each do |i|
  if i % 15 == 0
    puts "Speck-Ei"
  elsif i % 3 == 0
    puts "Speck"
  elsif i % 5 == 0
    puts "Ei"
  else
    puts i
  end
end),
             %(1.upto(15) do |i|
  wort = ""
  wort += "Speck" if i % 3 == 0
  wort += "-" if i % 15 == 0
  wort += "Ei" if i % 5 == 0
  puts(wort == "" ? i : wort)
end)],
    "en" => [%((1..15).map { |i| i % 15 == 0 ? "bacon-egg" : i % 3 == 0 ? "bacon" : i % 5 == 0 ? "egg" : i }.join("\n")),
             %(15.times.map { |i| n = i + 1; n % 15 == 0 ? "bacon-egg" : n % 3 == 0 ? "bacon" : n % 5 == 0 ? "egg" : n }.join("\n")),
             %((1..15).each do |i|
  if i % 15 == 0
    puts "bacon-egg"
  elsif i % 3 == 0
    puts "bacon"
  elsif i % 5 == 0
    puts "egg"
  else
    puts i
  end
end),
             %(1.upto(15) do |i|
  word = ""
  word += "bacon" if i % 3 == 0
  word += "-" if i % 15 == 0
  word += "egg" if i % 5 == 0
  puts(word == "" ? i : word)
end)]
  },
  "hashes#bonus" => {
    "de" => [%(woerter = %w[speck ei speck toast ei speck]
zaehlung = Hash.new(0)
woerter.each { |wort| zaehlung[wort] += 1 }
haeufigstes = zaehlung.key(zaehlung.values.max)),
             %(woerter = %w[speck ei speck toast ei speck]
zaehlung = {}
woerter.each do |wort|
  zaehlung[wort] = zaehlung.fetch(wort, 0) + 1
end
haeufigstes = zaehlung.max_by { |wort, anzahl| anzahl }[0]
p haeufigstes),
             %(woerter = %w[speck ei speck toast ei speck]
zaehlung = woerter.tally
haeufigstes = zaehlung.key(zaehlung.values.max))],
    "en" => [%(words = %w[bacon egg bacon toast egg bacon]
tally = Hash.new(0)
words.each { |word| tally[word] += 1 }
most_common = tally.key(tally.values.max)),
             %(words = %w[bacon egg bacon toast egg bacon]
tally = {}
words.each do |word|
  tally[word] = tally.fetch(word, 0) + 1
end
most_common = tally.max_by { |word, count| count }[0]
p most_common),
             %(words = %w[bacon egg bacon toast egg bacon]
tally = words.tally
most_common = tally.key(tally.values.max))]
  },
  "sortieren#bonus" => {
    "de" => ["karte = %w[Speck Ei Toast Brot Kaffee Tee]\npreise = [1, 3, 4, 7, 12, 18, 25, 40]\n\nnach_laenge = karte.sort_by { |w| [w.length, w] }\nerste_grosse = preise.bsearch { |preis| preis >= 10 }",
             "karte = %w[Speck Ei Toast Brot Kaffee Tee]\npreise = [1, 3, 4, 7, 12, 18, 25, 40]\nnach_laenge = karte.sort { |a, b| [a.size, a] <=> [b.size, b] }\nerste_grosse = preise.bsearch { _1 >= 10 }\np nach_laenge"],
    "en" => ["menu = %w[bacon egg toast jam coffee tea]\nprices = [1, 3, 4, 7, 12, 18, 25, 40]\n\nsorted_words = menu.sort_by { |w| [w.length, w] }\nfirst_big = prices.bsearch { |price| price >= 10 }",
             "menu = %w[bacon egg toast jam coffee tea]\nprices = [1, 3, 4, 7, 12, 18, 25, 40]\nsorted_words = menu.sort { |a, b| [a.size, a] <=> [b.size, b] }\nfirst_big = prices.bsearch { _1 >= 10 }\np sorted_words"]
  },
  "zeit#bonus" => {
    "de" => ["require \"date\"\n\npechmonate = (1..12).select { |monat| Date.new(2026, monat, 13).friday? }",
             "require \"date\"\npechmonate = (1..12).filter_map { |m| m if Date.new(2026, m, 13).friday? }\np pechmonate"],
    "en" => ["require \"date\"\n\nunlucky = (1..12).select { |month| Date.new(2026, month, 13).friday? }",
             "require \"date\"\nunlucky = (1..12).filter_map { |m| m if Date.new(2026, m, 13).friday? }\np unlucky"]
  },
  "rekursion#bonus" => {
    "de" => ["def auspacken(ding)\n  if ding.is_a?(Array)\n    ding.flat_map { |inneres| auspacken(inneres) }\n  else\n    [ding]\n  end\nend\n\nauspacken([1, [2, [3, [4]]], 5])",
             "def auspacken(ding)\n  return [ding] unless ding.is_a?(Array)\n  ergebnis = []\n  ding.each { |inneres| ergebnis += auspacken(inneres) }\n  ergebnis\nend\np auspacken([1, [2, [3, [4]]], 5])",
             "# without flatten\ndef auspacken(ding)\n  return [ding] unless ding.is_a?(Array)\n  ding.flat_map { |inneres| auspacken(inneres) }\nend"],
    "en" => ["def unbox(thing)\n  if thing.is_a?(Array)\n    thing.flat_map { |inner| unbox(inner) }\n  else\n    [thing]\n  end\nend\n\nunbox([1, [2, [3, [4]]], 5])",
             "def unbox(thing)\n  return [thing] unless thing.is_a?(Array)\n  result = []\n  thing.each { |inner| result += unbox(inner) }\n  result\nend\np unbox([1, [2, [3, [4]]], 5])",
             "# without flatten\ndef unbox(thing)\n  return [thing] unless thing.is_a?(Array)\n  thing.flat_map { |inner| unbox(inner) }\nend"]
  },
  "turtle#bonus" => {
    "de" => ["turtle do\n  color \"#d4a017\"\n  7.times do\n    forward 150\n    right 3 * 360 / 7.0\n  end\nend",
             "angle = 1080.0 / 7\nturtle do\n  7.times { forward 150; left angle }\nend"],
    "en" => ["turtle do\n  color \"#d4a017\"\n  7.times do\n    forward 150\n    right 3 * 360 / 7.0\n  end\nend",
             "angle = 1080.0 / 7\nturtle do\n  7.times { forward 150; left angle }\nend"]
  },
  "fehler#bonus" => {
    "de" => ["streifen = [3, 5, 2, 7]\nsumme = 0\nstreifen.each do |s|\n  summe += s\nend\nschnitt = summe / streifen.length.to_f",
             "streifen = [3, 5, 2, 7]\nschnitt = streifen.sum.fdiv(streifen.length)\np schnitt",
             "streifen = [3, 5, 2, 7]\nschnitt = 0\nstreifen.each { |s| schnitt += s }\nschnitt = schnitt / 4.0"],
    "en" => ["strips = [3, 5, 2, 7]\ntotal = 0\nstrips.each do |s|\n  total += s\nend\naverage = total / strips.length.to_f",
             "strips = [3, 5, 2, 7]\naverage = strips.sum.fdiv(strips.length)\np average",
             "strips = [3, 5, 2, 7]\naverage = 0\nstrips.each { |s| average += s }\naverage = average / 4.0"]
  },
  "muster#bonus" => {
    "de" => ["1.upto(4) do |zeile|\n  sterne = \"*\" * (2 * zeile - 1)\n  puts sterne.center(7)\nend\n3.downto(1) do |zeile|\n  sterne = \"*\" * (2 * zeile - 1)\n  puts sterne.center(7)\nend",
             # arrays come one lesson later; a learner who knows them may still use one
             "[1, 3, 5, 7, 5, 3, 1].each do |n|\n  sterne = \"*\" * n\n  puts sterne.center(7)\nend",
             "((1..4).to_a + [3, 2, 1]).map { |z| (\"*\" * (2 * z - 1)).center(7).rstrip }.join(\"\\n\")"],
    "en" => ["1.upto(4) do |row|\n  stars = \"*\" * (2 * row - 1)\n  puts stars.center(7)\nend\n3.downto(1) do |row|\n  stars = \"*\" * (2 * row - 1)\n  puts stars.center(7)\nend",
             "[1, 3, 5, 7, 5, 3, 1].each do |n|\n  stars = \"*\" * n\n  puts stars.center(7)\nend",
             "((1..4).to_a + [3, 2, 1]).map { |r| (\"*\" * (2 * r - 1)).center(7).rstrip }.join(\"\\n\")"]
  },
  "geheimschrift#bonus" => {
    "de" => ["abgefangen = \"opc qfnsd tdde dapnv\"\n\nschluessel = (1..25).find { |s| abgefangen.chars.map { |z| verschieben(z, -s) }.join.include?(\"speck\") }\nklartext = abgefangen.chars.map { |z| verschieben(z, -schluessel) }.join",
             "abgefangen = \"opc qfnsd tdde dapnv\"\nschluessel = 1\nschluessel += 1 until abgefangen.chars.map { |z| verschieben(z, -schluessel) }.join.include?(\"speck\")\nklartext = abgefangen.chars.map { |z| verschieben(z, -schluessel) }.join\np klartext"],
    "en" => ["intercepted = \"esp qzi pled mlnzy\"\n\nkey = (1..25).find { |k| intercepted.chars.map { |c| shift_letter(c, -k) }.join.include?(\"bacon\") }\nplain = intercepted.chars.map { |c| shift_letter(c, -key) }.join",
             "intercepted = \"esp qzi pled mlnzy\"\nkey = 1\nkey += 1 until intercepted.chars.map { |c| shift_letter(c, -key) }.join.include?(\"bacon\")\nplain = intercepted.chars.map { |c| shift_letter(c, -key) }.join\np plain"]
  },
  "knobeln#bonus" => {
    "de" => ["def goldbach(n)\n  a = (2..n / 2).find { |x| primzahl?(x) && primzahl?(n - x) }\n  [a, n - a]\nend\n\ngoldbach(28)",
             "def goldbach(n)\n  2.upto(n) do |a|\n    return [a, n - a] if primzahl?(a) && primzahl?(n - a)\n  end\nend\np goldbach(100)"],
    "en" => ["def goldbach(n)\n  a = (2..n / 2).find { |x| prime?(x) && prime?(n - x) }\n  [a, n - a]\nend\n\ngoldbach(28)",
             "def goldbach(n)\n  2.upto(n) do |a|\n    return [a, n - a] if prime?(a) && prime?(n - a)\n  end\nend\np goldbach(100)"]
  },
  "symbole#bonus" => {
    "de" => ["woerter = %w[Speck Ei Senf Essig Apfel]\ngruppen = {}\n\nwoerter.each do |wort|\n  gruppen[wort[0]] ||= []\n  gruppen[wort[0]] << wort\nend",
             "woerter = %w[Speck Ei Senf Essig Apfel]\ngruppen = {}\nwoerter.each { |w| (gruppen[w[0]] ||= []) << w }\np gruppen"],
    "en" => ["words = %w[bacon egg banana eel apple]\ngroups = {}\n\nwords.each do |word|\n  groups[word[0]] ||= []\n  groups[word[0]] << word\nend",
             "words = %w[bacon egg banana eel apple]\ngroups = {}\nwords.each { |w| (groups[w[0]] ||= []) << w }\np groups"]
  },
  "struct#bonus" => {
    "de" => ["Temperatur = Data.define(:grad) do\n  def fahrenheit\n    grad * 9 / 5.0 + 32\n  end\n\n  def waermer(um)\n    with(grad: grad + um)\n  end\nend\n\nTemperatur.new(grad: 20).waermer(5)",
             "Temperatur = Data.define(:grad) do\n  def fahrenheit = grad * 1.8 + 32\n  def waermer(um) = with(grad: grad + um)\nend\np Temperatur.new(grad: 20).fahrenheit"],
    "en" => ["Temperature = Data.define(:degrees) do\n  def fahrenheit\n    degrees * 9 / 5.0 + 32\n  end\n\n  def warmer(by)\n    with(degrees: degrees + by)\n  end\nend\n\nTemperature.new(degrees: 20).warmer(5)",
             "Temperature = Data.define(:degrees) do\n  def fahrenheit = degrees * 1.8 + 32\n  def warmer(by) = with(degrees: degrees + by)\nend\np Temperature.new(degrees: 20).fahrenheit"]
  },
  "iteratoren#bonus" => {
    "de" => [%(woerter = ["Speck", "Ei", "Kaffee", "Brot", "Honigbrot"]
initialen = woerter.map { |wort| wort[0] }.join
laengstes = woerter.max_by { |wort| wort.length }
nach_laenge = woerter.sort_by { |wort| wort.length }),
             %(woerter = ["Speck", "Ei", "Kaffee", "Brot", "Honigbrot"]
initialen = woerter.map { _1[0] }.join
laengstes = woerter.max_by(&:length)
nach_laenge = woerter.sort_by(&:length)
p nach_laenge)],
    "en" => [%(words = ["bacon", "egg", "coffee", "milk", "pancakes"]
initials = words.map { |word| word[0] }.join
longest = words.max_by { |word| word.length }
by_length = words.sort_by { |word| word.length }),
             %(words = ["bacon", "egg", "coffee", "milk", "pancakes"]
initials = words.map { _1[0] }.join
longest = words.max_by(&:length)
by_length = words.sort_by(&:length)
p by_length)]
  },
  "rechnen#bonus" => {
    "de" => [%{((100 - 32) * 5 / 9.0).round(1)},
             %{puts(((100 - 32) * 5 / 9.0).round(1))},
             %{((100 - 32) * 5).fdiv(9).round(1)},
             %{puts ((100 - 32) / 1.8).round(1)}],
    "en" => [%{((100 - 32) * 5 / 9.0).round(1)},
             %{puts(((100 - 32) * 5 / 9.0).round(1))},
             %{((100 - 32) * 5).fdiv(9).round(1)},
             %{puts ((100 - 32) / 1.8).round(1)}]
  },
  "variablen#bonus" => {
    "de" => [%(a = 1
b = 2
merker = a
a = b
b = merker
summe = a + b),
             %(a = 1
b = 2
alt = a
a = b
b = alt
summe = a + b
puts summe)],
    "en" => [%(a = 1
b = 2
helper = a
a = b
b = helper
total = a + b),
             %(a = 1
b = 2
old = a
a = b
b = old
total = a + b
puts total)]
  },
  "zufall#bonus" => {
    "de" => [%(zahlen = (1..10).to_a.sample(3).sort
muenzen = 10.times.map { ["Kopf", "Zahl"].sample }),
             %(zahlen = [*1..10].shuffle.first(3).sort
muenzen = Array.new(10) { %w[Kopf Zahl].sample }
p muenzen.count("Kopf"))],
    "en" => [%(numbers = (1..10).to_a.sample(3).sort
coins = 10.times.map { ["heads", "tails"].sample }),
             %(numbers = [*1..10].shuffle.first(3).sort
coins = Array.new(10) { %w[heads tails].sample }
p coins.count("heads"))]
  },
  "regex#bonus" => {
    "de" => [%(bericht = "Chunky: 3 Streifen, Kaz: 12 Streifen, Isi: 7 Streifen"
paare = bericht.scan(/(\\w+): (\\d+)/)
gesamt = paare.sum { |name, zahl| zahl.to_i }),
             %(bericht = "Chunky: 3 Streifen, Kaz: 12 Streifen, Isi: 7 Streifen"
paare = bericht.scan(/([A-Za-z]+): (\\d+)/)
gesamt = paare.map { |p| p[1].to_i }.sum
p gesamt)],
    "en" => [%(report = "Chunky: 3 strips, Kaz: 12 strips, Isi: 7 strips"
pairs = report.scan(/(\\w+): (\\d+)/)
total = pairs.sum { |name, number| number.to_i }),
             %(report = "Chunky: 3 strips, Kaz: 12 strips, Isi: 7 strips"
pairs = report.scan(/([A-Za-z]+): (\\d+)/)
total = pairs.map { |p| p[1].to_i }.sum
p total)]
  },
  "formatieren#bonus" => {
    "de" => [%(einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
zeilen = einkauf.map { |artikel, preis| artikel.ljust(12) + format("%6.2f", preis) }
tabelle = "Artikel".ljust(12) + "Preis".rjust(6) + "\\n" + "-" * 18 + "\\n" + zeilen.join("\\n")),
             %(einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
teile = ["Artikel".ljust(12) + "Preis".rjust(6), "-" * 18]
einkauf.each { |a, p| teile << format("%-12s%6.2f", a, p) }
tabelle = teile.join("\\n")
puts tabelle)],
    "en" => [%(shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
lines = shopping.map { |item, price| item.ljust(12) + format("%6.2f", price) }
table = "Item".ljust(12) + "Price".rjust(6) + "\\n" + "-" * 18 + "\\n" + lines.join("\\n")),
             %(shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
parts = ["Item".ljust(12) + "Price".rjust(6), "-" * 18]
shopping.each { |i, p| parts << format("%-12s%6.2f", i, p) }
table = parts.join("\\n")
puts table)]
  },
  "klassen#bonus" => {
    "de" => [%(class Sparschwein
  def initialize
    @rappen = 0
  end

  def einwerfen(rappen)
    @rappen += rappen
  end

  def stand
    @rappen
  end
end

schwein = Sparschwein.new
schwein.einwerfen(50)
schwein.einwerfen(20)
schwein.stand),
             %(class Sparschwein
  attr_reader :stand

  def initialize
    @stand = 0
  end

  def einwerfen(rappen)
    @stand = @stand + rappen
    self
  end
end

puts Sparschwein.new.einwerfen(50).einwerfen(20).stand)],
    "en" => [%(class PiggyBank
  def initialize
    @cents = 0
  end

  def add(cents)
    @cents += cents
  end

  def total
    @cents
  end
end

bank = PiggyBank.new
bank.add(50)
bank.add(20)
bank.total),
             %(class PiggyBank
  attr_reader :total

  def initialize
    @total = 0
  end

  def add(cents)
    @total = @total + cents
    self
  end
end

puts PiggyBank.new.add(50).add(20).total)]
  },
  "vererbung#bonus" => {
    "de" => [%(class Nutztier
  attr_reader :name

  def initialize(name)
    @name = name
  end

  def laut
    "..."
  end

  def vorstellen
    "Ich bin \#{name} und sage \#{laut}"
  end
end

class Huhn < Nutztier
  def laut
    "Gack!"
  end

  def vorstellen
    super + " – und ich lege Eier"
  end
end

Huhn.new("Berta").vorstellen),
             %(class Nutztier
  attr_reader :name

  def initialize(name)
    @name = name
  end

  def laut
    "..."
  end

  def vorstellen
    "Ich bin \#{name} und sage \#{laut}"
  end
end

class Huhn < Nutztier
  def laut = "Gack!"

  def vorstellen
    "\#{super} – und ich lege Eier"
  end
end

puts Huhn.new("Berta").vorstellen)],
    "en" => [%(class FarmAnimal
  attr_reader :name

  def initialize(name)
    @name = name
  end

  def sound
    "..."
  end

  def introduce
    "I am \#{name} and I say \#{sound}"
  end
end

class Hen < FarmAnimal
  def sound
    "Cluck!"
  end

  def introduce
    super + " - and I lay eggs"
  end
end

Hen.new("Berta").introduce),
             %(class FarmAnimal
  attr_reader :name

  def initialize(name)
    @name = name
  end

  def sound
    "..."
  end

  def introduce
    "I am \#{name} and I say \#{sound}"
  end
end

class Hen < FarmAnimal
  def sound = "Cluck!"

  def introduce
    "\#{super} - and I lay eggs"
  end
end

puts Hen.new("Berta").introduce)]
  },
  "module#bonus" => {
    "de" => [%(class Rucksack
  include Comparable
  attr_reader :gewicht

  def initialize(gewicht)
    @gewicht = gewicht
  end

  def <=>(anderer)
    gewicht <=> anderer.gewicht
  end
end

[Rucksack.new(7), Rucksack.new(3), Rucksack.new(5)].min.gewicht),
             %(class Rucksack
  include Comparable
  attr_reader :gewicht

  def initialize(gewicht) = @gewicht = gewicht
  def <=>(anderer) = gewicht <=> anderer.gewicht
end

puts [Rucksack.new(7), Rucksack.new(3), Rucksack.new(5)].min.gewicht)],
    "en" => [%(class Backpack
  include Comparable
  attr_reader :weight

  def initialize(weight)
    @weight = weight
  end

  def <=>(other)
    weight <=> other.weight
  end
end

[Backpack.new(7), Backpack.new(3), Backpack.new(5)].min.weight),
             %(class Backpack
  include Comparable
  attr_reader :weight

  def initialize(weight) = @weight = weight
  def <=>(other) = weight <=> other.weight
end

puts [Backpack.new(7), Backpack.new(3), Backpack.new(5)].min.weight)]
  },
  "dateien#bonus" => {
    "de" => [%(File.write("punkte.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")
zeilen = File.read("punkte.txt").lines(chomp: true).map { |zeile| zeile.split(",") }
total = zeilen.sum { |name, punkte| punkte.to_i }
bester = zeilen.max_by { |name, punkte| punkte.to_i }[0]),
             %(File.write("punkte.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")
total = 0
bester = nil
meiste = -1
File.read("punkte.txt").split("\\n").each do |zeile|
  name, punkte = zeile.split(",")
  total += punkte.to_i
  if punkte.to_i > meiste
    meiste = punkte.to_i
    bester = name
  end
end
puts bester)],
    "en" => [%(File.write("points.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")
rows = File.read("points.txt").lines(chomp: true).map { |line| line.split(",") }
total = rows.sum { |name, points| points.to_i }
best = rows.max_by { |name, points| points.to_i }[0]),
             %(File.write("points.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")
total = 0
best = nil
most = -1
File.read("points.txt").split("\\n").each do |line|
  name, points = line.split(",")
  total += points.to_i
  if points.to_i > most
    most = points.to_i
    best = name
  end
end
puts best)]
  },
  "bereiche#bonus" => {
    "de" => ["erster_tag = nil\n(1..).each do |tag|\n  if (1..tag).sum >= 100\n    erster_tag = tag\n    break\n  end\nend",
             "erspart = 0\nerster_tag = (1..).each do |tag|\n  erspart += tag\n  break tag if erspart >= 100\nend\np erster_tag"],
    "en" => ["first_day = nil\n(1..).each do |day|\n  if (1..day).sum >= 100\n    first_day = day\n    break\n  end\nend",
             "savings = 0\nfirst_day = (1..).each do |day|\n  savings += day\n  break day if savings >= 100\nend\np first_day"]
  },
  "mengen#bonus" => {
    "de" => ["satz = \"Franz jagt im komplett verwahrlosten Taxi quer durch Bayern\"\nanderer = \"Der Fuchs Chunky jagt im Taxi quer durch Bayern\"\n\nalphabet = (\"a\"..\"z\").to_set\npangramm = alphabet.subset?(satz.downcase.chars.to_set)\nfehlen = (alphabet - anderer.downcase.chars.to_set).sort.join",
             "satz = \"Franz jagt im komplett verwahrlosten Taxi quer durch Bayern\"\nanderer = \"Der Fuchs Chunky jagt im Taxi quer durch Bayern\"\nbuchstaben = satz.downcase.chars.to_set\npangramm = buchstaben.superset?((\"a\"..\"z\").to_set)\nfehlen = ((\"a\"..\"z\").to_a - anderer.downcase.chars).join\np pangramm, fehlen"],
    "en" => ["sentence = \"The quick brown fox jumps over the lazy dog\"\nother = \"Chunky the fox jumps over the lazy dog\"\n\nalphabet = (\"a\"..\"z\").to_set\npangram = alphabet.subset?(sentence.downcase.chars.to_set)\nmissing = (alphabet - other.downcase.chars.to_set).sort.join",
             "sentence = \"The quick brown fox jumps over the lazy dog\"\nother = \"Chunky the fox jumps over the lazy dog\"\nletters = sentence.downcase.chars.to_set\npangram = letters.superset?((\"a\"..\"z\").to_set)\nmissing = ((\"a\"..\"z\").to_a - other.downcase.chars).join\np pangram, missing"]
  },
  "reduce#bonus" => {
    "de" => ["rezepte = {\n  \"Pfannkuchen\" => { \"Ei\" => 2, \"Milch\" => 3, \"Mehl\" => 2 },\n  \"Omelett\" => { \"Ei\" => 3, \"K\u00E4se\" => 1 }\n}\nwoche = [\"Pfannkuchen\", \"Omelett\", \"Pfannkuchen\"]\n\neinkauf = woche.each_with_object(Hash.new(0)) do |gericht, liste|\n  rezepte[gericht].each { |zutat, menge| liste[zutat] += menge }\nend",
             "rezepte = {\n  \"Pfannkuchen\" => { \"Ei\" => 2, \"Milch\" => 3, \"Mehl\" => 2 },\n  \"Omelett\" => { \"Ei\" => 3, \"K\u00E4se\" => 1 }\n}\nwoche = [\"Pfannkuchen\", \"Omelett\", \"Pfannkuchen\"]\neinkauf = {}\nwoche.each_with_object(einkauf) do |gericht, liste|\n  rezepte[gericht].each { |z, m| liste[z] = liste.fetch(z, 0) + m }\nend\np einkauf"],
    "en" => ["recipes = {\n  \"pancakes\" => { \"egg\" => 2, \"milk\" => 3, \"flour\" => 2 },\n  \"omelette\" => { \"egg\" => 3, \"cheese\" => 1 }\n}\nweek = [\"pancakes\", \"omelette\", \"pancakes\"]\n\nshopping = week.each_with_object(Hash.new(0)) do |dish, list|\n  recipes[dish].each { |item, amount| list[item] += amount }\nend",
             "recipes = {\n  \"pancakes\" => { \"egg\" => 2, \"milk\" => 3, \"flour\" => 2 },\n  \"omelette\" => { \"egg\" => 3, \"cheese\" => 1 }\n}\nweek = [\"pancakes\", \"omelette\", \"pancakes\"]\nshopping = {}\nweek.each_with_object(shopping) do |dish, list|\n  recipes[dish].each { |item, n| list[item] = list.fetch(item, 0) + n }\nend\np shopping"]
  },
  "listen#bonus" => {
    "de" => ["zischen = \"zzzzischhhh\"\ngeheim = \"1c1h3u1n1k1y\"\n\nfolgen = zischen.chars.chunk_while { |a, b| a == b }\ngepackt = folgen.map { |folge| \"\#{folge.size}\#{folge.first}\" }.join\npaare = geheim.chars.each_slice(2)\nentpackt = paare.map { |anzahl, zeichen| zeichen * anzahl.to_i }.join",
             "zischen = \"zzzzischhhh\"\ngeheim = \"1c1h3u1n1k1y\"\ngruppen = zischen.chars.chunk { |z| z }\ngepackt = gruppen.map { |z, folge| \"\#{folge.size}\#{z}\" }.join\nentpackt = geheim.chars.each_slice(2).sum(\"\") { |n, z| z * n.to_i }\np gepackt, entpackt"],
    "en" => ["sizzle = \"ssssizzzzle\"\nsecret = \"1c1h3u1n1k1y\"\n\nruns = sizzle.chars.chunk_while { |a, b| a == b }\npacked = runs.map { |run| \"\#{run.size}\#{run.first}\" }.join\npairs = secret.chars.each_slice(2)\nunpacked = pairs.map { |count, letter| letter * count.to_i }.join",
             "sizzle = \"ssssizzzzle\"\nsecret = \"1c1h3u1n1k1y\"\ngroups = sizzle.chars.chunk { |ch| ch }\npacked = groups.map { |ch, run| \"\#{run.size}\#{ch}\" }.join\nunpacked = secret.chars.each_slice(2).sum(\"\") { |n, ch| ch * n.to_i }\np packed, unpacked",
             "sizzle = \"ssssizzzzle\"\nsecret = \"1c1h3u1n1k1y\"\npacked = sizzle.chars.chunk { |ch| ch }.map { |ch, run| \"\#{run.size}\#{ch}\" }.join\nunpacked = secret.chars.each_slice(2).sum(\"\") { |n, ch| ch * n.to_i }\np unpacked == \"chuuunky\""]
  },
  "unicode#bonus" => {
    "de" => ["gerichte = [\"Crème brûlée\", \"Café au lait\", \"Éclair\",\n            \"Crêpe mit Speck\", \"Jalapeño-Pizza\"]\n\nslugs = gerichte.map do |gericht|\n  gericht.unicode_normalize(:nfd).gsub(/\\p{Mn}/, \"\").downcase.gsub(\" \", \"-\")\nend",
             "gerichte = [\"Crème brûlée\", \"Café au lait\", \"Éclair\",\n            \"Crêpe mit Speck\", \"Jalapeño-Pizza\"]\nslugs = gerichte.map { |g| g.unicode_normalize(:nfd).downcase.scan(/[a-z -]/).join.tr(\" \", \"-\") }\np slugs"],
    "en" => ["dishes = [\"Crème brûlée\", \"Café au lait\", \"Éclair\",\n          \"Crêpe with bacon\", \"Jalapeño pizza\"]\n\nslugs = dishes.map do |dish|\n  dish.unicode_normalize(:nfd).gsub(/\\p{Mn}/, \"\").downcase.gsub(\" \", \"-\")\nend",
             "dishes = [\"Crème brûlée\", \"Café au lait\", \"Éclair\",\n          \"Crêpe with bacon\", \"Jalapeño pizza\"]\nslugs = dishes.map { |d| d.unicode_normalize(:nfd).downcase.scan(/[a-z ]/).join.tr(\" \", \"-\") }\np slugs"]
  },
  "bloecke#bonus" => {
    "de" => ["def aussieben(liste)\n  return liste unless block_given?\n\n  behalten = []\n  liste.each { |x| behalten << x if yield(x) }\n  behalten\nend\n\naussieben([3, 8, 12, 5]) { |n| n.even? }",
             "def aussieben(liste)\n  return liste.dup unless block_given?\n\n  neu = []\n  i = 0\n  while i < liste.length\n    neu << liste[i] if yield(liste[i])\n    i += 1\n  end\n  neu\nend\n\np aussieben([3, 8, 12, 5]) { |n| n.even? }"],
    "en" => ["def sift(list)\n  return list unless block_given?\n\n  kept = []\n  list.each { |x| kept << x if yield(x) }\n  kept\nend\n\nsift([3, 8, 12, 5]) { |n| n.even? }",
             "def sift(list)\n  return list.dup unless block_given?\n\n  result = []\n  i = 0\n  while i < list.length\n    result << list[i] if yield(list[i])\n    i += 1\n  end\n  result\nend\n\np sift([3, 8, 12, 5]) { |n| n.even? }"]
  },
  "gitter#bonus" => {
    "de" => ["feld = [\n  \"*...\",\n  \"..*.\",\n  \"....\"\n].map(&:chars)\n\ndef minen_zaehlen(feld)\n  feld.map.with_index do |reihe, z|\n    reihe.map.with_index do |zelle, s|\n      zelle == \"*\" ? \"*\" : ringsum(feld, z, s).count(\"*\")\n    end\n  end\nend\n\nputs minen_zaehlen(feld).map(&:join)",
             "def minen_zaehlen(feld)\n  feld.each_index.map do |z|\n    feld[z].each_index.map do |s|\n      next \"*\" if feld[z][s] == \"*\"\n      [-1, 0, 1].product([-1, 0, 1]).count do |dz, ds|\n        y, x = z + dz, s + ds\n        y >= 0 && x >= 0 && feld[y] && feld[y][x] == \"*\"\n      end\n    end\n  end\nend\np minen_zaehlen([\"*...\", \"..*.\", \"....\"].map(&:chars))"],
    "en" => ["field = [\n  \"*...\",\n  \"..*.\",\n  \"....\"\n].map(&:chars)\n\ndef mine_counts(field)\n  field.map.with_index do |line, r|\n    line.map.with_index do |cell, c|\n      cell == \"*\" ? \"*\" : around(field, r, c).count(\"*\")\n    end\n  end\nend\n\nputs mine_counts(field).map(&:join)",
             "def mine_counts(field)\n  field.each_index.map do |r|\n    field[r].each_index.map do |c|\n      next \"*\" if field[r][c] == \"*\"\n      [-1, 0, 1].product([-1, 0, 1]).count do |dr, dc|\n        y, x = r + dr, c + dc\n        y >= 0 && x >= 0 && field[y] && field[y][x] == \"*\"\n      end\n    end\n  end\nend\np mine_counts([\"*...\", \"..*.\", \"....\"].map(&:chars))"]
  },
  "zahlensysteme#bonus" => {
    "de" => ["def rechte(modus)\n  8.downto(0).map { |i| modus[i] == 1 ? \"rwx\"[(8 - i) % 3] : \"-\" }.join\nend\n\nrechte(0o754)",
             "def rechte(modus)\n  [6, 3, 0].map do |schieb|\n    bits = (modus >> schieb) & 7\n    (bits & 4 > 0 ? \"r\" : \"-\") + (bits & 2 > 0 ? \"w\" : \"-\") + (bits & 1 > 0 ? \"x\" : \"-\")\n  end.join\nend\np rechte(0o754)"],
    "en" => ["def permissions(mode)\n  8.downto(0).map { |i| mode[i] == 1 ? \"rwx\"[(8 - i) % 3] : \"-\" }.join\nend\n\npermissions(0o754)",
             "def permissions(mode)\n  [6, 3, 0].map do |shift|\n    bits = (mode >> shift) & 7\n    (bits & 4 > 0 ? \"r\" : \"-\") + (bits & 2 > 0 ? \"w\" : \"-\") + (bits & 1 > 0 ? \"x\" : \"-\")\n  end.join\nend\np permissions(0o754)"]
  },
  "brueche#bonus" => {
    "de" => ["def gemischte_zahl(q)\n  ganz, rest = q.numerator.divmod(q.denominator)\n  return ganz.to_s if rest == 0\n  bruch = \"\#{rest}/\#{q.denominator}\"\n  return bruch if ganz == 0\n  \"\#{ganz} \#{bruch}\"\nend\n\ngemischte_zahl(9/8r)",
             "def gemischte_zahl(q)\n  ganz = q.floor\n  rest = q - ganz\n  teile = []\n  teile << ganz.to_s if ganz > 0 || rest == 0\n  teile << rest.to_s if rest > 0\n  teile.join(\" \")\nend\np gemischte_zahl(9/8r)"],
    "en" => ["def mixed_number(q)\n  whole, rest = q.numerator.divmod(q.denominator)\n  return whole.to_s if rest == 0\n  fraction = \"\#{rest}/\#{q.denominator}\"\n  return fraction if whole == 0\n  \"\#{whole} \#{fraction}\"\nend\n\nmixed_number(9/8r)",
             "def mixed_number(q)\n  whole = q.floor\n  rest = q - whole\n  parts = []\n  parts << whole.to_s if whole > 0 || rest == 0\n  parts << rest.to_s if rest > 0\n  parts.join(\" \")\nend\np mixed_number(9/8r)"]
  },
  "ausnahmen#bonus" => {
    "de" => ["def streifen_lesen(text)\n  anzahl = Integer(text)\n  raise ArgumentError, \"zu viel Speck: \#{anzahl}\" if anzahl > 10\n\n  anzahl\nend\n\ndef bestellungen(texte)\n  texte.map do |text|\n    begin\n      streifen_lesen(text)\n    rescue ArgumentError => e\n      e.message\n    end\n  end\nend\n\nbestellungen([\"3\", \"50\", \"Speck\"])",
             "def streifen_lesen(text)\n  anzahl = Integer(text)\n  if anzahl > 10\n    raise ArgumentError, \"zu viel Speck: \#{anzahl}\"\n  end\n  anzahl\nend\n\ndef bestellungen(texte)\n  texte.map do |text|\n    streifen_lesen(text)\n  rescue ArgumentError => e\n    e.message\n  end\nend\n\np bestellungen([\"3\", \"50\", \"Speck\"])"],
    "en" => ["def read_strips(text)\n  count = Integer(text)\n  raise ArgumentError, \"too much bacon: \#{count}\" if count > 10\n\n  count\nend\n\ndef take_orders(texts)\n  texts.map do |text|\n    begin\n      read_strips(text)\n    rescue ArgumentError => e\n      e.message\n    end\n  end\nend\n\ntake_orders([\"3\", \"50\", \"bacon\"])",
             "def read_strips(text)\n  count = Integer(text)\n  if count > 10\n    raise ArgumentError, \"too much bacon: \#{count}\"\n  end\n  count\nend\n\ndef take_orders(texts)\n  texts.map do |text|\n    read_strips(text)\n  rescue ArgumentError => e\n    e.message\n  end\nend\n\np take_orders([\"3\", \"50\", \"bacon\"])"]
  },
  "enumeratoren#bonus" => {
    "de" => ["def reise_laenge(n)\n  schritte = 0\n  while n != 1\n    n = n.even? ? n / 2 : 3 * n + 1\n    schritte += 1\n  end\n  schritte\nend\n\ndef lange_reisen(anzahl, schritte)\n  (1..).lazy.select { |n| reise_laenge(n) > schritte }.first(anzahl)\nend\n\nlange_reisen(3, 100)",
             "def reise(n)\n  n == 1 ? 0 : 1 + reise(n.even? ? n / 2 : 3 * n + 1)\nend\n\ndef lange_reisen(anzahl, schritte)\n  (1..).lazy.reject { |n| reise(n) <= schritte }.first(anzahl)\nend\n\np lange_reisen(3, 100)"],
    "en" => ["def journey_length(n)\n  steps = 0\n  while n != 1\n    n = n.even? ? n / 2 : 3 * n + 1\n    steps += 1\n  end\n  steps\nend\n\ndef long_journeys(count, steps)\n  (1..).lazy.select { |n| journey_length(n) > steps }.first(count)\nend\n\nlong_journeys(3, 100)",
             "def journey(n)\n  n == 1 ? 0 : 1 + journey(n.even? ? n / 2 : 3 * n + 1)\nend\n\ndef long_journeys(count, steps)\n  (1..).lazy.reject { |n| journey(n) <= steps }.first(count)\nend\n\np long_journeys(3, 100)"]
  },
  "sortierverfahren#bonus" => {
    "de" => ["def quicksort(liste)\n  return liste if liste.size <= 1\n  pivot = liste.first\n  kleine, grosse = liste.drop(1).partition { |k| k < pivot }\n  quicksort(kleine) + [pivot] + quicksort(grosse)\nend\n\nquicksort([5, 2, 8, 1, 9, 3, 7, 4])",
             "def quicksort(liste)\n  return liste if liste.size <= 1\n  pivot = liste[0]\n  rest = liste[1..]\n  kleiner = rest.select { |k| k < pivot }\n  sonst = rest.reject { |k| k < pivot }\n  quicksort(kleiner) + [pivot] + quicksort(sonst)\nend\np quicksort([5, 2, 8, 1, 9, 3, 7, 4])",
             "# no liste.sort here\ndef quicksort(liste)\n  return liste if liste.empty?\n  pivot, *rest = liste\n  kleine, grosse = rest.partition { |c| c < pivot }\n  [*quicksort(kleine), pivot, *quicksort(grosse)]\nend"],
    "en" => ["def quicksort(list)\n  return list if list.size <= 1\n  pivot = list.first\n  small, big = list.drop(1).partition { |c| c < pivot }\n  quicksort(small) + [pivot] + quicksort(big)\nend\n\nquicksort([5, 2, 8, 1, 9, 3, 7, 4])",
             "def quicksort(list)\n  return list if list.size <= 1\n  pivot = list[0]\n  rest = list[1..]\n  smaller = rest.select { |c| c < pivot }\n  others = rest.reject { |c| c < pivot }\n  quicksort(smaller) + [pivot] + quicksort(others)\nend\np quicksort([5, 2, 8, 1, 9, 3, 7, 4])",
             "# no list.sort here\ndef quicksort(list)\n  return list if list.empty?\n  pivot, *rest = list\n  small, big = rest.partition { |c| c < pivot }\n  [*quicksort(small), pivot, *quicksort(big)]\nend"]
  },
  "kombinatorik#bonus" => {
    "de" => ["staerken = { \"Chunky\" => 7, \"Kaz\" => 3, \"Isi\" => 5,\n             \"Bo\" => 8, \"Mo\" => 2, \"Lu\" => 4 }\n\ndef faire_teams(staerken)\n  namen = staerken.keys\n  paare = namen.combination(namen.size / 2).map { |team| [team, namen - team] }\n  paare.min_by do |eins, zwei|\n    (eins.sum { |n| staerken[n] } - zwei.sum { |n| staerken[n] }).abs\n  end\nend\n\nfaire_teams(staerken)",
             "staerken = { \"Chunky\" => 7, \"Kaz\" => 3, \"Isi\" => 5,\n             \"Bo\" => 8, \"Mo\" => 2, \"Lu\" => 4 }\n\ndef faire_teams(staerken)\n  namen = staerken.keys\n  gesamt = staerken.values.sum\n  bestes = nil\n  namen.combination(namen.size / 2) do |team|\n    abstand = (2 * team.sum { |n| staerken[n] } - gesamt).abs\n    bestes = [abstand, team] if bestes.nil? || abstand < bestes[0]\n  end\n  [bestes[1], namen - bestes[1]]\nend\np faire_teams(staerken)"],
    "en" => ["strengths = { \"Chunky\" => 7, \"Kaz\" => 3, \"Isi\" => 5,\n              \"Bo\" => 8, \"Mo\" => 2, \"Lu\" => 4 }\n\ndef fair_teams(strengths)\n  names = strengths.keys\n  pairs = names.combination(names.size / 2).map { |team| [team, names - team] }\n  pairs.min_by do |one, two|\n    (one.sum { |n| strengths[n] } - two.sum { |n| strengths[n] }).abs\n  end\nend\n\nfair_teams(strengths)",
             "strengths = { \"Chunky\" => 7, \"Kaz\" => 3, \"Isi\" => 5,\n              \"Bo\" => 8, \"Mo\" => 2, \"Lu\" => 4 }\n\ndef fair_teams(strengths)\n  names = strengths.keys\n  total = strengths.values.sum\n  best = nil\n  names.combination(names.size / 2) do |team|\n    gap = (2 * team.sum { |n| strengths[n] } - total).abs\n    best = [gap, team] if best.nil? || gap < best[0]\n  end\n  [best[1], names - best[1]]\nend\np fair_teams(strengths)"]
  },
  "backtracking#bonus" => {
    "de" => ["raetsel = [\n  [0, 0, 0, 3],\n  [0, 4, 0, 0],\n  [0, 0, 3, 0],\n  [2, 0, 0, 0]\n]\n\ndef erlaubt?(gitter, z, s, zahl)\n  return false if gitter[z].include?(zahl)                  # die Zeile\n  return false if gitter.any? { |zeile| zeile[s] == zahl }  # die Spalte\n  z0 = z / 2 * 2                                            # das Kästchen\n  s0 = s / 2 * 2\n  kaestchen = [gitter[z0][s0], gitter[z0][s0 + 1],\n               gitter[z0 + 1][s0], gitter[z0 + 1][s0 + 1]]\n  !kaestchen.include?(zahl)\nend\n\ndef sudoku_loesen(gitter)\n  z = gitter.index { |zeile| zeile.include?(0) }\n  return gitter unless z\n  s = gitter[z].index(0)\n  (1..4).each do |zahl|\n    next unless erlaubt?(gitter, z, s, zahl)\n    gitter[z][s] = zahl\n    return gitter if sudoku_loesen(gitter)\n    gitter[z][s] = 0\n  end\n  nil\nend\n\nsudoku_loesen(raetsel)",
             "raetsel = [\n  [0, 0, 0, 3],\n  [0, 4, 0, 0],\n  [0, 0, 3, 0],\n  [2, 0, 0, 0]\n]\n\ndef erlaubt?(gitter, z, s, zahl)\n  return false if gitter[z].include?(zahl)                  # die Zeile\n  return false if gitter.any? { |zeile| zeile[s] == zahl }  # die Spalte\n  z0 = z / 2 * 2                                            # das Kästchen\n  s0 = s / 2 * 2\n  kaestchen = [gitter[z0][s0], gitter[z0][s0 + 1],\n               gitter[z0 + 1][s0], gitter[z0 + 1][s0 + 1]]\n  !kaestchen.include?(zahl)\nend\n\ndef sudoku_loesen(gitter)\n  (0..3).each do |z|\n    (0..3).each do |s|\n      next unless gitter[z][s] == 0\n      (1..4).each do |zahl|\n        next unless erlaubt?(gitter, z, s, zahl)\n        gitter[z][s] = zahl\n        return gitter if sudoku_loesen(gitter)\n      end\n      gitter[z][s] = 0\n      return nil\n    end\n  end\n  gitter\nend\nsudoku_loesen(raetsel).each { |zeile| puts zeile.join(\" \") }"],
    "en" => ["puzzle = [\n  [0, 0, 0, 3],\n  [0, 4, 0, 0],\n  [0, 0, 3, 0],\n  [2, 0, 0, 0]\n]\n\ndef allowed?(grid, r, c, n)\n  return false if grid[r].include?(n)                # the row\n  return false if grid.any? { |row| row[c] == n }    # the column\n  r0 = r / 2 * 2                                     # the 2×2 box\n  c0 = c / 2 * 2\n  box = [grid[r0][c0], grid[r0][c0 + 1],\n         grid[r0 + 1][c0], grid[r0 + 1][c0 + 1]]\n  !box.include?(n)\nend\n\ndef solve_sudoku(grid)\n  r = grid.index { |row| row.include?(0) }\n  return grid unless r\n  c = grid[r].index(0)\n  (1..4).each do |n|\n    next unless allowed?(grid, r, c, n)\n    grid[r][c] = n\n    return grid if solve_sudoku(grid)\n    grid[r][c] = 0\n  end\n  nil\nend\n\nsolve_sudoku(puzzle)",
             "puzzle = [\n  [0, 0, 0, 3],\n  [0, 4, 0, 0],\n  [0, 0, 3, 0],\n  [2, 0, 0, 0]\n]\n\ndef allowed?(grid, r, c, n)\n  return false if grid[r].include?(n)                # the row\n  return false if grid.any? { |row| row[c] == n }    # the column\n  r0 = r / 2 * 2                                     # the 2×2 box\n  c0 = c / 2 * 2\n  box = [grid[r0][c0], grid[r0][c0 + 1],\n         grid[r0 + 1][c0], grid[r0 + 1][c0 + 1]]\n  !box.include?(n)\nend\n\ndef solve_sudoku(grid)\n  (0..3).each do |r|\n    (0..3).each do |c|\n      next unless grid[r][c] == 0\n      (1..4).each do |n|\n        next unless allowed?(grid, r, c, n)\n        grid[r][c] = n\n        return grid if solve_sudoku(grid)\n      end\n      grid[r][c] = 0\n      return nil\n    end\n  end\n  grid\nend\nsolve_sudoku(puzzle).each { |row| puts row.join(\" \") }"]
  },
  "stapel#bonus" => {
    "de" => ["def upn(text)\n  stapel = []\n  text.split.each do |teil|\n    if %w[+ - * /].include?(teil)\n      rechts = stapel.pop\n      links = stapel.pop\n      stapel.push(case teil\n                  when \"+\" then links + rechts\n                  when \"-\" then links - rechts\n                  when \"*\" then links * rechts\n                  else links / rechts\n                  end)\n    else\n      stapel.push(teil.to_i)\n    end\n  end\n  stapel.last\nend\n\nupn(\"3 4 + 2 *\")",
             "def upn(text)\n  stapel = []\n  text.split.each do |teil|\n    if teil.match?(/\\A\\d+\\z/)\n      stapel.push(teil.to_i)\n    else\n      rechts, links = stapel.pop, stapel.pop\n      stapel.push(links.send(teil, rechts))\n    end\n  end\n  stapel.pop\nend\np upn(\"3 4 + 2 *\")"],
    "en" => ["def rpn(text)\n  stack = []\n  text.split.each do |part|\n    if %w[+ - * /].include?(part)\n      right = stack.pop\n      left = stack.pop\n      stack.push(case part\n                 when \"+\" then left + right\n                 when \"-\" then left - right\n                 when \"*\" then left * right\n                 else left / right\n                 end)\n    else\n      stack.push(part.to_i)\n    end\n  end\n  stack.last\nend\n\nrpn(\"3 4 + 2 *\")",
             "def rpn(text)\n  stack = []\n  text.split.each do |part|\n    if part.match?(/\\A\\d+\\z/)\n      stack.push(part.to_i)\n    else\n      right, left = stack.pop, stack.pop\n      stack.push(left.send(part, right))\n    end\n  end\n  stack.pop\nend\np rpn(\"3 4 + 2 *\")"]
  },
  "labyrinth#bonus" => {
    "de" => ["def speckspur(labyrinth)\n  start = finde(labyrinth, \"S\")\n  abstand = { start => 0 }\n  schlange = [start]\n  until schlange.empty?\n    zelle = schlange.shift\n    freie_nachbarn(labyrinth, zelle).each do |n|\n      next if abstand.key?(n)\n      abstand[n] = abstand[zelle] + 1\n      schlange.push(n)\n    end\n  end\n  zelle = finde(labyrinth, \"Z\")\n  return nil unless abstand[zelle]\n  bild = labyrinth.map(&:dup)\n  while abstand[zelle] > 0\n    ring = abstand[zelle] - 1\n    zelle = freie_nachbarn(labyrinth, zelle).find { |n| abstand[n] == ring }\n    z, s = zelle\n    bild[z][s] = \"*\" if bild[z][s] == \".\"\n  end\n  bild\nend\n\nputs speckspur(labyrinth)",
             "def speckspur(labyrinth)\n  start = finde(labyrinth, \"S\")\n  kam_von = { start => nil }\n  schlange = [start]\n  until schlange.empty?\n    zelle = schlange.shift\n    freie_nachbarn(labyrinth, zelle).each do |n|\n      next if kam_von.key?(n)\n      kam_von[n] = zelle\n      schlange << n\n    end\n  end\n  ziel = finde(labyrinth, \"Z\")\n  return nil unless kam_von.key?(ziel)\n  bild = labyrinth.map(&:dup)\n  zelle = kam_von[ziel]\n  while zelle != start\n    bild[zelle[0]][zelle[1]] = \"*\"\n    zelle = kam_von[zelle]\n  end\n  bild\nend\np speckspur([\"S..\", \"#.#\", \"..Z\"])"],
    "en" => ["def bacon_trail(maze)\n  start = locate(maze, \"S\")\n  dist = { start => 0 }\n  queue = [start]\n  until queue.empty?\n    cell = queue.shift\n    open_neighbours(maze, cell).each do |n|\n      next if dist.key?(n)\n      dist[n] = dist[cell] + 1\n      queue.push(n)\n    end\n  end\n  cell = locate(maze, \"G\")\n  return nil unless dist[cell]\n  picture = maze.map(&:dup)\n  while dist[cell] > 0\n    ring = dist[cell] - 1\n    cell = open_neighbours(maze, cell).find { |n| dist[n] == ring }\n    r, c = cell\n    picture[r][c] = \"*\" if picture[r][c] == \".\"\n  end\n  picture\nend\n\nputs bacon_trail(maze)",
             "def bacon_trail(maze)\n  start = locate(maze, \"S\")\n  came_from = { start => nil }\n  queue = [start]\n  until queue.empty?\n    cell = queue.shift\n    open_neighbours(maze, cell).each do |n|\n      next if came_from.key?(n)\n      came_from[n] = cell\n      queue << n\n    end\n  end\n  goal = locate(maze, \"G\")\n  return nil unless came_from.key?(goal)\n  picture = maze.map(&:dup)\n  cell = came_from[goal]\n  while cell != start\n    picture[cell[0]][cell[1]] = \"*\"\n    cell = came_from[cell]\n  end\n  picture\nend\np bacon_trail([\"S..\", \"#.#\", \"..G\"])"]
  },
  "aehnlich#bonus" => {
    "de" => ["def tippfehler_abstand(a, b)\n  tabelle = [(0..b.length).to_a]\n  1.upto(a.length) do |i|\n    zeile = [i]\n    1.upto(b.length) do |j|\n      kosten = a[i - 1] == b[j - 1] ? 0 : 1\n      oben = tabelle[i - 1][j] + 1\n      links = zeile[j - 1] + 1\n      schraeg = tabelle[i - 1][j - 1] + kosten\n      bestes = [oben, links, schraeg].min\n      tausch = i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]\n      bestes = [bestes, tabelle[i - 2][j - 2] + 1].min if tausch\n      zeile << bestes\n    end\n    tabelle << zeile\n  end\n  tabelle.last.last\nend\n\ntippfehler_abstand(\"Sepck\", \"Speck\")",
             "def tippfehler_abstand(a, b, memo = {})\n  return b.length if a.empty?\n  return a.length if b.empty?\n  memo[[a, b]] ||=\n    if a[0] == b[0]\n      tippfehler_abstand(a[1..], b[1..], memo)\n    else\n      moeglich = [tippfehler_abstand(a[1..], b, memo),\n                  tippfehler_abstand(a, b[1..], memo),\n                  tippfehler_abstand(a[1..], b[1..], memo)]\n      if a[0] == b[1] && a[1] == b[0]\n        moeglich << tippfehler_abstand(a[2..], b[2..], memo)\n      end\n      1 + moeglich.min\n    end\nend\np tippfehler_abstand(\"Fcuhs\", \"Fuchs\")"],
    "en" => ["def typo_distance(a, b)\n  table = [(0..b.length).to_a]\n  1.upto(a.length) do |i|\n    row = [i]\n    1.upto(b.length) do |j|\n      cost = a[i - 1] == b[j - 1] ? 0 : 1\n      above = table[i - 1][j] + 1\n      left = row[j - 1] + 1\n      diagonal = table[i - 1][j - 1] + cost\n      best = [above, left, diagonal].min\n      swap = i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]\n      best = [best, table[i - 2][j - 2] + 1].min if swap\n      row << best\n    end\n    table << row\n  end\n  table.last.last\nend\n\ntypo_distance(\"bcaon\", \"bacon\")",
             "def typo_distance(a, b, memo = {})\n  return b.length if a.empty?\n  return a.length if b.empty?\n  memo[[a, b]] ||=\n    if a[0] == b[0]\n      typo_distance(a[1..], b[1..], memo)\n    else\n      options = [typo_distance(a[1..], b, memo),\n                 typo_distance(a, b[1..], memo),\n                 typo_distance(a[1..], b[1..], memo)]\n      if a[0] == b[1] && a[1] == b[0]\n        options << typo_distance(a[2..], b[2..], memo)\n      end\n      1 + options.min\n    end\nend\np typo_distance(\"chnuky\", \"chunky\")"]
  },
  "lebensspiel#bonus" => {
    "de" => ["def naechste_generation_rund(gitter)\n  zeilen = gitter.length\n  spalten = gitter[0].length\n  versatz = [-1, 0, 1].product([-1, 0, 1]) - [[0, 0]]\n  zeilen.times.map do |z|\n    spalten.times.map do |s|\n      n = versatz.count do |dz, ds|\n        gitter[(z + dz) % zeilen][(s + ds) % spalten] == \"#\"\n      end\n      lebt = gitter[z][s] == \"#\"\n      n == 3 || (lebt && n == 2) ? \"#\" : \".\"\n    end.join\n  end\nend\n\nputs naechste_generation_rund(%w[....# ....# ....# ..... .....])",
             "def naechste_generation_rund(gitter)\n  h = gitter.size\n  b = gitter.first.size\n  gitter.each_index.map do |z|\n    (0...b).map do |s|\n      n = 0\n      [-1, 0, 1].each do |dz|\n        [-1, 0, 1].each do |ds|\n          next if dz.zero? && ds.zero?\n          n += 1 if gitter[(z + dz) % h][(s + ds) % b] == \"#\"\n        end\n      end\n      n == 3 || (n == 2 && gitter[z][s] == \"#\") ? \"#\" : \".\"\n    end.join\n  end\nend\np naechste_generation_rund([\"#...#\", \".....\", \".....\", \".....\", \"#...#\"])"],
    "en" => ["def next_generation_wrapped(grid)\n  rows = grid.length\n  cols = grid[0].length\n  offsets = [-1, 0, 1].product([-1, 0, 1]) - [[0, 0]]\n  rows.times.map do |r|\n    cols.times.map do |c|\n      n = offsets.count do |dr, dc|\n        grid[(r + dr) % rows][(c + dc) % cols] == \"#\"\n      end\n      alive = grid[r][c] == \"#\"\n      n == 3 || (alive && n == 2) ? \"#\" : \".\"\n    end.join\n  end\nend\n\nputs next_generation_wrapped(%w[....# ....# ....# ..... .....])",
             "def next_generation_wrapped(grid)\n  h = grid.size\n  w = grid.first.size\n  grid.each_index.map do |r|\n    (0...w).map do |c|\n      n = 0\n      [-1, 0, 1].each do |dr|\n        [-1, 0, 1].each do |dc|\n          next if dr.zero? && dc.zero?\n          n += 1 if grid[(r + dr) % h][(c + dc) % w] == \"#\"\n        end\n      end\n      n == 3 || (n == 2 && grid[r][c] == \"#\") ? \"#\" : \".\"\n    end.join\n  end\nend\np next_generation_wrapped([\"#...#\", \".....\", \".....\", \".....\", \"#...#\"])"]
  },
  "markov#bonus" => {
    "de" => ["def plappern(tabelle, start, n, wuerfel)\n  woerter = [start]\n  while woerter.length < n\n    nachfolger = tabelle.fetch(woerter.last, [])\n    break if nachfolger.empty?\n    woerter << nachfolger.sample(random: wuerfel)\n  end\n  woerter.join(\" \")\nend\n\nplappern(tabelle, \"der\", 12, Random.new(24))",
             "def plappern(tabelle, start, n, wuerfel)\n  wort = start\n  text = [wort]\n  (n - 1).times do\n    wort = (tabelle[wort] || []).sample(random: wuerfel)\n    break unless wort\n    text << wort\n  end\n  text.join(\" \")\nend\np plappern({ \"knuspriger\" => [\"speck\"], \"speck\" => [\"knuspriger\"] }, \"knuspriger\", 4, Random.new(1))"],
    "en" => ["def babble(table, start, n, random)\n  words = [start]\n  while words.length < n\n    followers = table.fetch(words.last, [])\n    break if followers.empty?\n    words << followers.sample(random: random)\n  end\n  words.join(\" \")\nend\n\nbabble(table, \"the\", 12, Random.new(24))",
             "def babble(table, start, n, random)\n  word = start\n  out = [word]\n  (n - 1).times do\n    word = (table[word] || []).sample(random: random)\n    break unless word\n    out << word\n  end\n  out.join(\" \")\nend\np babble({ \"chunky\" => [\"bacon\"], \"bacon\" => [\"chunky\"] }, \"chunky\", 4, Random.new(1))"]
  },
  "operatoren#bonus" => {
    "de" => ["class Versionsnummer\n  include Comparable\n\n  def initialize(text)\n    @text = text\n  end\n\n  def to_s\n    @text\n  end\n\n  def teile\n    @text.split(\".\").map(&:to_i)\n  end\n\n  def <=>(other)\n    teile <=> other.teile\n  end\nend\n\nVersionsnummer.new(\"1.10.0\") > Versionsnummer.new(\"1.9.2\")",
             "class Versionsnummer\n  include Comparable\n  attr_reader :teile\n\n  def initialize(text)\n    @text = text\n    @teile = text.split(\".\").map { |t| Integer(t) }\n  end\n\n  def to_s = @text\n\n  def <=>(andere)\n    teile <=> andere.teile\n  end\nend\n\np [Versionsnummer.new(\"1.10.0\"), Versionsnummer.new(\"1.9.2\")].max.to_s"],
    "en" => ["class VersionNumber\n  include Comparable\n\n  def initialize(text)\n    @text = text\n  end\n\n  def to_s\n    @text\n  end\n\n  def parts\n    @text.split(\".\").map(&:to_i)\n  end\n\n  def <=>(other)\n    parts <=> other.parts\n  end\nend\n\nVersionNumber.new(\"1.10.0\") > VersionNumber.new(\"1.9.2\")",
             "class VersionNumber\n  include Comparable\n  attr_reader :parts\n\n  def initialize(text)\n    @text = text\n    @parts = text.split(\".\").map { |t| Integer(t) }\n  end\n\n  def to_s = @text\n\n  def <=>(another)\n    parts <=> another.parts\n  end\nend\n\np [VersionNumber.new(\"1.10.0\"), VersionNumber.new(\"1.9.2\")].max.to_s"]
  },
  "fehler" => {
    "de" => [%(fuchs = { name: "Chunky", streifen: 3 }\n\ndef satz(tier)\n  "\#{tier[:name]} isst \#{tier[:streifen]} Streifen Speck."\nend\n\nsatz(fuchs)),
             %(fuchs = { name: "Chunky", streifen: 3 }\n\ndef satz(tier)\n  "\#{tier[:name]} isst " + tier[:streifen].to_s + " Streifen Speck."\nend\n\nputs satz(fuchs)),
             %(fuchs = { name: "Chunky", streifen: 3 }\n\ndef satz(tier)\n  puts "\#{tier[:name]} isst \#{tier[:streifen]} Streifen Speck."\nend\n\nsatz(fuchs))],
    "en" => [%(fox = { name: "Chunky", strips: 3 }\n\ndef sentence(animal)\n  "\#{animal[:name]} eats \#{animal[:strips]} strips of bacon."\nend\n\nsentence(fox)),
             %(fox = { name: "Chunky", strips: 3 }\n\ndef sentence(animal)\n  "\#{animal[:name]} eats " + animal[:strips].to_s + " strips of bacon."\nend\n\nputs sentence(fox)),
             # the sentence printed inside the method
             %(fox = { name: "Chunky", strips: 3 }\n\ndef sentence(animal)\n  puts "\#{animal[:name]} eats \#{animal[:strips]} strips of bacon."\nend\n\nsentence(fox))]
  },
  "vererbung" => {
    "de" => [%(class Waldtier\n  attr_reader :name\n  def initialize(name)\n    @name = name\n  end\n  def laut\n    "..."\n  end\n  def vorstellen\n    "Ich bin \#{name} und sage \#{laut}"\n  end\nend\n\nclass Rotfuchs < Waldtier\n  def laut\n    "Chunky Bacon!"\n  end\nend\n\nRotfuchs.new("Chunky").vorstellen)],
    "en" => [%(class ForestAnimal\n  attr_reader :name\n  def initialize(name)\n    @name = name\n  end\n  def sound\n    "..."\n  end\n  def introduce\n    "I am \#{name} and I say \#{sound}"\n  end\nend\n\nclass RedFox < ForestAnimal\n  def sound\n    "Chunky Bacon!"\n  end\nend\n\nRedFox.new("Chunky").introduce)]
  },
  "doku" => {
    "de" => [%(quersumme = 2026.digits.sum\npaare = [1, 2, 3, 4, 5, 6].each_slice(2).to_a)],
    "en" => [%(digit_sum = 2026.digits.sum\npairs = [1, 2, 3, 4, 5, 6].each_slice(2).to_a)]
  },
  "methoden" => {
    "de" => [%(def quadrat(zahl)\n  zahl * zahl\nend\n\nquadrat(9))],
    "en" => [%(def square(number)\n  number * number\nend\n\nsquare(9))]
  },
  # the snowflake, and the inward one ("anti-snowflake"): both are the recursion
  "turtle" => {
    "de" => [%(def koch(laenge, tiefe)\n  if tiefe == 0\n    forward laenge\n  else\n    koch(laenge / 3.0, tiefe - 1)\n    left 60\n    koch(laenge / 3.0, tiefe - 1)\n    right 120\n    koch(laenge / 3.0, tiefe - 1)\n    left 60\n    koch(laenge / 3.0, tiefe - 1)\n  end\nend\n\nturtle do\n  3.times do\n    koch(270, 3)\n    right 120\n  end\nend),
             %(def koch(laenge, tiefe)\n  if tiefe == 0\n    forward laenge\n  else\n    koch(laenge / 3.0, tiefe - 1)\n    right 60\n    koch(laenge / 3.0, tiefe - 1)\n    left 120\n    koch(laenge / 3.0, tiefe - 1)\n    right 60\n    koch(laenge / 3.0, tiefe - 1)\n  end\nend\n\nturtle do\n  3.times do\n    koch(270, 3)\n    right 120\n  end\nend)],
    "en" => [%(def koch(length, depth)\n  if depth == 0\n    forward length\n  else\n    koch(length / 3.0, depth - 1)\n    left 60\n    koch(length / 3.0, depth - 1)\n    right 120\n    koch(length / 3.0, depth - 1)\n    left 60\n    koch(length / 3.0, depth - 1)\n  end\nend\n\nturtle do\n  3.times do\n    koch(270, 3)\n    right 120\n  end\nend),
             %(def koch(length, depth)\n  if depth == 0\n    forward length\n  else\n    koch(length / 3.0, depth - 1)\n    right 60\n    koch(length / 3.0, depth - 1)\n    left 120\n    koch(length / 3.0, depth - 1)\n    right 60\n    koch(length / 3.0, depth - 1)\n  end\nend\n\nturtle do\n  3.times do\n    koch(270, 3)\n    right 120\n  end\nend)]
  },
  "klassen" => {
    "de" => [%(class Fuchs\n  attr_reader :name\n  def initialize(name)\n    @name = name\n  end\n  def sprich\n    "Chunky Bacon!"\n  end\nend\nf = Fuchs.new("Kaz")\nf.sprich)],
    "en" => [%(class Fox\n  attr_reader :name\n  def initialize(name)\n    @name = name\n  end\n  def speak\n    "Chunky Bacon!"\n  end\nend\nf = Fox.new("Kaz")\nf.speak)]
  },
  "module" => {
    "de" => [%(module Hoeflich\n  def danke\n    "Vielen Dank!"\n  end\nend\n\nclass Dachs\n  include Hoeflich\nend\n\nDachs.new.danke),
             %(module Hoeflich\n  def danke = "Vielen Dank!"\nend\n\nclass Dachs\nend\nDachs.include(Hoeflich)\n\nputs Dachs.new.danke)],
    "en" => [%(module Polite\n  def thanks\n    "Thank you!"\n  end\nend\n\nclass Badger\n  include Polite\nend\n\nBadger.new.thanks),
             # endless method, the module mixed in from outside, the result printed
             %(module Polite\n  def thanks = "Thank you!"\nend\n\nclass Badger\nend\nBadger.include(Polite)\n\nputs Badger.new.thanks)]
  },
  "irb" => {
    "de" => [%(def verdreifachen(zahl)\n  zahl * 3\nend\n\nverdreifachen(15))],
    "en" => [%(def triple(n)\n  n * 3\nend\n\ntriple(15))]
  },
  "gems" => {
    "de" => [%(install_gem "chunky_png"\nrequire "chunky_png"\nflagge = ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::WHITE)\n8.times do |y|\n  if y.even?\n    8.times { |x| flagge[x, y] = ChunkyPNG::Color.rgb(193, 74, 46) }\n  end\nend\nshow_image flagge)],
    "en" => [%(install_gem "chunky_png"\nrequire "chunky_png"\nflag = ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::WHITE)\n8.times do |y|\n  if y.even?\n    8.times { |x| flag[x, y] = ChunkyPNG::Color.rgb(193, 74, 46) }\n  end\nend\nshow_image flag)]
  },
  "bundler" => {
    "de" => [%(require "rubygems/requirement"\n\ndef neueste_passende(index, name, *anforderungen)\n  anforderung = Gem::Requirement.new(*anforderungen)\n  index.fetch(name, [])\n       .select { |v| anforderung.satisfied_by?(Gem::Version.new(v)) }\n       .max_by { |v| Gem::Version.new(v) }\nend\n\ndef alle_aufloesen(index, wuensche)\n  wuensche.to_h do |name, anforderungen|\n    version = neueste_passende(index, name, *Array(anforderungen))\n    raise "keine Version von \#{name} passt zu \#{anforderungen}" unless version\n    [name, version]\n  end\nend\n\nindex = {\n  "rack" => ["2.2.9", "3.0.0", "3.1.8", "3.2.7"],\n  "sinatra" => ["3.2.0", "4.0.0", "4.1.1", "4.2.2"],\n  "tilt" => ["1.4.1", "2.0.9", "2.0.10", "2.0.11"],\n}\np neueste_passende(index, "rack", "~> 3.1")\np neueste_passende(index, "tilt", "~> 2.0")\np neueste_passende(index, "rack", "~> 4.0")\nalle_aufloesen(index, { "sinatra" => "~> 4.1", "rack" => [">= 3.0", "< 3.2"] }))],
    "en" => [%(require "rubygems/requirement"\n\ndef newest_match(index, name, *requirements)\n  requirement = Gem::Requirement.new(*requirements)\n  index.fetch(name, [])\n       .select { |v| requirement.satisfied_by?(Gem::Version.new(v)) }\n       .max_by { |v| Gem::Version.new(v) }\nend\n\ndef resolve_all(index, wishes)\n  wishes.to_h do |name, requirements|\n    version = newest_match(index, name, *Array(requirements))\n    raise "no version of \#{name} fits \#{requirements}" unless version\n    [name, version]\n  end\nend\n\nindex = {\n  "rack" => ["2.2.9", "3.0.0", "3.1.8", "3.2.7"],\n  "sinatra" => ["3.2.0", "4.0.0", "4.1.1", "4.2.2"],\n  "tilt" => ["1.4.1", "2.0.9", "2.0.10", "2.0.11"],\n}\np newest_match(index, "rack", "~> 3.1")\np newest_match(index, "tilt", "~> 2.0")\np newest_match(index, "rack", "~> 4.0")\nresolve_all(index, { "sinatra" => "~> 4.1", "rack" => [">= 3.0", "< 3.2"] }))]
  },
  "html" => {
    "de" => [%(def adressen(baum)\n  baum.css("a").map { |link| link["href"] }\nend\n\nadressen(doc))],
    "en" => [%(def addresses(tree)\n  tree.css("a").map { |link| link["href"] }\nend\n\naddresses(doc))]
  },
  "rack" => {
    "de" => [%(install_gem "rack"\nrequire "rack"\nclass Versalien\n  def initialize(app)\n    @app = app\n  end\n  def call(env)\n    status, headers, body = @app.call(env)\n    gross = []\n    body.each { |stueck| gross << stueck.upcase }\n    body.close if body.respond_to?(:close)\n    [status, headers.merge("x-versalien" => "an"), gross]\n  end\nend\nschlicht = ->(env) { [200, { "content-type" => "text/html" }, ["<h1>Hallo, Rack!</h1>"]] }\nshow_browser Versalien.new(schlicht), "/")],
    "en" => [%(install_gem "rack"\nrequire "rack"\nclass Capitals\n  def initialize(app)\n    @app = app\n  end\n  def call(env)\n    status, headers, body = @app.call(env)\n    upper = []\n    body.each { |part| upper << part.upcase }\n    body.close if body.respond_to?(:close)\n    [status, headers.merge("x-capitals" => "on"), upper]\n  end\nend\nplain = ->(env) { [200, { "content-type" => "text/html" }, ["<h1>Hello, Rack!</h1>"]] }\nshow_browser Capitals.new(plain), "/")]
  },
  "sinatra" => {
    "de" => [%(install_gem "sinatra"\nrequire "sinatra/base"\n\nclass MeineSeite < Sinatra::Base\n  get "/" do\n    "<h1>Meine Seite</h1>"\n  end\n\n  get "/angebot/:gericht" do\n    "Heute gibt es \#{params[:gericht]}"\n  end\nend\n\nshow_browser MeineSeite, "/angebot/Tee")],
    "en" => [%(install_gem "sinatra"\nrequire "sinatra/base"\n\nclass MySite < Sinatra::Base\n  get "/" do\n    "<h1>My Site</h1>"\n  end\n\n  get "/special/:dish" do\n    "Today we serve \#{params[:dish]}"\n  end\nend\n\nshow_browser MySite, "/special/tea")]
  },
  "http" => {
    "de" => [%(require "net/http"\nrequire "json"\ninfo = JSON.parse(Net::HTTP.get(URI("https://rubygems.org/api/v1/gems/sinatra.json")))\ninfo["downloads"])],
    "en" => [%(require "net/http"\nrequire "json"\ninfo = JSON.parse(Net::HTTP.get(URI("https://rubygems.org/api/v1/gems/sinatra.json")))\ninfo["downloads"])]
  },
  "bigdecimal" => {
    "de" => [%(require "bigdecimal/util"\ntotal = "4.20".to_d * 3 + "1.15".to_d * 2 + "3.80".to_d\ntotal)],
    "en" => [%(require "bigdecimal/util"\ntotal = "4.20".to_d * 3 + "1.15".to_d * 2 + "3.80".to_d\ntotal)]
  },
  "three" => {
    "de" => [
      %(turm = Three::Scene.new\nturm.add(Three::AmbientLight.new(0xffffff, 0.4))\nlampe = Three::DirectionalLight.new(0xffffff, 2.0)\nlampe.position.set(2, 4, 3)\nturm.add(lampe)\n\n3.times do |i|\n  klotz = Three::Mesh.new(\n    Three::BoxGeometry.new(1, 1, 1),\n    Three::MeshStandardMaterial.new(color: 0xe8722a)\n  )\n  klotz.position.y = i - 1.0\n  turm.add(klotz)\nend\n\nshow_three turm, kamera do\n  turm.rotation.y += 0.01\nend)
    ],
    "en" => [
      %(tower = Three::Scene.new\ntower.add(Three::AmbientLight.new(0xffffff, 0.4))\nsun = Three::DirectionalLight.new(0xffffff, 2.0)\nsun.position.set(2, 4, 3)\ntower.add(sun)\n\n3.times do |i|\n  block = Three::Mesh.new(\n    Three::BoxGeometry.new(1, 1, 1),\n    Three::MeshStandardMaterial.new(color: 0xe8722a)\n  )\n  block.position.y = i - 1.0\n  tower.add(block)\nend\n\nshow_three tower, camera do\n  tower.rotation.y += 0.01\nend)
    ]
  },
  "pptx" => {
    "de" => [%(karte = Pptx::Presentation.new_default
titel = karte.slides.add(karte.slide_layouts["Title Slide"])
titel.shapes.title.text = "Speisekarte"
%w[Vorspeisen Hauptgänge].each do |gang|
  folie = karte.slides.add(karte.slide_layouts["Title and Content"])
  folie.shapes.title.text = gang
  folie.placeholders[1].text_frame.text = "Speck\nEier"
end
karte.save("karte.pptx"))],
    "en" => [%(menu = Pptx::Presentation.new_default
title = menu.slides.add(menu.slide_layouts["Title Slide"])
title.shapes.title.text = "Menu"
%w[Starters Mains].each do |course|
  slide = menu.slides.add(menu.slide_layouts["Title and Content"])
  slide.shapes.title.text = course
  slide.placeholders[1].text_frame.text = "Bacon\nEggs"
end
menu.save("menu.pptx"))]
  },
  "pdf" => {
    "de" => [%(require "prawn"
Prawn::Document.generate("urkunde.pdf") do
  text "Stufe 1"
  start_new_page
  text "Stufe 2"
  start_new_page
  text "Stufe 3"
end), %(install_gem "prawn"
pdf = Prawn::Document.new
3.times do |i|
  pdf.start_new_page unless i.zero?
  pdf.text "Stufe \#{i + 1}"
end
pdf.render_file "urkunde.pdf")],
    "en" => [%(require "prawn"
Prawn::Document.generate("certificate.pdf") do
  text "Level 1"
  start_new_page
  text "Level 2"
  start_new_page
  text "Level 3"
end), %(install_gem "prawn"
pdf = Prawn::Document.new
3.times do |i|
  pdf.start_new_page unless i.zero?
  pdf.text "Level \#{i + 1}"
end
pdf.render_file "certificate.pdf")]
  },
  "jpeg" => {
    "de" => [%(require "pure_jpeg"
karte = PureJPEG::Source::RawSource.new(80, 60) do |x, y|
  y < 30 ? [100, 160, 230] : [60, 160, 60]
end
PureJPEG.encode(karte).write("postkarte.jpg")), %(install_gem "pure_jpeg"
karte = PureJPEG::Source::RawSource.new(80, 60)
80.times do |x|
  60.times { |y| y < 30 ? karte.set(x, y, 100, 160, 230) : karte.set(x, y, 60, 160, 60) }
end
PureJPEG.encode(karte, quality: 60).write("postkarte.jpg"))],
    "en" => [%(require "pure_jpeg"
card = PureJPEG::Source::RawSource.new(80, 60) do |x, y|
  y < 30 ? [100, 160, 230] : [60, 160, 60]
end
PureJPEG.encode(card).write("postcard.jpg")), %(install_gem "pure_jpeg"
card = PureJPEG::Source::RawSource.new(80, 60)
80.times do |x|
  60.times { |y| y < 30 ? card.set(x, y, 100, 160, 230) : card.set(x, y, 60, 160, 60) }
end
PureJPEG.encode(card, quality: 60).write("postcard.jpg"))]
  },
  "scarpe" => {
    "de" => [
      %(show_shoes do\n  stack do\n    title "Gruss-App"\n    @feld = edit_line ""\n    @gruss = para "Wer bist du?"\n    button "Gruess mich" do\n      @gruss.replace("Hallo, \#{@feld.text}!")\n    end\n  end\nend)
    ],
    "en" => [
      %(show_shoes do\n  stack do\n    title "Greeter"\n    @field = edit_line ""\n    @greeting = para "Who are you?"\n    button "Greet me" do\n      @greeting.replace("Hello, \#{@field.text}!")\n    end\n  end\nend)
    ]
  },
  "rubykaigi" => {
    "de" => [%(require "prism"
def eingaben(zeilen)
  fertig = []
  puffer = []
  zeilen.each do |zeile|
    puffer << zeile
    code = puffer.join("\n")
    if Prism.parse(code).success?
      fertig << code
      puffer = []
    end
  end
  fertig
end), %(def eingaben(zeilen)
  ergebnis = []
  code = nil
  zeilen.each do |zeile|
    code = code ? code + "\n" + zeile : zeile
    begin
      RubyVM::InstructionSequence.compile(code)
      ergebnis << code
      code = nil
    rescue SyntaxError
    end
  end
  ergebnis
end)],
    "en" => [%(require "prism"
def inputs(lines)
  done = []
  buffer = []
  lines.each do |line|
    buffer << line
    code = buffer.join("\n")
    if Prism.parse(code).success?
      done << code
      buffer = []
    end
  end
  done
end), %(def inputs(lines)
  result = []
  code = nil
  lines.each do |line|
    code = code ? code + "\n" + line : line
    begin
      RubyVM::InstructionSequence.compile(code)
      result << code
      code = nil
    rescue SyntaxError
    end
  end
  result
end)]
  },
  # one with File.binwrite (a real file), one with File.write (the virtual
  # store) and other waves - the check reads either, and finds the notes in
  # any wave shape
  "musik" => {
    "de" => [
      %(akkord = zusammen(*%w[C4 E4 G4 C5].map { |name| huelle(ton(frequenz(name), 1.0, :sinus, 0.2)) })
File.binwrite("tusch.wav", wav(noten("C4 E4 G4 C5") + akkord))),
      %(akkord = zusammen(*%w[C4 E4 G4 C5].map { |n| ton(frequenz(n), 1.0, :rechteck, 0.15) })
File.write("tusch.wav", wav(noten("C4 E4 G4 C5", welle: :rechteck) + akkord))
show_audio "tusch.wav")
    ],
    "en" => [
      %(chord = mix(*%w[C4 E4 G4 C5].map { |name| envelope(tone(frequency(name), 1.0, :sine, 0.2)) })
File.binwrite("fanfare.wav", wav(notes("C4 E4 G4 C5") + chord))),
      %(chord = mix(*%w[C4 E4 G4 C5].map { |n| tone(frequency(n), 1.0, :saw, 0.15) })
File.write("fanfare.wav", wav(notes("C4 E4 G4 C5", wave: :saw) + chord))
show_audio "fanfare.wav")
    ]
  },
  # Snake without walls: % (the hint's way), and the edges one by one; the
  # check plays a copy of the game headless (games, ChunkyGame#fresh)
  "snake" => {
    "de" => [%(show_game(width: 16, height: 12) do |g|
  fuchs = [[4, 6], [3, 6], [2, 6]]
  kurs = [1, 0]
  futter = [10, 6]
  gefressen = 0
  g.on_key(:left)  { kurs = [-1, 0] unless kurs == [1, 0] }
  g.on_key(:right) { kurs = [1, 0]  unless kurs == [-1, 0] }
  g.on_key(:up)    { kurs = [0, -1] unless kurs == [0, 1] }
  g.on_key(:down)  { kurs = [0, 1]  unless kurs == [0, -1] }
  g.cell(*futter, :bacon)
  fuchs.each { |teil| g.cell(*teil, :body) }
  g.every(0.15) do
    x, y = fuchs.first
    kopf = [(x + kurs[0]) % 16, (y + kurs[1]) % 12]
    if fuchs.include?(kopf)
      g.game_over("Autsch! \#{gefressen} Speck.")
      next
    end
    fuchs.unshift(kopf)
    if kopf == futter
      gefressen += 1
      futter = g.free_cells.sample
    else
      fuchs.pop
    end
    g.clear
    g.cell(*futter, :bacon)
    fuchs.each { |teil| g.cell(*teil, :body) }
    g.cell(*kopf, :chunky)
    g.status("Speck: \#{gefressen}")
  end
end),
             %(show_game(width: 16, height: 12) do |g|
  fuchs = [[4, 6], [3, 6], [2, 6]]
  kurs = [1, 0]
  futter = [10, 6]
  gefressen = 0
  g.on_key(:left)  { kurs = [-1, 0] unless kurs == [1, 0] }
  g.on_key(:right) { kurs = [1, 0]  unless kurs == [-1, 0] }
  g.on_key(:up)    { kurs = [0, -1] unless kurs == [0, 1] }
  g.on_key(:down)  { kurs = [0, 1]  unless kurs == [0, -1] }
  g.cell(*futter, :bacon)
  fuchs.each { |teil| g.cell(*teil, :body) }
  g.every(0.15) do
    x, y = fuchs.first
    kopf = [x + kurs[0], y + kurs[1]]
    kopf[0] = 0 if kopf[0] == g.width
    kopf[0] = g.width - 1 if kopf[0] < 0
    kopf[1] = 0 if kopf[1] == g.height
    kopf[1] = g.height - 1 if kopf[1] < 0
    if fuchs.include?(kopf)
      g.game_over("Autsch! \#{gefressen} Speck.")
      next
    end
    fuchs.unshift(kopf)
    if kopf == futter
      gefressen += 1
      futter = g.free_cells.sample
    else
      fuchs.pop
    end
    g.clear
    g.cell(*futter, :bacon)
    fuchs.each { |teil| g.cell(*teil, :body) }
    g.cell(*kopf, :chunky)
    g.status("Speck: \#{gefressen}")
  end
end)],
    "en" => [%(show_game(width: 16, height: 12) do |g|
  fox = [[4, 6], [3, 6], [2, 6]]
  heading = [1, 0]
  food = [10, 6]
  eaten = 0
  g.on_key(:left)  { heading = [-1, 0] unless heading == [1, 0] }
  g.on_key(:right) { heading = [1, 0]  unless heading == [-1, 0] }
  g.on_key(:up)    { heading = [0, -1] unless heading == [0, 1] }
  g.on_key(:down)  { heading = [0, 1]  unless heading == [0, -1] }
  g.cell(*food, :bacon)
  fox.each { |part| g.cell(*part, :body) }
  g.every(0.15) do
    x, y = fox.first
    head = [(x + heading[0]) % g.width, (y + heading[1]) % g.height]
    if fox.include?(head)
      g.game_over("Ouch! \#{eaten} bacon.")
      next
    end
    fox.unshift(head)
    if head == food
      eaten += 1
      food = g.free_cells.sample
    else
      fox.pop
    end
    g.clear
    g.cell(*food, :bacon)
    fox.each { |part| g.cell(*part, :body) }
    g.cell(*head, :chunky)
    g.status("Bacon: \#{eaten}")
  end
end),
             %(show_game(width: 16, height: 12) do |g|
  fox = [[4, 6], [3, 6], [2, 6]]
  heading = [1, 0]
  food = [10, 6]
  eaten = 0
  g.on_key(:left)  { heading = [-1, 0] unless heading == [1, 0] }
  g.on_key(:right) { heading = [1, 0]  unless heading == [-1, 0] }
  g.on_key(:up)    { heading = [0, -1] unless heading == [0, 1] }
  g.on_key(:down)  { heading = [0, 1]  unless heading == [0, -1] }
  g.cell(*food, :bacon)
  fox.each { |part| g.cell(*part, :body) }
  g.every(0.15) do
    x, y = fox.first
    head = [x + heading[0], y + heading[1]]
    head[0] = 0 if head[0] == 16
    head[0] = 15 if head[0] == -1
    head[1] = 0 if head[1] == 12
    head[1] = 11 if head[1] == -1
    if fox.include?(head)
      g.game_over("Ouch! \#{eaten} bacon.")
      next
    end
    fox.unshift(head)
    if head == food
      eaten += 1
      food = g.free_cells.sample
    else
      fox.pop
    end
    g.clear
    g.cell(*food, :bacon)
    fox.each { |part| g.cell(*part, :body) }
    g.cell(*head, :chunky)
    g.status("Bacon: \#{eaten}")
  end
end)]
  },
  "fluxpinel" => {
    "de" => [
      %(class Robot
  attr_reader :path

  def initialize = @path = []

  def method_missing(name, *args)
    if name.start_with?("move_")
      direction = name.to_s.delete_prefix("move_").to_sym
      self.class.define_method(name) { @path << direction }
      send(name)
    else
      super
    end
  end

  def respond_to_missing?(name, include_all = false) = name.start_with?("move_") || super
end

robot = Robot.new
robot.move_north
robot.move_east
robot.move_north
p robot.path
p Robot.instance_methods(false).sort)
    ],
    "en" => [
      %(class Robot
  attr_reader :path

  def initialize = @path = []

  def method_missing(name, *args)
    if name.start_with?("move_")
      direction = name.to_s.delete_prefix("move_").to_sym
      self.class.define_method(name) { @path << direction }
      send(name)
    else
      super
    end
  end

  def respond_to_missing?(name, include_all = false) = name.start_with?("move_") || super
end

robot = Robot.new
robot.move_north
robot.move_east
robot.move_north
p robot.path
p Robot.instance_methods(false).sort)
    ]
  },
  "spinel" => {
    "de" => [
      %(def collatz(n)
  schritte = 0
  while n != 1
    n = n.even? ? n / 2 : 3 * n + 1
    schritte += 1
  end
  schritte
end

puts collatz(27)),
      %(def collatz(n)
  return 0 if n == 1

  1 + collatz(n.even? ? n / 2 : 3 * n + 1)
end

puts collatz(27))
    ],
    "en" => [
      %(def collatz(n)
  steps = 0
  until n == 1
    n = n.even? ? n / 2 : 3 * n + 1
    steps += 1
  end
  steps
end

puts collatz(27)),
      %(def collatz(n)
  steps = 0
  until n == 1
    n = n.even? ? n / 2 : 3 * n + 1
    steps += 1
  end
  steps
end

puts collatz(20 + 7))
    ]
  },
  "qr-rechnung" => {
    "de" => [%(install_gem "qr-bills"
install_gem "swiss_qr"
install_gem "qr_reader"
require "qr-bills"
require "swiss_qr"

fuchs = QRBills.get_qr_params
fuchs[:bill_type] = QRBills.get_qrbill_without_reference_type
fuchs[:output_params][:format] = "qrcode"
fuchs[:qrcode_format] = "png"
glace = fuchs[:bill_params]
glace[:amount] = 12.30
glace[:reference_type] = "NON"
glace[:creditor][:iban] = "CH58 0079 1123 0008 8901 2"
glace[:creditor][:address].merge!(name: "Glace Fuchs", street_name: "Seeweg", building_number: "3",
                                  postal_code: "8000", town: "Seldwyla", country: "CH")
glace[:debtor][:address].merge!(name: "Kaz Muster", street_name: "Bahnhofstrasse", building_number: "2",
                                postal_code: "8000", town: "Seldwyla", country: "CH")
bild = QRBills.generate(fuchs)[:output]
show_image bild
SwissQr.read(bild))],
    "en" => [%(install_gem "qr-bills"
install_gem "swiss_qr"
install_gem "qr_reader"
require "qr-bills"
require "swiss_qr"

fox = QRBills.get_qr_params
fox[:bill_type] = QRBills.get_qrbill_without_reference_type
fox[:output_params][:format] = "qrcode"
fox[:qrcode_format] = "png"
ice = fox[:bill_params]
ice[:amount] = 12.30
ice[:reference_type] = "NON"
ice[:creditor][:iban] = "CH58 0079 1123 0008 8901 2"
ice[:creditor][:address].merge!(name: "Glace Fuchs", street_name: "Seeweg", building_number: "3",
                                postal_code: "8000", town: "Seldwyla", country: "CH")
ice[:debtor][:address].merge!(name: "Kaz Muster", street_name: "Bahnhofstrasse", building_number: "2",
                              postal_code: "8000", town: "Seldwyla", country: "CH")
png = QRBills.generate(fox)[:output]
show_image png
read = SwissQr.read(StringIO.new(png.to_blob))
puts read.formatted_iban
puts read.amount)]
  },
  # the ruby2d window (ruby2d.rb): the check replays the cell and holds the
  # arrow keys on that copy until Chunky reaches both edges
  # the Pico lessons (test/pico_harness.rb runs them on the simulator)
  "pico-blink" => {
    "de" => [
      <<~'SOL',
      require "gpio"

      blinklicht = GPIO.new(15, GPIO::OUT)
      5.times do
        blinklicht.write(1)
        sleep_ms 200
        blinklicht.write(0)
        sleep_ms 300
      end
      SOL
      <<~'SOL'
      require "gpio"

      blinklicht = GPIO.new(15, GPIO::OUT)
      zaehler = 0
      while zaehler < 5
        blinklicht.write(1)
        sleep_ms 200
        blinklicht.write(0)
        sleep_ms 300
        zaehler += 1
      end
      SOL
    ],
    "en" => [
      <<~'SOL',
      require "gpio"

      signal = GPIO.new(15, GPIO::OUT)
      5.times do
        signal.write(1)
        sleep_ms 200
        signal.write(0)
        sleep_ms 300
      end
      SOL
      <<~'SOL'
      require "gpio"

      signal = GPIO.new(15, GPIO::OUT)
      count = 0
      while count < 5
        signal.write(1)
        sleep_ms 200
        signal.write(0)
        sleep_ms 300
        count += 1
      end
      SOL
    ]
  },
  "pico-sensors" => {
    "de" => [
      <<~'SOL',
      require "gpio"
      require "adc"

      nachtlicht = GPIO.new(15, GPIO::OUT)
      fuehler = ADC.new(26)
      20.times do
        if fuehler.read_voltage < 1.0
          nachtlicht.write(1)
        else
          nachtlicht.write(0)
        end
        sleep_ms 100
      end
      SOL
      <<~'SOL'
      require "gpio"
      require "adc"

      nachtlicht = GPIO.new(15, GPIO::OUT)
      fuehler = ADC.new(26)
      20.times do
        nachtlicht.write(fuehler.read < 1.0 ? 1 : 0)
        sleep_ms 100
      end
      SOL
    ],
    "en" => [
      <<~'SOL',
      require "gpio"
      require "adc"

      night_light = GPIO.new(15, GPIO::OUT)
      sensor = ADC.new(26)
      20.times do
        if sensor.read_voltage < 1.0
          night_light.write(1)
        else
          night_light.write(0)
        end
        sleep_ms 100
      end
      SOL
      <<~'SOL'
      require "gpio"
      require "adc"

      night_light = GPIO.new(15, GPIO::OUT)
      sensor = ADC.new(26)
      20.times do
        night_light.write(sensor.read < 1.0 ? 1 : 0)
        sleep_ms 100
      end
      SOL
    ]
  },
  "pico-robot" => {
    "de" => [
      <<~'SOL',
      require "gpio"
      require "picogo"

      flitzer = PicoGo.new
      ir_links = GPIO.new(3, GPIO::IN)
      ir_rechts = GPIO.new(2, GPIO::IN)
      flitzer.forward(40)
      sleep_ms 10 until ir_links.low? || ir_rechts.low?
      flitzer.stop
      SOL
      <<~'SOL'
      require "gpio"
      require "picogo"

      flitzer = PicoGo.new
      ir_links = GPIO.new(3, GPIO::IN)
      ir_rechts = GPIO.new(2, GPIO::IN)
      flitzer.forward(40)
      while ir_links.read == 1 && ir_rechts.read == 1
        sleep_ms 5
      end
      flitzer.stop
      SOL
    ],
    "en" => [
      <<~'SOL',
      require "gpio"
      require "picogo"

      rover = PicoGo.new
      ir_left = GPIO.new(3, GPIO::IN)
      ir_right = GPIO.new(2, GPIO::IN)
      rover.forward(40)
      sleep_ms 10 until ir_left.low? || ir_right.low?
      rover.stop
      SOL
      <<~'SOL'
      require "gpio"
      require "picogo"

      rover = PicoGo.new
      ir_left = GPIO.new(3, GPIO::IN)
      ir_right = GPIO.new(2, GPIO::IN)
      rover.forward(40)
      while ir_left.read == 1 && ir_right.read == 1
        sleep_ms 5
      end
      rover.stop
      SOL
    ]
  },
  "pico-epaper" => {
    "de" => [
      <<~'SOL',
      require "spi"
      require "epd2in13"

      spi = SPI.new(unit: :RP2040_SPI1, frequency: 4_000_000,
                    sck_pin: 10, copi_pin: 11)
      schild = EPD2in13.new(spi: spi, cs_pin: 9, dc_pin: 8,
                            rst_pin: 12, busy_pin: 13)
      schild.clear
      schild.rect(0, 0, 250, 122)
      schild.text(20, 45, "Chunky Bacon", scale: 3)
      schild.refresh
      SOL
      <<~'SOL'
      require "spi"
      require "epd2in13"

      spi = SPI.new(unit: :RP2040_SPI1, frequency: 4_000_000,
                    sck_pin: 10, copi_pin: 11)
      schild = EPD2in13.new(spi: spi, cs_pin: 9, dc_pin: 8,
                            rst_pin: 12, busy_pin: 13)
      schild.clear
      4.times { |i| schild.rect(i, i, 250 - 2 * i, 122 - 2 * i) }
      schild.text(30, 50, "Fuchs", scale: 2)
      schild.refresh(partial: false)
      SOL
    ],
    "en" => [
      <<~'SOL',
      require "spi"
      require "epd2in13"

      spi = SPI.new(unit: :RP2040_SPI1, frequency: 4_000_000,
                    sck_pin: 10, copi_pin: 11)
      badge = EPD2in13.new(spi: spi, cs_pin: 9, dc_pin: 8,
                           rst_pin: 12, busy_pin: 13)
      badge.clear
      badge.rect(0, 0, 250, 122)
      badge.text(20, 45, "Chunky Bacon", scale: 3)
      badge.refresh
      SOL
      <<~'SOL'
      require "spi"
      require "epd2in13"

      spi = SPI.new(unit: :RP2040_SPI1, frequency: 4_000_000,
                    sck_pin: 10, copi_pin: 11)
      badge = EPD2in13.new(spi: spi, cs_pin: 9, dc_pin: 8,
                           rst_pin: 12, busy_pin: 13)
      badge.clear
      badge.line(0, 0, 249, 0)
      badge.line(0, 121, 249, 121)
      badge.line(0, 0, 0, 121)
      badge.line(249, 0, 249, 121)
      badge.text(80, 40, "Why", scale: 4)
      badge.refresh
      SOL
    ]
  },
  "pico-lcd" => {
    "de" => [
      <<~'SOL',
      require "spi"
      require "gpio"
      require "st7789"

      spi = SPI.new(unit: :RP2040_SPI1, frequency: 10_000_000,
                    sck_pin: 10, copi_pin: 11)
      lcd = ST7789.new(spi: spi)
      lcd.fill(ST7789::BLACK)
      taste_a = GPIO.new(15, GPIO::IN | GPIO::PULL_UP)
      zaehler = 0
      vorher = false
      lcd.text("0", 100, 50, ST7789::YELLOW, scale: 4)
      100.times do
        jetzt = taste_a.low?
        if jetzt && !vorher
          zaehler += 1
          lcd.text(zaehler.to_s, 100, 50, ST7789::YELLOW, scale: 4)
        end
        vorher = jetzt
        sleep_ms 20
      end
      SOL
      <<~'SOL'
      require "spi"
      require "gpio"
      require "st7789"

      spi = SPI.new(unit: :RP2040_SPI1, frequency: 10_000_000,
                    sck_pin: 10, copi_pin: 11)
      lcd = ST7789.new(spi: spi)
      lcd.fill(ST7789::BLACK)
      taste_a = GPIO.new(15, GPIO::IN | GPIO::PULL_UP)
      zaehler = 0
      oben = true
      100.times do
        if taste_a.low? && oben
          zaehler += 1
          lcd.fill(ST7789::BLACK)
          lcd.text("Zahl: #{zaehler}", 20, 50, ST7789::GREEN, scale: 3)
        end
        oben = taste_a.high?
        sleep_ms 20
      end
      SOL
    ],
    "en" => [
      <<~'SOL',
      require "spi"
      require "gpio"
      require "st7789"

      spi = SPI.new(unit: :RP2040_SPI1, frequency: 10_000_000,
                    sck_pin: 10, copi_pin: 11)
      lcd = ST7789.new(spi: spi)
      lcd.fill(ST7789::BLACK)
      key_a = GPIO.new(15, GPIO::IN | GPIO::PULL_UP)
      count = 0
      was = false
      lcd.text("0", 100, 50, ST7789::YELLOW, scale: 4)
      100.times do
        now = key_a.low?
        if now && !was
          count += 1
          lcd.text(count.to_s, 100, 50, ST7789::YELLOW, scale: 4)
        end
        was = now
        sleep_ms 20
      end
      SOL
      <<~'SOL'
      require "spi"
      require "gpio"
      require "st7789"

      spi = SPI.new(unit: :RP2040_SPI1, frequency: 10_000_000,
                    sck_pin: 10, copi_pin: 11)
      lcd = ST7789.new(spi: spi)
      lcd.fill(ST7789::BLACK)
      key_a = GPIO.new(15, GPIO::IN | GPIO::PULL_UP)
      count = 0
      up = true
      100.times do
        if key_a.low? && up
          count += 1
          lcd.fill(ST7789::BLACK)
          lcd.text("Count: #{count}", 20, 50, ST7789::GREEN, scale: 3)
        end
        up = key_a.high?
        sleep_ms 20
      end
      SOL
    ],
  },
  "pico-wifi" => {
    "de" => [
      <<~'SOL',
      require "cyw43"
      require "net/http"
      require "json"
      require "spi"
      require "epd2in13"

      CYW43.init("CH")
      CYW43.enable_sta_mode
      CYW43.connect_timeout("chunkynet", "chunkybacon",
                            CYW43::Auth::WPA2_AES_PSK, 10)
      spi = SPI.new(unit: :RP2040_SPI1, frequency: 4_000_000,
                    sck_pin: 10, copi_pin: 11)
      papier = EPD2in13.new(spi: spi, cs_pin: 9, dc_pin: 8,
                            rst_pin: 12, busy_pin: 13)
      papier.clear
      antwort = Net::HTTP.get("https://rubygems.org", "/api/v1/gems/rake.json")
      version = JSON.parse(antwort)["version"]
      papier.text(10, 50, "rake #{version}", scale: 2)
      papier.refresh
      SOL
      <<~'SOL'
      require "cyw43"
      require "net/http"
      require "json"
      require "spi"
      require "epd2in13"

      CYW43.init("CH")
      CYW43.enable_sta_mode
      CYW43.connect_timeout("chunkynet", "chunkybacon",
                            CYW43::Auth::WPA2_AES_PSK, 10)
      spi = SPI.new(unit: :RP2040_SPI1, frequency: 4_000_000,
                    sck_pin: 10, copi_pin: 11)
      papier = EPD2in13.new(spi: spi, cs_pin: 9, dc_pin: 8,
                            rst_pin: 12, busy_pin: 13)
      papier.clear
      http = Net::HTTP.new("rubygems.org", 443)
      http.use_ssl = true
      antwort = http.get("/api/v1/gems/rake.json")
      http.finish
      gem_info = JSON.parse(antwort.body)
      papier.text(8, 40, "rake " + gem_info["version"], scale: 3)
      papier.refresh
      SOL
    ],
    "en" => [
      <<~'SOL',
      require "cyw43"
      require "net/http"
      require "json"
      require "spi"
      require "epd2in13"

      CYW43.init("CH")
      CYW43.enable_sta_mode
      CYW43.connect_timeout("chunkynet", "chunkybacon",
                            CYW43::Auth::WPA2_AES_PSK, 10)
      spi = SPI.new(unit: :RP2040_SPI1, frequency: 4_000_000,
                    sck_pin: 10, copi_pin: 11)
      paper = EPD2in13.new(spi: spi, cs_pin: 9, dc_pin: 8,
                           rst_pin: 12, busy_pin: 13)
      paper.clear
      body = Net::HTTP.get("https://rubygems.org", "/api/v1/gems/rake.json")
      version = JSON.parse(body)["version"]
      paper.text(10, 50, "rake #{version}", scale: 2)
      paper.refresh
      SOL
      <<~'SOL'
      require "cyw43"
      require "net/http"
      require "json"
      require "spi"
      require "epd2in13"

      CYW43.init("CH")
      CYW43.enable_sta_mode
      CYW43.connect_timeout("chunkynet", "chunkybacon",
                            CYW43::Auth::WPA2_AES_PSK, 10)
      spi = SPI.new(unit: :RP2040_SPI1, frequency: 4_000_000,
                    sck_pin: 10, copi_pin: 11)
      paper = EPD2in13.new(spi: spi, cs_pin: 9, dc_pin: 8,
                           rst_pin: 12, busy_pin: 13)
      paper.clear
      http = Net::HTTP.new("rubygems.org", 443)
      http.use_ssl = true
      res = http.get("/api/v1/gems/rake.json")
      http.finish
      info = JSON.parse(res.body)
      paper.rect(0, 0, 250, 122)
      paper.text(8, 8, "Gem watcher")
      paper.text(8, 40, "#{info["name"]} #{info["version"]}", scale: 3)
      paper.refresh
      SOL
    ]
  },
  "pico-ble" => {
    "de" => [
      <<~'SOL',
      require "ble"
      require "adc"

      verbindung = BLE::UART.new(name: "ChunkyPico")
      chip = ADC.new(:temperature)
      verbindung.start(1500) do
        nachricht = verbindung.gets_nonblock
        if nachricht
          case nachricht.chomp
          when "PING" then verbindung.puts "PONG"
          when "TEMP"
            grad = 27 - (chip.read - 0.706) / 0.001721
            verbindung.puts "#{(grad * 10).to_i / 10.0} °C"
          end
        end
      end
      SOL
      <<~'SOL'
      require "ble"
      require "adc"

      verbindung = BLE::UART.new(name: "ChunkyPico")
      chip = ADC.new(:temperature)
      verbindung.start(1500) do
        nachricht = verbindung.gets_nonblock
        next unless nachricht

        if nachricht.chomp == "PING"
          verbindung.puts "PONG"
        elsif nachricht.chomp == "TEMP"
          verbindung.puts((27 - (chip.read - 0.706) / 0.001721).to_s)
        end
      end
      SOL
    ],
    "en" => [
      <<~'SOL',
      require "ble"
      require "adc"

      link = BLE::UART.new(name: "ChunkyPico")
      chip = ADC.new(:temperature)
      link.start(1500) do
        message = link.gets_nonblock
        if message
          case message.chomp
          when "PING" then link.puts "PONG"
          when "TEMP"
            celsius = 27 - (chip.read - 0.706) / 0.001721
            link.puts "#{(celsius * 10).to_i / 10.0} °C"
          end
        end
      end
      SOL
      <<~'SOL'
      require "ble"
      require "adc"

      link = BLE::UART.new(name: "ChunkyPico")
      chip = ADC.new(:temperature)
      link.start(1500) do
        message = link.gets_nonblock
        next unless message

        if message.chomp == "PING"
          link.puts "PONG"
        elsif message.chomp == "TEMP"
          link.puts((27 - (chip.read - 0.706) / 0.001721).to_s)
        end
      end
      SOL
    ]
  },
  "pico-deploy" => {
    "de" => [
      <<~'SOL',
      def lauf_status(zeilen)
        stand = :waiting
        zeilen.each do |zeile|
          if zeile == "DONE"
            stand = :done
          elsif zeile.start_with?("ERROR ")
            stand = "error: #{zeile[6..-1]}"
          elsif zeile == "RUNNING"
            stand = :running
          end
        end
        stand
      end

      bereit = "READY prremote-runtime/0.4.2 board=picow"
      [lauf_status([bereit, "RUNNING", "hello", "DONE"]),
       lauf_status([bereit, "RUNNING", "ERROR NoMethodError"]),
       lauf_status([bereit, "RUNNING", "tick"]),
       lauf_status([bereit])]
      SOL
      <<~'SOL'
      def lauf_status(zeilen)
        return :done if zeilen.include?("DONE")

        fehler = zeilen.find { |zeile| zeile.start_with?("ERROR") }
        return "error: " + fehler.split(" ", 2)[1] if fehler
        return :running if zeilen.include?("RUNNING")

        :waiting
      end

      bereit = "READY prremote-runtime/0.4.2 board=picow"
      [lauf_status([bereit, "RUNNING", "hello", "DONE"]),
       lauf_status([bereit, "RUNNING", "ERROR NoMethodError"]),
       lauf_status([bereit, "RUNNING", "tick"]),
       lauf_status([bereit])]
      SOL
    ],
    "en" => [
      <<~'SOL',
      def run_status(lines)
        status = :waiting
        lines.each do |line|
          if line == "DONE"
            status = :done
          elsif line.start_with?("ERROR ")
            status = "error: #{line[6..-1]}"
          elsif line == "RUNNING"
            status = :running
          end
        end
        status
      end

      ready = "READY prremote-runtime/0.4.2 board=picow"
      [run_status([ready, "RUNNING", "hello", "DONE"]),
       run_status([ready, "RUNNING", "ERROR NoMethodError"]),
       run_status([ready, "RUNNING", "tick"]),
       run_status([ready])]
      SOL
      <<~'SOL'
      def run_status(lines)
        return :done if lines.include?("DONE")

        error = lines.find { |line| line.start_with?("ERROR") }
        return "error: " + error.split(" ", 2)[1] if error
        return :running if lines.include?("RUNNING")

        :waiting
      end

      ready = "READY prremote-runtime/0.4.2 board=picow"
      [run_status([ready, "RUNNING", "hello", "DONE"]),
       run_status([ready, "RUNNING", "ERROR NoMethodError"]),
       run_status([ready, "RUNNING", "tick"]),
       run_status([ready])]
      SOL
    ]
  },
  # (end of the Pico lessons)
  "ruby2d" => {
    "de" => [%(require "ruby2d"
set title: "Chunky bleibt da", width: 400, height: 300
fuchs = Rectangle.new(x: 170, y: 240, width: 60, height: 40, color: "orange")
on :key_held do |event|
  fuchs.x -= 5 if event.key?(:left)
  fuchs.x += 5 if event.key?(:right)
  fuchs.x = fuchs.x.clamp(0, Window.width - fuchs.width)
end
show),
             %(require "ruby2d"
set title: "Chunky bleibt da", width: 400, height: 300
fuchs = Rectangle.new(x: 170, y: 240, width: 60, height: 40, color: "orange")
on :key_held do |event|
  fuchs.x -= 5 if event.key?(:left) && fuchs.x > 0
  fuchs.x += 5 if event.key?(:right) && fuchs.x + fuchs.width < Window.width
end
show)],
    "en" => [%(require "ruby2d"
set title: "Chunky stays", width: 400, height: 300
fox = Rectangle.new(x: 170, y: 240, width: 60, height: 40, color: "orange")
on :key_held do |event|
  fox.x -= 5 if event.key?(:left)
  fox.x += 5 if event.key?(:right)
  fox.x = fox.x.clamp(0, Window.width - fox.width)
end
show),
             %(require "ruby2d"
set title: "Chunky stays", width: 400, height: 300
fox = Rectangle.new(x: 170, y: 240, width: 60, height: 40, color: "orange")
on :key_held do |event|
  fox.x -= 5 if event.key?(:left)
  fox.x += 5 if event.key?(:right)
end
update do
  fox.x = 0 if fox.x < 0
  fox.x = Window.width - fox.width if fox.x + fox.width > Window.width
end
show)]
  },
  # a case and a Hash with a default
  "rubies" => {
    "de" => [%(def welches_ruby(engine)
  case engine
  when "ruby" then "CRuby"
  when "jruby" then "JRuby"
  when "truffleruby" then "TruffleRuby"
  else engine
  end
end

welches_ruby(RUBY_ENGINE)),
             %(NAMEN = { "ruby" => "CRuby", "jruby" => "JRuby", "truffleruby" => "TruffleRuby", "mruby" => "mruby" }
def welches_ruby(engine) = NAMEN.fetch(engine, engine)
puts welches_ruby(RUBY_ENGINE))],
    "en" => [%(def which_ruby(engine)
  case engine
  when "ruby" then "CRuby"
  when "jruby" then "JRuby"
  when "truffleruby" then "TruffleRuby"
  else engine
  end
end

which_ruby(RUBY_ENGINE)),
             %(NAMES = { "ruby" => "CRuby", "jruby" => "JRuby", "truffleruby" => "TruffleRuby", "mruby" => "mruby" }
def which_ruby(engine) = NAMES.fetch(engine, engine)
puts which_ruby(RUBY_ENGINE))]
  },
  # the JRuby lesson: count, select.size, and by hand with each
  "jruby" => {
    "de" => [%(require "json"

def staerke_beben(beben, staerke)
  beben.count { |q| q["properties"]["mag"].to_f >= staerke }
end

beben = JSON.parse(File.read("data/all_month.geojson"))["features"]
staerke_beben(beben, 5)),
             %(require "json"

def staerke_beben(beben, staerke)
  anzahl = 0
  beben.each do |q|
    mag = q["properties"]["mag"]
    anzahl += 1 if mag && mag >= staerke
  end
  anzahl
end

beben = JSON.parse(File.read("data/all_month.geojson"))["features"]
puts staerke_beben(beben, 5))],
    "en" => [%(require "json"

def strong_quakes(quakes, magnitude)
  quakes.count { |q| q["properties"]["mag"].to_f >= magnitude }
end

quakes = JSON.parse(File.read("data/all_month.geojson"))["features"]
strong_quakes(quakes, 5)),
             %(require "json"

def strong_quakes(quakes, magnitude)
  quakes.select { |q| q.dig("properties", "mag").to_f >= magnitude }.size
end

quakes = JSON.parse(File.read("data/all_month.geojson"))["features"]
puts strong_quakes(quakes, 5))]
  },
  # the TruffleRuby lesson (TRUFFLERUBY_SOLUTIONS)
  "truffleruby" => {
    "de" => TRUFFLERUBY_SOLUTIONS,
    "en" => TRUFFLERUBY_SOLUTIONS
  },
  # the IronRuby lesson: the same code in de and en (IRONRUBY_SOLUTIONS)
  "ironruby" => {
    "de" => IRONRUBY_SOLUTIONS,
    "en" => IRONRUBY_SOLUTIONS
  },
  # the Ruboto lesson: the count in the Bundle (getInt, or a String), or in
  # SharedPreferences, which outlive the activity too
  "ruboto" => {
    "de" => [ruboto_counter("@zahl", "hochzaehlen", "@anzeige", "Zähler",
                            read: "bundle ? bundle.getInt('zahl') : 0",
                            save: "out_state.putInt('zahl', @zahl)"),
             ruboto_counter("@zahl", "hochzaehlen", "@anzeige", "Zähler",
                            read: "bundle&.containsKey('zahl') ? bundle.getString('zahl').to_i : 0",
                            save: "out_state.putString('zahl', @zahl.to_s)"),
             ruboto_counter("@zahl", "hochzaehlen", "@anzeige", "Zähler",
                            read: "getPreferences(0).getInt('zahl', 0)",
                            save: "getPreferences(0).edit.putInt('zahl', @zahl).apply")],
    "en" => [ruboto_counter("@count", "count_up", "@label", "Counter",
                            read: "bundle ? bundle.getInt('count') : 0",
                            save: "out_state.putInt('count', @count)"),
             ruboto_counter("@count", "count_up", "@label", "Counter",
                            read: "bundle&.containsKey('count') ? bundle.getString('count').to_i : 0",
                            save: "out_state.putString('count', @count.to_s)"),
             ruboto_counter("@count", "count_up", "@label", "Counter",
                            read: "getPreferences(0).getInt('count', 0)",
                            save: "getPreferences(0).edit.putInt('count', @count).apply")]
  },
  # PicoRuby has no tally: by hand, with || and with Hash.new(0)
  # lesson `funicular`: funicular(code, binding) runs the app headless (html/funicular_cells.rb)
  "funicular" => {
    "de" => [
      <<~'SOL'.chomp,
        class Ampel < Funicular::Component
          FARBEN = { "rot" => "#e53935", "gelb" => "#fdd835", "grün" => "#43a047" }
          NAECHSTE = { "rot" => "grün", "grün" => "gelb", "gelb" => "rot" }

          def initialize_state
            { licht: "rot" }
          end

          def weiter(event)
            patch(licht: NAECHSTE[state[:licht]])
          end

          def lampe(farbe)
            an = state[:licht] == farbe
            div(style: "width: 46px; height: 46px; margin: 6px; border-radius: 50%; " \
                       "background: #{an ? FARBEN[farbe] : "#444"}")
          end

          def render
            div do
              div(style: "display: inline-block; padding: 4px; background: #222; border-radius: 12px") do
                lampe("rot")
                lampe("gelb")
                lampe("grün")
              end
              p { "Ampel: #{state[:licht]}" }
              button(onclick: :weiter) { "Weiter" }
            end
          end
        end

        Funicular.start(Ampel, container: "app")
      SOL
      <<~'SOL'.chomp,
        class Ampel < Funicular::Component
          FARBEN = { "rot" => "#e53935", "gelb" => "#fdd835", "grün" => "#43a047" }

          def initialize_state
            { licht: "rot" }
          end

          def weiter(event)
            licht = case state[:licht]
                    when "rot" then "grün"
                    when "grün" then "gelb"
                    else "rot"
                    end
            patch(licht: licht)
          end

          def lampe(farbe)
            an = state[:licht] == farbe
            div(style: "width: 46px; height: 46px; margin: 6px; border-radius: 50%; " \
                       "background: #{an ? FARBEN[farbe] : "#444"}")
          end

          def render
            div do
              div(style: "display: inline-block; padding: 4px; background: #222; border-radius: 12px") do
                lampe("rot")
                lampe("gelb")
                lampe("grün")
              end
              p { "Ampel: #{state[:licht]}" }
              button(onclick: :weiter) { "Weiter" }
            end
          end
        end

        Funicular.start(Ampel, container: "app")
      SOL
    ],
    "en" => [
      <<~'SOL'.chomp,
        class TrafficLight < Funicular::Component
          COLORS = { "red" => "#e53935", "yellow" => "#fdd835", "green" => "#43a047" }
          NEXT = { "red" => "green", "green" => "yellow", "yellow" => "red" }

          def initialize_state
            { light: "red" }
          end

          def next_light(event)
            patch(light: NEXT[state[:light]])
          end

          def lamp(color)
            lit = state[:light] == color
            div(style: "width: 46px; height: 46px; margin: 6px; border-radius: 50%; " \
                       "background: #{lit ? COLORS[color] : "#444"}")
          end

          def render
            div do
              div(style: "display: inline-block; padding: 4px; background: #222; border-radius: 12px") do
                lamp("red")
                lamp("yellow")
                lamp("green")
              end
              p { "Light: #{state[:light]}" }
              button(onclick: :next_light) { "Next" }
            end
          end
        end

        Funicular.start(TrafficLight, container: "app")
      SOL
      <<~'SOL'.chomp,
        class TrafficLight < Funicular::Component
          COLORS = { "red" => "#e53935", "yellow" => "#fdd835", "green" => "#43a047" }

          def initialize_state
            { light: "red" }
          end

          def next_light(event)
            light = case state[:light]
                    when "red" then "green"
                    when "green" then "yellow"
                    else "red"
                    end
            patch(light: light)
          end

          def lamp(color)
            lit = state[:light] == color
            div(style: "width: 46px; height: 46px; margin: 6px; border-radius: 50%; " \
                       "background: #{lit ? COLORS[color] : "#444"}")
          end

          def render
            div do
              div(style: "display: inline-block; padding: 4px; background: #222; border-radius: 12px") do
                lamp("red")
                lamp("yellow")
                lamp("green")
              end
              p { "Light: #{state[:light]}" }
              button(onclick: :next_light) { "Next" }
            end
          end
        end

        Funicular.start(TrafficLight, container: "app")
      SOL
    ],
  },
  # the expert lessons (mikro-*): html/microscope.rb
  "mikro-parser" => {
    "de" => [
      <<~'SOL'.chomp,
        require "prism"

        class AufrufZaehler < Prism::Visitor
          attr_reader :aufrufe

          def initialize
            @aufrufe = 0
          end

          def visit_call_node(node)
            @aufrufe += 1
            super
          end
        end

        def aufrufe_zaehlen(code)
          zaehler = AufrufZaehler.new
          Prism.parse(code).value.accept(zaehler)
          zaehler.aufrufe
        end

        aufrufe_zaehlen("puts [1, 2].map { |x| x * 2 }.sum")
      SOL
    ],
    "en" => [
      <<~'SOL'.chomp,
        require "prism"

        class CallCounter < Prism::Visitor
          attr_reader :calls

          def initialize
            @calls = 0
          end

          def visit_call_node(node)
            @calls += 1
            super
          end
        end

        def count_calls(code)
          counter = CallCounter.new
          Prism.parse(code).value.accept(counter)
          counter.calls
        end

        count_calls("puts [1, 2].map { |x| x * 2 }.sum")
      SOL
    ],
  },
  "mikro-yarv" => {
    "de" => [
      <<~'SOL'.chomp,
        def instruktionen(code)
          rumpf = RubyVM::InstructionSequence.compile(code).to_a.last
          rumpf.select { |teil| teil.is_a?(Array) }.map(&:first)
        end

        instruktionen("a = 1 + 2")
      SOL
      <<~'SOL'.chomp,
        def instruktionen(code)
          rumpf = RubyVM::InstructionSequence.compile(code).to_a.last
          rumpf.grep(Array).map(&:first)
        end

        instruktionen("a = 1 + 2")
      SOL
    ],
    "en" => [
      <<~'SOL'.chomp,
        def insn_names(code)
          body = RubyVM::InstructionSequence.compile(code).to_a.last
          body.select { |item| item.is_a?(Array) }.map(&:first)
        end

        insn_names("a = 1 + 2")
      SOL
      <<~'SOL'.chomp,
        def insn_names(code)
          body = RubyVM::InstructionSequence.compile(code).to_a.last
          body.grep(Array).map(&:first)
        end

        insn_names("a = 1 + 2")
      SOL
    ],
  },
  "mikro-stack" => {
    "de" => [
      <<~'SOL'.chomp,
        def ausfuehren(programm)
          stack = []
          programm.each do |name, operand|
            case name
            when :putobject then stack.push(operand)
            when :opt_plus
              b = stack.pop
              a = stack.pop
              stack.push(a + b)
            when :opt_mult
              b = stack.pop
              a = stack.pop
              stack.push(a * b)
            when :leave then return stack.pop
            end
          end
        end

        ausfuehren([[:putobject, 2], [:putobject, 3], [:opt_mult], [:putobject, 4], [:opt_plus], [:leave]])
      SOL
    ],
    "en" => [
      <<~'SOL'.chomp,
        def run(program)
          stack = []
          program.each do |name, operand|
            case name
            when :putobject then stack.push(operand)
            when :opt_plus
              b = stack.pop
              a = stack.pop
              stack.push(a + b)
            when :opt_mult
              b = stack.pop
              a = stack.pop
              stack.push(a * b)
            when :leave then return stack.pop
            end
          end
        end

        run([[:putobject, 2], [:putobject, 3], [:opt_mult], [:putobject, 4], [:opt_plus], [:leave]])
      SOL
    ],
  },
  "mikro-closures" => {
    "de" => [
      <<~'SOL'.chomp,
        def geheimnis_von(pr)
          pr.binding.local_variable_get(:geheimnis)
        end

        verschlossen = ->(geheimnis) { -> { raise "nicht aufrufen!" } }.("Speck")
        geheimnis_von(verschlossen)
      SOL
    ],
    "en" => [
      <<~'SOL'.chomp,
        def secret_of(pr)
          pr.binding.local_variable_get(:secret)
        end

        locked = ->(secret) { -> { raise "don't call me!" } }.("bacon")
        secret_of(locked)
      SOL
    ],
  },
  "mikro-values" => {
    "de" => [
      <<~'SOL'.chomp,
        require "json"
        require "objspace"

        def eingebettet?(string)
          JSON.parse(ObjectSpace.dump(string))["embedded"] == true
        end

        def laengster_eingebetteter
          n = 0
          n += 1 while eingebettet?("a" * (n + 1))
          n
        end

        laengster_eingebetteter
      SOL
    ],
    "en" => [
      <<~'SOL'.chomp,
        require "json"
        require "objspace"

        def embedded?(string)
          JSON.parse(ObjectSpace.dump(string))["embedded"] == true
        end

        def longest_embedded
          n = 0
          n += 1 while embedded?("a" * (n + 1))
          n
        end

        longest_embedded
      SOL
    ],
  },
  "mikro-shapes" => {
    "de" => [
      <<~'SOL'.chomp,
        class ShapeKnoten
          attr_reader :id, :eltern, :ivar, :index, :kanten

          def initialize(id, eltern, ivar)
            @id = id
            @eltern = eltern
            @ivar = ivar
            @index = eltern ? eltern.index + 1 : -1
            @kanten = {}
          end
        end

        class ShapeBaum
          attr_reader :wurzel

          def initialize
            @wurzel = ShapeKnoten.new(0, nil, nil)
            @naechste_id = 1
          end

          def shape_fuer(ivars)
            ivars.reduce(wurzel) { |shape, ivar| uebergang(shape, ivar) }
          end

          def uebergang(shape, ivar)
            return shape.kanten[ivar] if shape.kanten.key?(ivar)

            knoten = ShapeKnoten.new(@naechste_id, shape, ivar)
            @naechste_id += 1
            shape.kanten[ivar] = knoten
          end

          def index_von(shape, ivar)
            shape = shape.eltern until shape.nil? || shape.ivar == ivar
            shape&.index
          end
        end

        baum = ShapeBaum.new
        xy = baum.shape_fuer([:@x, :@y])
        [xy.equal?(baum.shape_fuer([:@x, :@y])), baum.index_von(xy, :@y)]
      SOL
    ],
    "en" => [
      <<~'SOL'.chomp,
        class ShapeNode
          attr_reader :id, :parent, :ivar, :index, :edges

          def initialize(id, parent, ivar)
            @id = id
            @parent = parent
            @ivar = ivar
            @index = parent ? parent.index + 1 : -1
            @edges = {}
          end
        end

        class ShapeTree
          attr_reader :root

          def initialize
            @root = ShapeNode.new(0, nil, nil)
            @next_id = 1
          end

          def shape_for(ivars)
            ivars.reduce(root) { |shape, ivar| transition(shape, ivar) }
          end

          def transition(shape, ivar)
            return shape.edges[ivar] if shape.edges.key?(ivar)

            node = ShapeNode.new(@next_id, shape, ivar)
            @next_id += 1
            shape.edges[ivar] = node
          end

          def index_of(shape, ivar)
            shape = shape.parent until shape.nil? || shape.ivar == ivar
            shape&.index
          end
        end

        tree = ShapeTree.new
        xy = tree.shape_for([:@x, :@y])
        [xy.equal?(tree.shape_for([:@x, :@y])), tree.index_of(xy, :@y)]
      SOL
    ],
  },
  "mikro-lookup" => {
    "de" => [
      <<~'SOL'.chomp,
        def besitzer_finden(obj, name)
          obj.singleton_class.ancestors.each do |mod|
            return mod if mod.method_defined?(name, false) || mod.private_method_defined?(name, false)
          end
          nil
        end

        besitzer_finden(jung, :gruss)
      SOL
      <<~'SOL'.chomp,
        def besitzer_finden(obj, name)
          obj.singleton_class.ancestors.find do |mod|
            mod.method_defined?(name, false) || mod.private_method_defined?(name, false)
          end
        end

        besitzer_finden(jung, :gruss)
      SOL
    ],
    "en" => [
      <<~'SOL'.chomp,
        def find_owner(obj, name)
          obj.singleton_class.ancestors.each do |mod|
            return mod if mod.method_defined?(name, false) || mod.private_method_defined?(name, false)
          end
          nil
        end

        find_owner(kit, :greet)
      SOL
      <<~'SOL'.chomp,
        def find_owner(obj, name)
          obj.singleton_class.ancestors.find do |mod|
            mod.method_defined?(name, false) || mod.private_method_defined?(name, false)
          end
        end

        find_owner(kit, :greet)
      SOL
    ],
  },
  "mikro-yjit" => {
    "de" => [
      <<~'SOL'.chomp,
        def wandern(n)
          a = 0
          b = 0
          c = 0
          while n > 0
            c = b
            b = a
            a = a + 0.5
            n -= 1
          end
          c
        end

        class GedeckelterYjit < MiniYjit
          def version_fuer(pc, kontext)
            max_versions = 4
            versionen = @versionen[pc]
            return versionen[kontext] if versionen[kontext]
            kontext = {} if versionen.size + 1 >= max_versions
            versionen[kontext] ||= kompiliere(pc, kontext)
          end
        end

        jit = GedeckelterYjit.new(method(:wandern))
        p jit.call(6)
        puts jit.protokoll
      SOL
    ],
    "en" => [
      <<~'SOL'.chomp,
        def drift(n)
          a = 0
          b = 0
          c = 0
          while n > 0
            c = b
            b = a
            a = a + 0.5
            n -= 1
          end
          c
        end

        class CappedYjit < TinyYjit
          def version_for(pc, ctx)
            max_versions = 4
            versions = @versions[pc]
            return versions[ctx] if versions[ctx]
            ctx = {} if versions.size + 1 >= max_versions
            versions[ctx] ||= compile(pc, ctx)
          end
        end

        jit = CappedYjit.new(method(:drift))
        p jit.call(6)
        puts jit.log
      SOL
    ],
  },
  "mikro-zjit" => {
    "de" => [
      <<~'SOL'.chomp,
        def spezialisiere(hir, profil)
          bekannt = {}
          hir.flat_map do |ziel, op, *args|
            links, name, rechts = args
            if op == :Param && profil[links] == [Integer]
              bekannt[ziel] = :vermutet
            elsif op == :Const && links.is_a?(Integer)
              bekannt[ziel] = :sicher
            elsif op == :SendWithoutBlock && fixnum_op(name) && bekannt[links] && bekannt[rechts]
              waechter = [links, rechts].uniq.select { |v| bekannt[v] == :vermutet }
              bekannt[ziel] = :sicher
              next waechter.map { |v| [nil, :GuardType, v, :Fixnum] } + [[ziel, fixnum_op(name), links, rechts]]
            end
            [[ziel, op, *args]]
          end
        end

        zeige_hir spezialisiere(zu_hir(method(:flaeche)), { breite: [Integer], hoehe: [Integer] })
      SOL
    ],
    "en" => [
      <<~'SOL'.chomp,
        def specialize(hir, profile)
          known = {}
          hir.flat_map do |dst, op, *args|
            left, name, right = args
            if op == :Param && profile[left] == [Integer]
              known[dst] = :param
            elsif op == :Const && left.is_a?(Integer)
              known[dst] = :sure
            elsif op == :SendWithoutBlock && fixnum_op(name) && known[left] && known[right]
              guards = [left, right].uniq.select { |v| known[v] == :param }
              known[dst] = :sure
              next guards.map { |v| [nil, :GuardType, v, :Fixnum] } + [[dst, fixnum_op(name), left, right]]
            end
            [[dst, op, *args]]
          end
        end

        show_hir specialize(to_hir(method(:area)), { w: [Integer], h: [Integer] })
      SOL
    ],
  },
  "mikro-gc" => {
    "de" => [
      <<~'SOL'.chomp,
        require "objspace"

        def erreichbar?(wurzel, ziel)
          markiert = []
          grau = [wurzel]
          until grau.empty?
            obj = grau.shift
            return true if obj.equal?(ziel)
            next if obj.is_a?(Module) || markiert.any? { |m| m.equal?(obj) }

            markiert << obj
            grau.concat(Array(ObjectSpace.reachable_objects_from(obj)))
          end
          false
        end

        kiste = ["Chunky", ["Speck"]]
        kiste << kiste
        erreichbar?(kiste, kiste[1][0])
      SOL
    ],
    "en" => [
      <<~'SOL'.chomp,
        require "objspace"

        def reachable?(root, target)
          marked = []
          grey = [root]
          until grey.empty?
            obj = grey.shift
            return true if obj.equal?(target)
            next if obj.is_a?(Module) || marked.any? { |m| m.equal?(obj) }

            marked << obj
            grey.concat(Array(ObjectSpace.reachable_objects_from(obj)))
          end
          false
        end

        box = ["Chunky", ["bacon"]]
        box << box
        reachable?(box, box[1][0])
      SOL
    ],
  },
  "picoruby" => {
    "de" => [%(def woerter_zaehlen(woerter)
  anzahl = {}
  woerter.each { |wort| anzahl[wort] = (anzahl[wort] || 0) + 1 }
  anzahl
end

woerter_zaehlen(%w[chunky bacon chunky fuchs chunky])),
             %(def woerter_zaehlen(woerter)
  anzahl = Hash.new(0)
  woerter.each { |wort| anzahl[wort] += 1 }
  anzahl
end

woerter_zaehlen(%w[chunky bacon chunky fuchs chunky]))],
    "en" => [%(def count_words(words)
  counts = {}
  words.each { |word| counts[word] = (counts[word] || 0) + 1 }
  counts
end

count_words(%w[chunky bacon chunky fox chunky])),
             %(def count_words(words)
  counts = Hash.new(0)
  words.each { |word| counts[word] += 1 }
  counts
end

count_words(%w[chunky bacon chunky fox chunky]))]
  },
  "tl-collections" => {
    "de" => [%(eintraege = [{ projekt: "ProjectX", stunden: 3.5 }, { projekt: "Intern", stunden: 2.0 }, { projekt: "ProjectX", stunden: 3.0 }]
stunden = eintraege.group_by { |e| e[:projekt] }.transform_values { |l| l.sum { |e| e[:stunden] } })],
    "en" => [%(entries = [{ project: "ProjectX", hours: 3.5 }, { project: "Intern", hours: 2.0 }, { project: "ProjectX", hours: 3.0 }]
hours = entries.group_by { |e| e[:project] }.transform_values { |l| l.sum { |e| e[:hours] } })]
  },
  "tl-parsing" => {
    "de" => [%(def parse_zeile(zeile)
  muster = /(?<datum>\\d{4}-\\d{2}-\\d{2}) (?<von>\\d{2}:\\d{2})-(?<bis>\\d{2}:\\d{2}) (?<projekt>\\S+)/
  treffer = zeile.match(muster)
  return nil unless treffer
  { projekt: treffer[:projekt], von: treffer[:von], bis: treffer[:bis] }
end)],
    "en" => [%(def parse_line(line)
  pattern = /(?<date>\\d{4}-\\d{2}-\\d{2}) (?<from>\\d{2}:\\d{2})-(?<to>\\d{2}:\\d{2}) (?<project>\\S+)/
  hit = line.match(pattern)
  return nil unless hit
  { project: hit[:project], from: hit[:from], to: hit[:to] }
end)]
  },
  "tl-methods" => {
    "de" => [%(def als_stunden(uhrzeit)
  h, m = uhrzeit.split(":").map(&:to_i)
  h + m / 60.0
end

def add_entry(projekt:, von:, bis:, notiz: nil)
  { projekt: projekt, von: von, bis: bis, notiz: notiz, stunden: als_stunden(bis) - als_stunden(von) }
end)],
    "en" => [%(def as_hours(time)
  h, m = time.split(":").map(&:to_i)
  h + m / 60.0
end

def add_entry(project:, from:, to:, note: nil)
  { project: project, from: from, to: to, note: note, hours: as_hours(to) - as_hours(from) }
end)]
  },
  "tl-classes" => {
    "de" => [%(class Timesheet
  def initialize
    @eintraege = []
  end

  def add(entry)
    @eintraege << entry
    self
  end

  def total_for(projekt)
    @eintraege.select { |e| e.projekt == projekt }.sum(&:stunden)
  end
end)],
    "en" => [%(class Timesheet
  def initialize
    @entries = []
  end

  def add(entry)
    @entries << entry
    self
  end

  def total_for(project)
    @entries.select { |e| e.project == project }.sum(&:hours)
  end
end)]
  },
  "tl-time" => {
    "de" => [%(require "time"

def dauer_in_stunden(datum, von, bis)
  anfang = Time.strptime("\#{datum} \#{von}", "%Y-%m-%d %H:%M")
  ende = Time.strptime("\#{datum} \#{bis}", "%Y-%m-%d %H:%M")
  ende += 24 * 3600 if ende < anfang
  (ende - anfang) / 3600
end

dauer_in_stunden("2026-09-15", "22:00", "01:30"))],
    "en" => [%(require "time"

def duration_in_hours(date, from, to)
  begins = Time.strptime("\#{date} \#{from}", "%Y-%m-%d %H:%M")
  ends = Time.strptime("\#{date} \#{to}", "%Y-%m-%d %H:%M")
  ends += 24 * 3600 if ends < begins
  (ends - begins) / 3600
end

duration_in_hours("2026-09-15", "22:00", "01:30"))]
  },
  "tl-objects" => {
    "de" => [%(class Stundenblatt
  def initialize
    @eintraege = []
  end

  def add(projekt, stunden)
    @eintraege << { projekt: projekt, stunden: stunden }
    self
  end

  def eintraege
    @eintraege.dup.freeze
  end
end

blatt = Stundenblatt.new.add("ProjectX", 3.5)
blatt.eintraege.frozen?), %(class Stundenblatt
  def initialize
    @eintraege = []
  end

  def add(projekt, stunden)
    @eintraege << { projekt: projekt, stunden: stunden }
    self
  end

  def eintraege
    @eintraege.map(&:dup).freeze
  end
end)],
    "en" => [%(class Logbook
  def initialize
    @entries = []
  end

  def add(project, hours)
    @entries << { project: project, hours: hours }
    self
  end

  def entries
    @entries.dup.freeze
  end
end

log = Logbook.new.add("ProjectX", 3.5)
log.entries.frozen?), %(class Logbook
  def initialize
    @entries = []
  end

  def add(project, hours)
    @entries << { project: project, hours: hours }
    self
  end

  def entries
    @entries.map(&:dup).freeze
  end
end)]
  },
  "tl-minitest" => {
    "de" => [%(class Eintrag
  attr_reader :projekt, :stunden
  def initialize(projekt, stunden)
    @projekt = projekt
    @stunden = stunden
  end
  def gueltig?
    stunden > 0 && !projekt.to_s.empty?
  end
end

class TestEintrag < Minitest::Test
  def test_gueltig
    assert Eintrag.new("X", 2.0).gueltig?
  end

  def test_negative_stunden
    refute Eintrag.new("X", -1).gueltig?
  end
end

run_tests)],
    "en" => [%(class Entry
  attr_reader :project, :hours
  def initialize(project, hours)
    @project = project
    @hours = hours
  end
  def valid?
    hours > 0 && !project.to_s.empty?
  end
end

class TestEntry < Minitest::Test
  def test_valid
    assert Entry.new("X", 2.0).valid?
  end

  def test_negative_hours
    refute Entry.new("X", -1).valid?
  end
end

run_tests)]
  },
  "tl-rspec" => {
    "de" => [%(class Tagesrapport
  def initialize
    @stunden = Hash.new(0)
  end

  def erfasse(projekt, stunden)
    raise ArgumentError, "nicht positiv" unless stunden.positive?

    @stunden[projekt] += stunden
    self
  end

  def total
    @stunden.values.sum
  end

  def projekte
    @stunden.keys
  end

  def leer?
    @stunden.empty?
  end
end

RSpec.describe Tagesrapport do
  let(:rapport) { Tagesrapport.new }

  it "beginnt leer" do
    expect(rapport).to be_leer
  end

  it "zählt die Stunden zusammen" do
    rapport.erfasse("Website", 2.5).erfasse("Shop", 1.5)
    expect(rapport.total).to eq(4.0)
    expect(rapport.projekte).to include("Shop")
  end

  it "lehnt null Stunden ab" do
    expect { rapport.erfasse("Website", 0) }.to raise_error(ArgumentError)
  end
end

run_specs)],
    "en" => [%(class DayLog
  def initialize
    @hours = Hash.new(0)
  end

  def add(project, hours)
    raise ArgumentError, "not positive" unless hours.positive?

    @hours[project] += hours
    self
  end

  def total
    @hours.values.sum
  end

  def projects
    @hours.keys
  end

  def empty?
    @hours.empty?
  end
end

RSpec.describe DayLog do
  let(:log) { DayLog.new }

  it "starts empty" do
    expect(log).to be_empty
  end

  it "adds up the hours" do
    log.add("Website", 2.5).add("Shop", 1.5)
    expect(log.total).to eq(4.0)
    expect(log.projects).to include("Shop")
  end

  it "refuses zero hours" do
    expect { log.add("Website", 0) }.to raise_error(ArgumentError)
  end
end

run_specs)]
  },
  "tl-mixins" => {
    "de" => [%(class Timesheet
  include Enumerable

  def initialize(eintraege)
    @eintraege = eintraege
  end

  def each(&block)
    @eintraege.each(&block)
  end
end

ts = Timesheet.new([{ projekt: "A", stunden: 2.0 }, { projekt: "B", stunden: 1.0 }])
ts.sum { |e| e[:stunden] })],
    "en" => [%(class Timesheet
  include Enumerable

  def initialize(entries)
    @entries = entries
  end

  def each(&block)
    @entries.each(&block)
  end
end

ts = Timesheet.new([{ project: "A", hours: 2.0 }, { project: "B", hours: 1.0 }])
ts.sum { |e| e[:hours] })]
  },
  "tl-blocks" => {
    "de" => [%(def each_projekt(eintraege)
  eintraege.group_by { |e| e[:projekt] }.each { |projekt, liste| yield(projekt, liste) }
end)],
    "en" => [%(def each_project(entries)
  entries.group_by { |e| e[:project] }.each { |project, list| yield(project, list) }
end)]
  },
  "tl-errors" => {
    "de" => [%(class TimelogError < StandardError; end

def sync_mit_retry(dienst, max:)
  versuche = 0
  begin
    versuche += 1
    dienst.call
  rescue TimelogError
    retry if versuche < max
    raise
  end
end)],
    "en" => [%(class TimelogError < StandardError; end

def sync_with_retry(service, max:)
  attempts = 0
  begin
    attempts += 1
    service.call
  rescue TimelogError
    retry if attempts < max
    raise
  end
end)]
  },
  "tl-formats" => {
    "de" => [%(require "csv"

def nach_csv(eintraege)
  CSV.generate do |csv|
    csv << ["projekt", "stunden"]
    eintraege.each { |e| csv << [e[:projekt], e[:stunden]] }
  end
end

def aus_csv(text)
  CSV.parse(text, headers: true).map { |z| { projekt: z["projekt"], stunden: z["stunden"].to_f } }
end

daten = [{ projekt: "A", stunden: 1.5 }, { projekt: "B", stunden: 2.0 }]
File.write("eintraege.csv", nach_csv(daten))
aus_csv(File.read("eintraege.csv")))],
    "en" => [%(require "csv"

def to_csv(entries)
  CSV.generate do |csv|
    csv << ["project", "hours"]
    entries.each { |e| csv << [e[:project], e[:hours]] }
  end
end

def from_csv(text)
  CSV.parse(text, headers: true).map { |r| { project: r["project"], hours: r["hours"].to_f } }
end

data = [{ project: "A", hours: 1.5 }, { project: "B", hours: 2.0 }]
File.write("entries.csv", to_csv(data))
from_csv(File.read("entries.csv")))]
  },
  "tl-cli" => {
    "de" => [%(require "optparse"

def parse_argv(argv)
  optionen = { woche: false, format: "text" }
  parser = OptionParser.new do |p|
    p.on("--week") { optionen[:woche] = true }
    p.on("--format FORMAT") { |f| optionen[:format] = f }
  end
  rest = parser.parse(argv)
  { befehl: rest.first, woche: optionen[:woche], format: optionen[:format] }
end)],
    "en" => [%(require "optparse"

def parse_argv(argv)
  options = { week: false, format: "text" }
  parser = OptionParser.new do |p|
    p.on("--week") { options[:week] = true }
    p.on("--format FORMAT") { |f| options[:format] = f }
  end
  rest = parser.parse(argv)
  { command: rest.first, week: options[:week], format: options[:format] }
end)]
  },
  "tl-pattern" => {
    "de" => [%(def dispatch(befehl)
  case befehl
  in ["add", projekt, stunden]
    "Eintrag: \#{projekt} (\#{stunden}h)"
  in ["report"]
    "Bericht"
  in ["export", format]
    "Export als \#{format}"
  else
    "Unbekanntes Kommando"
  end
end)],
    "en" => [%(def dispatch(command)
  case command
  in ["add", project, hours]
    "Entry: \#{project} (\#{hours}h)"
  in ["report"]
    "Report"
  in ["export", format]
    "Export as \#{format}"
  else
    "Unknown command"
  end
end)]
  },
  "tl-meta" => {
    "de" => [%(class Modell
  def self.validates_presence_of(*felder)
    define_method(:valid?) do
      felder.all? { |f| wert = send(f); !wert.nil? && wert != "" }
    end
  end
end

class Buchung < Modell
  attr_accessor :projekt, :stunden
  validates_presence_of :projekt
end)],
    "en" => [%(class BaseModel
  def self.validates_presence_of(*fields)
    define_method(:valid?) do
      fields.all? { |f| value = send(f); !value.nil? && value != "" }
    end
  end
end

class Booking < BaseModel
  attr_accessor :project, :hours
  validates_presence_of :project
end)]
  },
  "tl-refinements" => {
    "de" => [%(module Zeiteinheiten
  refine Numeric do
    def stunden = (self * 60).round
    def minuten = self
  end
end

using Zeiteinheiten

class Einsatz
  attr_reader :aufgabe

  def initialize(aufgabe, dauer)
    @aufgabe = aufgabe
    @dauer = dauer
  end

  def laenger_als?(anderer)
    dauer > anderer.dauer
  end

  protected

  attr_reader :dauer
end

review = Einsatz.new("Code-Review", 1.5.stunden)
standup = Einsatz.new("Standup", 20.minuten)
[review.laenger_als?(standup), Integer.method_defined?(:stunden)])],
    "en" => [%(module TimeUnits
  refine Numeric do
    def hrs = (self * 60).round
    def mins = self
  end
end

using TimeUnits

class Stint
  attr_reader :task

  def initialize(task, minutes)
    @task = task
    @minutes = minutes
  end

  def longer_than?(other)
    minutes > other.minutes
  end

  protected

  attr_reader :minutes
end

review = Stint.new("Code review", 1.5.hrs)
standup = Stint.new("Standup", 20.mins)
[review.longer_than?(standup), Integer.method_defined?(:hrs)])]
  },
  "tl-dsl" => {
    "de" => [%(module Timelog
  class Konfiguration
    attr_reader :projekte, :raster

    def initialize
      @projekte = {}
      @raster = 60
    end

    def projekt(name, satz:)
      @projekte[name] = satz
    end

    def runde_auf(minuten)
      @raster = minuten
    end
  end

  def self.configure(&block)
    @config = Konfiguration.new
    @config.instance_eval(&block)
    @config
  end

  def self.config
    @config
  end
end)],
    "en" => [%(module Timelog
  class Configuration
    attr_reader :projects, :grid

    def initialize
      @projects = {}
      @grid = 60
    end

    def project(name, rate:)
      @projects[name] = rate
    end

    def round_to(minutes)
      @grid = minutes
    end
  end

  def self.configure(&block)
    @config = Configuration.new
    @config.instance_eval(&block)
    @config
  end

  def self.config
    @config
  end
end)]
  },
  "tl-quality" => {
    "de" => [%(def runde(minuten, raster)
  (minuten.to_f / raster).round * raster
end)],
    "en" => [%(def round_to(minutes, grid)
  (minutes.to_f / grid).round * grid
end)]
  },
  "tl-rbs" => {
    "de" => [%(def passt?(wert, typ)
  teile = typ.split("|").map(&:strip)
  return teile.any? { |teil| passt?(wert, teil) } if teile.size > 1
  return wert.nil? || passt?(wert, typ.chomp("?")) if typ.end_with?("?")

  case typ
  when "untyped" then true
  when "bool" then wert == true || wert == false
  when "nil" then wert.nil?
  else Object.const_get(typ) === wert
  end
end)],
    "en" => [%(def conforms?(value, type)
  parts = type.split("|").map(&:strip)
  return parts.any? { |part| conforms?(value, part) } if parts.size > 1
  return value.nil? || conforms?(value, type.chomp("?")) if type.end_with?("?")

  case type
  when "untyped" then true
  when "bool" then value == true || value == false
  when "nil" then value.nil?
  else Object.const_get(type) === value
  end
end)]
  },
  "tl-performance" => {
    "de" => [%(eintraege = 500.times.map { |i| { projekt: "P\#{i % 5}", stunden: 1.0 } }

def langsamer_bericht(eintraege)
  eintraege.map { |e| e[:projekt] }.uniq.to_h do |p|
    [p, eintraege.select { |e| e[:projekt] == p }.sum { |e| e[:stunden] }]
  end
end

def schneller_bericht(eintraege)
  eintraege.group_by { |e| e[:projekt] }.transform_values { |l| l.sum { |e| e[:stunden] } }
end)],
    "en" => [%(entries = 500.times.map { |i| { project: "P\#{i % 5}", hours: 1.0 } }

def slow_report(entries)
  entries.map { |e| e[:project] }.uniq.to_h do |p|
    [p, entries.select { |e| e[:project] == p }.sum { |e| e[:hours] }]
  end
end

def fast_report(entries)
  entries.group_by { |e| e[:project] }.transform_values { |l| l.sum { |e| e[:hours] } }
end)]
  },
  "tl-threads" => {
    "de" => [%(class Stundenbuch
  attr_reader :summe

  def initialize
    @summe = 0
    @schloss = Mutex.new
  end

  def buchen(stunden)
    @schloss.synchronize do
      vorher = @summe
      sleep 0.01
      @summe = vorher + stunden
    end
  end
end

buch = Stundenbuch.new
4.times.map { Thread.new { 5.times { buch.buchen(2) } } }.each(&:join)
buch.summe), %(class Stundenbuch
  attr_reader :summe

  def initialize
    @summe = 0
    @schloss = Thread::Mutex.new
  end

  def buchen(stunden)
    @schloss.synchronize { @summe += stunden }
  end
end
buch = Stundenbuch.new
4.times.map { Thread.new { 5.times { buch.buchen(2) } } }.each(&:join)
puts buch.summe)],
    "en" => [%(class TimeLedger
  attr_reader :total

  def initialize
    @total = 0
    @lock = Mutex.new
  end

  def book(hours)
    @lock.synchronize do
      before = @total
      sleep 0.01
      @total = before + hours
    end
  end
end

ledger = TimeLedger.new
4.times.map { Thread.new { 5.times { ledger.book(2) } } }.each(&:join)
ledger.total), %(class TimeLedger
  attr_reader :total

  def initialize
    @total = 0
    @lock = Thread::Mutex.new
  end

  def book(hours)
    @lock.synchronize { @total += hours }
  end
end
ledger = TimeLedger.new
4.times.map { Thread.new { 5.times { ledger.book(2) } } }.each(&:join)
puts ledger.total)]
  },
  "tl-fibers" => {
    "de" => [%(def abwechselnd(*fibers)
  ergebnisse = []
  while fibers.any?(&:alive?)
    fibers.each do |fiber|
      ergebnisse << fiber.resume if fiber.alive?
    end
  end
  ergebnisse
end

speck = Fiber.new do
  Fiber.yield "Speck: brutzeln"
  Fiber.yield "Speck: wenden"
  "Speck: knusprig"
end
kaffee = Fiber.new do
  Fiber.yield "Kaffee: mahlen"
  "Kaffee: bereit"
end

abwechselnd(speck, kaffee))],
    "en" => [%(def take_turns(*fibers)
  results = []
  while fibers.any?(&:alive?)
    fibers.each do |fiber|
      results << fiber.resume if fiber.alive?
    end
  end
  results
end

bacon = Fiber.new do
  Fiber.yield "bacon: sizzle"
  Fiber.yield "bacon: flip"
  "bacon: crispy"
end
coffee = Fiber.new do
  Fiber.yield "coffee: grind"
  "coffee: ready"
end

take_turns(bacon, coffee))]
  },
  "tl-capstone" => {
    "de" => [%(install_gem "roda"
require "roda"
require "erb"

EINTRAEGE = [
  { projekt: "ProjectX", stunden: 3.5 },
  { projekt: "Intern",   stunden: 2.0 },
  { projekt: "ProjectX", stunden: 3.0 }
]

class TimelogWeb < Roda
  route do |r|
    r.root do
      "<h1>timelog</h1><a href='/projekt/ProjectX'>ProjectX</a>"
    end

    r.get "projekt", String do |name|
      passende = EINTRAEGE.select { |e| e[:projekt] == name }
      "<h2>\#{name}</h2>" + passende.map { |e| "\#{e[:stunden]}h" }.join(", ")
    end
  end
end

show_browser TimelogWeb, "/")],
    "en" => [%(install_gem "roda"
require "roda"
require "erb"

ENTRIES = [
  { project: "ProjectX", hours: 3.5 },
  { project: "Intern",   hours: 2.0 },
  { project: "ProjectX", hours: 3.0 }
]

class TimelogWeb < Roda
  route do |r|
    r.root do
      "<h1>timelog</h1><a href='/project/ProjectX'>ProjectX</a>"
    end

    r.get "project", String do |name|
      matching = ENTRIES.select { |e| e[:project] == name }
      "<h2>\#{name}</h2>" + matching.map { |e| "\#{e[:hours]}h" }.join(", ")
    end
  end
end

show_browser TimelogWeb, "/")]
  },
  "tty" => {
    "de" => [%(zettel = TTY::Table.new(header: ["Artikel", "Menge"], rows: [["Speck", 3], ["Brezel", 2]])\nputs zettel.render(:unicode)),
             %(TTY::Table.new(header: ["Artikel", "Menge"], rows: [["Speck", 3], ["Brezel", 2]]).render(:unicode, padding: [0, 1]))],
    "en" => [%(list = TTY::Table.new(header: ["Item", "Qty"], rows: [["Bacon", 3], ["Pretzel", 2]])\nputs list.render(:unicode)),
             %(TTY::Table.new(header: ["Item", "Qty"], rows: [["Bacon", 3], ["Pretzel", 2]]).render(:unicode, padding: [0, 1]))]
  },
  "processing" => {
    "de" => [%(require "processing"\nusing Processing\nsetup do\n  size 400, 300\n  background 255\nend\ndraw do\n  line pmouseX, pmouseY, mouseX, mouseY if mousePressed\nend),
             %(require "processing"\nusing Processing\nsetup do\n  size 400, 300\n  background 255\n  stroke 200, 0, 0\n  strokeWeight 4\nend\ndraw do\nend\nmouseDragged do\n  line pmouseX, pmouseY, mouseX, mouseY\nend)],
    "en" => [%(require "processing"\nusing Processing\nsetup do\n  size 400, 300\n  background 255\nend\ndraw do\n  if mousePressed\n    line pmouseX, pmouseY, mouseX, mouseY\n  end\nend),
             %(require "processing"\nusing Processing(snake_case: true)\nsetup do\n  size 400, 300\n  background 255\nend\ndraw do\nend\nmouse_dragged do\n  line pmouse_x, pmouse_y, mouse_x, mouse_y\nend)]
  },
  "llm-chat" => {
    "de" => [<<~'SOL'.chomp, <<~'SOL'.chomp],
      install_gem "ruby_llm"
      require "ruby_llm"
      require "chunky_llm"   # Chunky Mini, das kleine Modell in dieser Seite
      helfer = RubyLLM.chat.with_instructions("Antworte kurz.")
      helfer.ask "Ich heisse Chunky."
      helfer.ask("Wie heisse ich?").content
    SOL
      helfer = RubyLLM.chat
      helfer.with_instructions "Fasse dich kurz."
      helfer.ask "Ich heisse Ada."
      puts helfer.ask("Wie heisse ich?").content
    SOL
    "en" => [<<~'SOL'.chomp, <<~'SOL'.chomp]
      install_gem "ruby_llm"
      require "ruby_llm"
      require "chunky_llm"   # Chunky Mini, the little model in this page
      helper = RubyLLM.chat.with_instructions("Answer briefly.")
      helper.ask "My name is Chunky."
      helper.ask("What's my name?").content
    SOL
      helper = RubyLLM.chat
      helper.with_instructions "Keep it short."
      helper.ask "My name is Ada."
      puts helper.ask("What is my name?").content
    SOL
  },
  "llm-tools" => {
    "de" => [<<~'SOL'.chomp, <<~'SOL'.chomp],
      install_gem "ruby_llm"
      require "ruby_llm"
      require "chunky_llm"   # Chunky Mini, das kleine Modell in dieser Seite
      class Versand < RubyLLM::Tool
        description "Berechnet die Versandkosten für ein Paket nach seinem Gewicht"
        parameter :kilo, type: :number, description: "Gewicht des Pakets in Kilogramm"

        def execute(kilo:)
          7 + 2 * kilo
        end
      end
      RubyLLM.chat.with_tools(Versand).ask("Was kostet der Versand eines Pakets mit 3 kg?").content
    SOL
      class Versand < RubyLLM::Tool
        description "Berechnet die Versandkosten für ein Paket nach seinem Gewicht"
        parameter :kilo, type: :number, description: "Gewicht in Kilogramm"

        def execute(kilo:) = "#{7 + 2 * kilo} Franken"
      end
      chat = RubyLLM.chat.with_tools(Versand)
      puts chat.ask("Wie viel kostet der Versand für ein Paket mit 3 kg?").content
    SOL
    "en" => [<<~'SOL'.chomp, <<~'SOL'.chomp]
      install_gem "ruby_llm"
      require "ruby_llm"
      require "chunky_llm"   # Chunky Mini, the little model in this page
      class Shipping < RubyLLM::Tool
        description "Calculates the shipping cost of a parcel from its weight"
        parameter :kilos, type: :number, description: "Weight of the parcel in kilograms"

        def execute(kilos:)
          7 + 2 * kilos
        end
      end
      RubyLLM.chat.with_tools(Shipping).ask("What does shipping a 3 kg parcel cost?").content
    SOL
      class Shipping < RubyLLM::Tool
        description "Calculates the shipping cost of a parcel from its weight"
        parameter :kilos, type: :number, description: "Weight in kilograms"

        def execute(kilos:) = "#{7 + 2 * kilos} francs"
      end
      chat = RubyLLM.chat.with_tools(Shipping)
      puts chat.ask("How much is shipping for a parcel of 3 kg?").content
    SOL
  },
  "llm-schema" => {
    "de" => [<<~'SOL'.chomp, <<~'SOL'.chomp],
      install_gem "ruby_llm"
      require "ruby_llm"
      require "chunky_llm"   # Chunky Mini, das kleine Modell in dieser Seite
      class Snackbestellung < Schematist::Schema
        string :snack, enum: %w[speck beeren eier]
        integer :anzahl
      end
      RubyLLM.chat.with_schema(Snackbestellung).ask("Chunky möchte bitte 3 Eier.").parsed
    SOL
      class Snackbestellung < Schematist::Schema
        string :snack, enum: ["speck", "beeren", "eier"]
        integer :anzahl
      end
      bestellung = RubyLLM.chat.with_schema(Snackbestellung).ask("Chunky möchte bitte 3 Eier.")
      bestellung
    SOL
    "en" => [<<~'SOL'.chomp, <<~'SOL'.chomp]
      install_gem "ruby_llm"
      require "ruby_llm"
      require "chunky_llm"   # Chunky Mini, the little model in this page
      class SnackOrder < Schematist::Schema
        string :snack, enum: %w[bacon berries eggs]
        integer :count
      end
      RubyLLM.chat.with_schema(SnackOrder).ask("Chunky would like 3 eggs, please.").parsed
    SOL
      class SnackOrder < Schematist::Schema
        string :snack, enum: ["bacon", "berries", "eggs"]
        integer :count
      end
      order = RubyLLM.chat.with_schema(SnackOrder).ask("Chunky would like 3 eggs, please.")
      order
    SOL
  },
  "llm-rag" => {
    "de" => [<<~'SOL'.chomp, <<~'SOL'.chomp],
      install_gem "ruby_llm"
      require "ruby_llm"
      require "chunky_llm"   # Chunky Mini, das kleine Modell in dieser Seite
      def laden_antwort(frage, texte, vektoren)
        notiz = naechster(frage, texte, vektoren)
        RubyLLM.chat.with_instructions("Antworte mit Hilfe dieser Notizen:\n#{notiz}").ask(frage).content
      end
      laden_antwort("Wann ist der Laden offen?", faq, faq_vektoren)
    SOL
      def laden_antwort(frage, texte, vektoren)
        f = RubyLLM.embed(frage).vectors
        beste = texte.zip(vektoren).max_by { |_text, v| kosinus(f, v) }.first
        RubyLLM.chat.with_instructions("Nutze diese Notizen:\n#{beste}").ask(frage).content
      end
      puts laden_antwort("Wann ist der Laden offen?", faq, faq_vektoren)
    SOL
    "en" => [<<~'SOL'.chomp, <<~'SOL'.chomp]
      install_gem "ruby_llm"
      require "ruby_llm"
      require "chunky_llm"   # Chunky Mini, the little model in this page
      def shop_answer(question, texts, vectors)
        note = closest(question, texts, vectors)
        RubyLLM.chat.with_instructions("Answer from these notes:\n#{note}").ask(question).content
      end
      shop_answer("When is the shop open?", faq, faq_vectors)
    SOL
      def shop_answer(question, texts, vectors)
        q = RubyLLM.embed(question).vectors
        best = texts.zip(vectors).max_by { |_text, v| cosine(q, v) }.first
        RubyLLM.chat.with_instructions("Use these notes:\n#{best}").ask(question).content
      end
      puts shop_answer("When is the shop open?", faq, faq_vectors)
    SOL
  },
  "faker" => {
    "de" => [%(install_gem "faker"\nrequire "faker"\nFaker::Config.random = Random.new(2024)\nkunden = 5.times.map { { name: Faker::Name.name, email: Faker::Internet.email } }),
             %(Faker::Config.random = Random.new(2024)\nkunden = []\n5.times do\n  name = Faker::Name.name\n  kunden << { name: name, email: Faker::Internet.email(name: name) }\nend\nputs kunden.map { |k| k[:email] })],
    "en" => [%(install_gem "faker"\nrequire "faker"\nFaker::Config.random = Random.new(2024)\ncustomers = 5.times.map { { name: Faker::Name.name, email: Faker::Internet.email } }),
             %(Faker::Config.random = Random.new(2024)\nFaker::Name.unique.clear\n5.times.map { { name: Faker::Name.unique.name, email: Faker::Internet.unique.email } })]
  },
  "rumale" => {
    "de" => [%(#{RUMALE_SEVEN.sub("PIC", "sieben")}pixel = sieben.delete("\\n").chars.map { |z| z == "#" ? 16 : 0 }\nziffer = lerner.predict(Numo::DFloat[pixel])[0]),
             %(#{RUMALE_SEVEN.sub("PIC", "sieben")}ziffer = lerner.predict(Numo::DFloat[sieben.delete("\\n").chars.map { |z| z == "#" ? 16 : 0 }])[0]\nputs ziffer)],
    "en" => [%(#{RUMALE_SEVEN.sub("PIC", "seven")}pixels = seven.delete("\\n").chars.map { |c| c == "#" ? 16 : 0 }\ndigit = learner.predict(Numo::DFloat[pixels])[0]),
             %(#{RUMALE_SEVEN.sub("PIC", "seven")}digit = learner.predict(Numo::DFloat[seven.delete("\\n").chars.map { |c| c == "#" ? 16 : 0 }])[0]\nputs digit)]
  },
  "daru" => {
    "de" => [%(install_gem "daru"\nrequire "daru"\nsnacks = Daru::DataFrame.new({ tag: ["Mo", "Mo", "Di", "Mi", "Mi", "Mi"], snack: ["Speck", "Beeren", "Speck", "Ei", "Speck", "Beeren"], gramm: [120, 80, 150, 60, 90, 40] })\npro_snack = snacks.group_by(:snack).sum[:gramm].to_h),
             %(require "daru"\nsnacks = Daru::DataFrame.new({ tag: ["Mo", "Mo", "Di", "Mi", "Mi", "Mi"], snack: ["Speck", "Beeren", "Speck", "Ei", "Speck", "Beeren"], gramm: [120, 80, 150, 60, 90, 40] })\npro_snack = snacks[:snack].to_a.zip(snacks[:gramm].to_a).group_by(&:first).transform_values { |paare| paare.sum(&:last) }\nputs pro_snack)],
    "en" => [%(install_gem "daru"\nrequire "daru"\nsnacks = Daru::DataFrame.new({ day: ["Mon", "Mon", "Tue", "Wed", "Wed", "Wed"], snack: ["bacon", "berries", "bacon", "egg", "bacon", "berries"], grams: [120, 80, 150, 60, 90, 40] })\nper_snack = snacks.group_by(:snack).sum[:grams].to_h),
             %(require "daru"\nsnacks = Daru::DataFrame.new({ day: ["Mon", "Mon", "Tue", "Wed", "Wed", "Wed"], snack: ["bacon", "berries", "bacon", "egg", "bacon", "berries"], grams: [120, 80, 150, 60, 90, 40] })\nper_snack = snacks.group_by(:snack).sum[:grams].to_h\nputs per_snack)]
  },
  "statistik" => {
    "de" => [%(install_gem "distribution"\nrequire "distribution"\nchance = 1 - Distribution::Binomial.cdf(4, 20, 1 / 6.0)),
             %(require "distribution"\nchance = (5..20).sum { |sechsen| Distribution::Binomial.pdf(sechsen, 20, 1 / 6.0) }\nputs chance)],
    "en" => [%(install_gem "distribution"\nrequire "distribution"\nchance = 1 - Distribution::Binomial.cdf(4, 20, 1 / 6.0)),
             %(require "distribution"\nchance = (5..20).sum { |sixes| Distribution::Binomial.pdf(sixes, 20, 1 / 6.0) }\nputs chance)]
  },
  "networkx" => {
    "de" => [%(install_gem "networkx"\nrequire "networkx"\nwald = NetworkX::Graph.new\n[["Fuchsbau", "Bach", 4], ["Fuchsbau", "Lichtung", 7], ["Bach", "Lichtung", 2], ["Bach", "Hühnerstall", 9], ["Lichtung", "Hühnerstall", 5]].each { |a, b, m| wald.add_edge(a, b, weight: m) }\nweg = NetworkX.dijkstra_path(wald, "Fuchsbau", "Hühnerstall")\nminuten = NetworkX.dijkstra_path_length(wald, "Fuchsbau", "Hühnerstall")),
             %(require "networkx"\nwald = NetworkX::Graph.new\nwald.add_edge("Fuchsbau", "Bach", weight: 4)\nwald.add_edge("Fuchsbau", "Lichtung", weight: 7)\nwald.add_edge("Bach", "Lichtung", weight: 2)\nwald.add_edge("Bach", "Hühnerstall", weight: 9)\nwald.add_edge("Lichtung", "Hühnerstall", weight: 5)\nweg = NetworkX.dijkstra_path(wald, "Fuchsbau", "Hühnerstall")\nminuten = NetworkX.dijkstra_path_length(wald, "Fuchsbau", "Hühnerstall")\nputs weg.join(" -> "))],
    "en" => [%(install_gem "networkx"\nrequire "networkx"\nwood = NetworkX::Graph.new\n[["den", "stream", 4], ["den", "clearing", 7], ["stream", "clearing", 2], ["stream", "henhouse", 9], ["clearing", "henhouse", 5]].each { |a, b, m| wood.add_edge(a, b, weight: m) }\npath = NetworkX.dijkstra_path(wood, "den", "henhouse")\nminutes = NetworkX.dijkstra_path_length(wood, "den", "henhouse")),
             %(require "networkx"\nwood = NetworkX::Graph.new\nwood.add_edge("den", "stream", weight: 4)\nwood.add_edge("den", "clearing", weight: 7)\nwood.add_edge("stream", "clearing", weight: 2)\nwood.add_edge("stream", "henhouse", weight: 9)\nwood.add_edge("clearing", "henhouse", weight: 5)\npath = NetworkX.dijkstra_path(wood, "den", "henhouse")\nminutes = NetworkX.dijkstra_path_length(wood, "den", "henhouse")\nputs path.join(" -> "))]
  },
  "ocran" => {
    "de" => [%(def rechnungspfad\n  File.join(programmordner, "rechnung.txt")\nend),
             %(def rechnungspfad\n  ordner = ENV["OCRAN_EXECUTABLE"] ? File.dirname(ENV["OCRAN_EXECUTABLE"]) : __dir__\n  File.join(ordner, "rechnung.txt")\nend\nputs rechnungspfad)],
    "en" => [%(def receipt_path\n  File.join(app_folder, "receipt.txt")\nend),
             %(def receipt_path\n  folder = ENV["OCRAN_EXECUTABLE"] ? File.dirname(ENV["OCRAN_EXECUTABLE"]) : __dir__\n  File.join(folder, "receipt.txt")\nend\nputs receipt_path)]
  },
  "roda" => {
    "de" => [%(install_gem "roda"\nrequire "roda"\nclass Kiosk < Roda\n  route do |r|\n    r.root do\n      "<h1>Kiosk</h1>"\n    end\n    r.get "bestellung", Integer do |anzahl|\n      "\#{anzahl} Streifen Speck, kommt sofort!"\n    end\n  end\nend\nshow_browser Kiosk, "/bestellung/5")],
    "en" => [%(install_gem "roda"\nrequire "roda"\nclass Kiosk < Roda\n  route do |r|\n    r.root do\n      "<h1>Kiosk</h1>"\n    end\n    r.get "order", Integer do |amount|\n      "\#{amount} strips of bacon, coming right up!"\n    end\n  end\nend\nshow_browser Kiosk, "/order/5")]
  },
  # the Rails app (Diner / Imbiss) boots in the lesson's first cell and is
  # one per process, like Rails.application: the exercise redraws its routes
  "rails" => {
    "de" => [%(Rails.root.join("config/routes.rb").write(<<~RUBY)
  Rails.application.routes.draw do
    root "imbiss#start"
    get "/speisekarte" => "imbiss#speisekarte", as: :speisekarte
    get "/hallo/:name" => "imbiss#hallo"
    get "/speck" => "kueche#speck"
  end
RUBY
ImbissApp.reload_routes!

class KuecheController < ActionController::Base
  def speck
    render plain: "CHUNKY BACON!"
  end
end

show_browser ImbissApp, "/speck")],
    "en" => [%(Rails.root.join("config/routes.rb").write(<<~RUBY)
  Rails.application.routes.draw do
    root "diner#home"
    get "/menu" => "diner#menu", as: :menu
    get "/hello/:name" => "diner#hello"
    get "/bacon" => "kitchen#bacon"
  end
RUBY
DinerApp.reload_routes!

class KitchenController < ActionController::Base
  def bacon
    render plain: "CHUNKY BACON!"
  end
end

show_browser DinerApp, "/bacon")]
  }
}

# Lessons iteratoren to geheimschrift: more answers their checks must accept (other
# constructs than the one the lesson shows), added to SOLUTIONS above. A
# check there asks for the result; its text guard only refuses a typed-in
# answer (WRONG).
MORE_SOLUTIONS = {
# zufall: a "#" inside a string is no comment, rand inside an interpolation is code
"zufall" => {
  "en" => [%(totals = 100.times.map { |i| print "Roll #\#{i}: "; rand(1..6) + rand(1..6) }\nsevens = totals.count(7)),
           %(totals = 100.times.map { "\#{rand(1..6) + rand(1..6)}".to_i }\nsevens = totals.count(7))],
  "de" => [%(summen = 100.times.map { |i| print "Wurf #\#{i}: "; rand(1..6) + rand(1..6) }\nsiebener = summen.count(7))]
},
# hashes: the age and the food set in one line
"hashes" => {
  "en" => [%(fox = { name: "Chunky", food: "bacon" }\nfox[:age], fox[:food] = 3, "bacon"\nfox)],
  "de" => [%(fuchs = { name: "Chunky", essen: "Speck" }\nfuchs[:alter], fuchs[:essen] = 3, "Speck"\nfuchs)]
},
# bigdecimal: worked out in cents, prices with trailing zeroes
"bigdecimal" => {
  "en" => [%(require "bigdecimal/util"\ntotal = ("420".to_d * 3 + "115".to_d * 2 + "380".to_d) / 100\ntotal),
           %(require "bigdecimal/util"\ntotal = "4.200".to_d * 3 + "1.150".to_d * 2 + "3.800".to_d\ntotal)],
  "de" => [%(require "bigdecimal/util"\ntotal = ("420".to_d * 3 + "115".to_d * 2 + "380".to_d) / 100\ntotal),
           %(require "bigdecimal/util"\ntotal = "4.200".to_d * 3 + "1.150".to_d * 2 + "3.800".to_d\ntotal)]
},
# bundler: sort_by and last, Gem::Version objects turned back into strings,
# a loop with each and an ArgumentError, the requirements passed as an array
"bundler" => {
  "en" => [%(require "rubygems/requirement"\ndef newest_match(index, name, *requirements)\n  requirement = Gem::Requirement.new(requirements)\n  index.fetch(name, []).select { |v| requirement.satisfied_by?(Gem::Version.new(v)) }.sort_by { |v| Gem::Version.new(v) }.last\nend\ndef resolve_all(index, wishes)\n  result = {}\n  wishes.each do |name, reqs|\n    version = newest_match(index, name, *reqs)\n    raise ArgumentError, "\#{name}: nothing fits \#{reqs}" if version.nil?\n    result[name] = version\n  end\n  result\nend\np resolve_all({ "rack" => ["3.1.8"] }, { "rack" => "~> 3.1" })),
           %(require "rubygems/requirement"\ndef newest_match(index, name, *requirements)\n  requirement = Gem::Requirement.new(*requirements)\n  versions = index.fetch(name, []).map { |v| Gem::Version.new(v) }\n  best = versions.select { |v| requirement.satisfied_by?(v) }.max\n  best && best.to_s\nend\ndef resolve_all(index, wishes)\n  wishes.map do |name, reqs|\n    found = newest_match(index, name, *Array(reqs))\n    found or raise "cannot resolve \#{name}"\n    [name, found]\n  end.to_h\nend),
           %(require "rubygems/requirement"\nclass NothingFits < StandardError\nend\ndef newest_match(index, name, *requirements)\n  rule = Gem::Requirement.create(requirements)\n  best = nil\n  (index[name] || []).each do |v|\n    next unless rule =~ Gem::Version.new(v)\n    best = v if best.nil? || Gem::Version.new(v) > Gem::Version.new(best)\n  end\n  best\nend\ndef resolve_all(index, wishes)\n  chosen = {}\n  wishes.each do |name, requirements|\n    requirements = [requirements] if requirements.is_a?(String)\n    chosen[name] = newest_match(index, name, *requirements) || raise(NothingFits, name)\n  end\n  chosen\nend)],
  "de" => [%(require "rubygems/requirement"\ndef neueste_passende(index, name, *anforderungen)\n  anforderung = Gem::Requirement.new(anforderungen)\n  index.fetch(name, []).select { |v| anforderung.satisfied_by?(Gem::Version.new(v)) }.sort_by { |v| Gem::Version.new(v) }.last\nend\ndef alle_aufloesen(index, wuensche)\n  ergebnis = {}\n  wuensche.each do |name, anf|\n    version = neueste_passende(index, name, *anf)\n    raise ArgumentError, "\#{name}: nichts passt zu \#{anf}" if version.nil?\n    ergebnis[name] = version\n  end\n  ergebnis\nend\np alle_aufloesen({ "rack" => ["3.1.8"] }, { "rack" => "~> 3.1" })),
           %(require "rubygems/requirement"\ndef neueste_passende(index, name, *anforderungen)\n  anforderung = Gem::Requirement.new(*anforderungen)\n  versionen = index.fetch(name, []).map { |v| Gem::Version.new(v) }\n  beste = versionen.select { |v| anforderung.satisfied_by?(v) }.max\n  beste && beste.to_s\nend\ndef alle_aufloesen(index, wuensche)\n  wuensche.map do |name, anf|\n    gefunden = neueste_passende(index, name, *Array(anf))\n    gefunden or raise "\#{name} geht nicht auf"\n    [name, gefunden]\n  end.to_h\nend),
           %(require "rubygems/requirement"\nclass KeinePassung < StandardError\nend\ndef neueste_passende(index, name, *anforderungen)\n  regel = Gem::Requirement.create(anforderungen)\n  beste = nil\n  (index[name] || []).each do |v|\n    next unless regel =~ Gem::Version.new(v)\n    beste = v if beste.nil? || Gem::Version.new(v) > Gem::Version.new(beste)\n  end\n  beste\nend\ndef alle_aufloesen(index, wuensche)\n  gewaehlt = {}\n  wuensche.each do |name, anforderungen|\n    anforderungen = [anforderungen] if anforderungen.is_a?(String)\n    gewaehlt[name] = neueste_passende(index, name, *anforderungen) || raise(KeinePassung, name)\n  end\n  gewaehlt\nend)]
},
# html: XPath, attr, the attribute nodes' values, a loop with each, a[href],
# printed with p
"html" => {
  "en" => [%(def addresses(tree)\n  tree.xpath("//a").map { |a| a["href"] }\nend\np addresses(doc)),
           %(def addresses(tree)\n  tree.css("a").map { |link| link.attr("href") }\nend),
           %(def addresses(tree) = tree.xpath("//a/@href").map(&:value)\naddresses(doc)),
           %(def addresses(tree)\n  result = []\n  tree.css("a").each { |link| result << link["href"] }\n  result\nend\nputs addresses(doc)),
           %(def addresses(tree)\n  tree.search("a[href]").map { |link| link["href"] }\nend\naddresses(doc)),
           %(def addresses(tree)\n  tree.css("a").map { |a| a.attributes["href"].value }\nend\naddresses(doc)),
           %(def addresses(page)\n  links = page.xpath(".//a")\n  links.map { |a| a.get_attribute("href") }\nend\np addresses(doc)),
           %(def addresses(tree)\n  tree.css("a").map { |a| a[:href] }\nend)],
  "de" => [%(def adressen(baum)\n  baum.xpath("//a").map { |a| a["href"] }\nend\np adressen(doc)),
           %(def adressen(baum)\n  baum.css("a").map { |link| link.attr("href") }\nend),
           %(def adressen(baum) = baum.xpath("//a/@href").map(&:value)\nadressen(doc)),
           %(def adressen(baum)\n  ergebnis = []\n  baum.css("a").each { |link| ergebnis << link["href"] }\n  ergebnis\nend\nputs adressen(doc)),
           %(def adressen(baum)\n  baum.search("a[href]").map { |link| link["href"] }\nend\nadressen(doc)),
           %(def adressen(baum)\n  baum.css("a").map { |a| a.attributes["href"].value }\nend\nadressen(doc)),
           %(def adressen(seite)\n  links = seite.xpath(".//a")\n  links.map { |a| a.get_attribute("href") }\nend\np adressen(doc)),
           %(def adressen(baum)\n  baum.css("a").map { |a| a[:href] }\nend)]
},
# rack: map, the pieces joined into one, the header set on the Hash,
# each_with_object
"rack" => {
  "en" => [RACK_MW.("Capitals", %(    [status, headers.merge("x-capitals" => "on"), body.map(&:upcase)])) + %(\nshow_browser Capitals.new(->(env) { [200, {}, ["hi"]] }), "/"),
           RACK_MW.("Capitals", %(    headers["x-capitals"] = "on"\n    [status, headers, [body.to_a.join.upcase]])),
           RACK_MW.("Capitals", %(    upper = body.each_with_object([]) { |part, all| all << part.upcase }\n    body.close if body.respond_to?(:close)\n    [status, { **headers, "x-capitals" => "on" }, upper])),
           RACK_MW.("Capitals", %(    new_body = []\n    for part in body\n      new_body << part.upcase\n    end\n    headers = headers.merge({ "x-capitals" => "on" })\n    [status, headers, new_body])),
           RACK_MW.("Capitals", %(    body.each(&:upcase!)\n    headers["x-capitals"] = "on"\n    [status, headers, body]))],
  "de" => [RACK_MW.("Versalien", %(    [status, headers.merge("x-versalien" => "an"), body.map(&:upcase)])) + %(\nshow_browser Versalien.new(->(env) { [200, {}, ["hi"]] }), "/"),
           RACK_MW.("Versalien", %(    headers["x-versalien"] = "an"\n    [status, headers, [body.to_a.join.upcase]])),
           RACK_MW.("Versalien", %(    gross = body.each_with_object([]) { |stueck, alle| alle << stueck.upcase }\n    body.close if body.respond_to?(:close)\n    [status, { **headers, "x-versalien" => "an" }, gross])),
           RACK_MW.("Versalien", %(    neu = []\n    for stueck in body\n      neu << stueck.upcase\n    end\n    headers = headers.merge({ "x-versalien" => "an" })\n    [status, headers, neu])),
           RACK_MW.("Versalien", %(    body.each(&:upcase!)\n    headers["x-versalien"] = "an"\n    [status, headers, body]))]
},
# sinatra: the block parameter, braces and HTML around it with a string key,
# +, a full stop
"sinatra" => {
  "en" => [SINATRA_SITE.("MySite", "/special/tea", %(  get "/special/:dish" do |dish|\n    "Today we serve \#{dish}"\n  end)),
           SINATRA_SITE.("MySite", "/special/tea", %(  get("/special/:dish") { "<p>Today we serve \#{params["dish"]}</p>" })),
           SINATRA_SITE.("MySite", "/special/soup", %(  get "/special/:dish" do\n    "Today we serve " + params[:dish] + "."\n  end)),
           SINATRA_SITE.("MySite", "/special/tea", %(  get "/special/:dish" do\n    dish = params[:dish].capitalize\n    "<h1>Today we serve \#{dish}</h1>"\n  end)),
           SINATRA_SITE.("MySite", "/special/tea", %(  get "/special/:dish" do\n    format("Today we serve %s", params[:dish])\n  end))],
  "de" => [SINATRA_SITE.("MeineSeite", "/angebot/Tee", %(  get "/angebot/:gericht" do |gericht|\n    "Heute gibt es \#{gericht}"\n  end)),
           SINATRA_SITE.("MeineSeite", "/angebot/Tee", %(  get("/angebot/:gericht") { "<p>Heute gibt es \#{params["gericht"]}</p>" })),
           SINATRA_SITE.("MeineSeite", "/angebot/Suppe", %(  get "/angebot/:gericht" do\n    "Heute gibt es " + params[:gericht] + "."\n  end)),
           SINATRA_SITE.("MeineSeite", "/angebot/Tee", %(  get "/angebot/:gericht" do\n    gericht = params[:gericht].capitalize\n    "<h1>Heute gibt es \#{gericht}</h1>"\n  end)),
           SINATRA_SITE.("MeineSeite", "/angebot/Tee", %(  get "/angebot/:gericht" do\n    format("Heute gibt es %s", params[:gericht])\n  end))]
},
# dateien: appended with mode "a", written with File.open and puts, read with
# readlines, foreach or each_line, printed
"dateien" => {
  "en" => [%(File.write("shopping.txt", "bacon\\n")\nFile.write("shopping.txt", "eggs\\n", mode: "a")\nFile.write("shopping.txt", "bread\\n", mode: "a")\nitems = File.readlines("shopping.txt", chomp: true)),
           %(File.open("shopping.txt", "w") { |f| f.puts "bacon", "eggs", "bread" }\nitems = File.foreach("shopping.txt").map(&:chomp)\nputs items),
           %(items = []\nFile.write("shopping.txt", "bacon\\neggs\\nbread")\nFile.read("shopping.txt").each_line { |line| items << line.chomp }\np items),
           %(File.write("shopping.txt", %w[bacon eggs bread].join("\\n"))\nitems = File.read("shopping.txt").split("\\n")),
           %(list = ["bacon", "eggs", "bread"]\nFile.write("shopping.txt", list.join("\\n") + "\\n")\nitems = File.readlines("shopping.txt").map(&:chomp)\nputs items),
           %(File.write("shopping.txt", "bacon\\neggs\\nbread\\n")\nitems = []\nFile.foreach("shopping.txt") { |line| items.push(line.strip) }),
           %(File.write("shopping.txt", "bacon\\neggs\\nbread\\n")\nitems = %w[]\nFile.foreach("shopping.txt") { |line| items << line.chomp })],
  "de" => [%(File.write("einkauf.txt", "Speck\\n")\nFile.write("einkauf.txt", "Eier\\n", mode: "a")\nFile.write("einkauf.txt", "Brot\\n", mode: "a")\nartikel = File.readlines("einkauf.txt", chomp: true)),
           %(File.open("einkauf.txt", "w") { |f| f.puts "Speck", "Eier", "Brot" }\nartikel = File.foreach("einkauf.txt").map(&:chomp)\nputs artikel),
           %(artikel = []\nFile.write("einkauf.txt", "Speck\\nEier\\nBrot")\nFile.read("einkauf.txt").each_line { |zeile| artikel << zeile.chomp }\np artikel),
           %(File.write("einkauf.txt", %w[Speck Eier Brot].join("\\n"))\nartikel = File.read("einkauf.txt").split("\\n")),
           %(liste = ["Speck", "Eier", "Brot"]\nFile.write("einkauf.txt", liste.join("\\n") + "\\n")\nartikel = File.readlines("einkauf.txt").map(&:chomp)\nputs artikel),
           %(File.write("einkauf.txt", "Speck\\nEier\\nBrot\\n")\nartikel = []\nFile.foreach("einkauf.txt") { |zeile| artikel.push(zeile.strip) }),
           %(File.write("einkauf.txt", "Speck\\nEier\\nBrot\\n")\nartikel = %w[]\nFile.foreach("einkauf.txt") { |zeile| artikel << zeile.chomp })]
},
# dateien bonus: a hash and max_by, foreach with partition and a best = ""
# to start from
"dateien#bonus" => {
  "en" => [%(File.write("points.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")\nscores = File.readlines("points.txt", chomp: true).to_h { |line| name, points = line.split(","); [name, points.to_i] }\ntotal = scores.values.sum\nbest = scores.max_by { |name, points| points }.first\np total, best),
           %(File.write("points.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")\ntotal = 0\nbest = ""\ntop = 0\nFile.foreach("points.txt") do |line|\n  name, _, points = line.chomp.partition(",")\n  total += points.to_i\n  if points.to_i > top\n    top = points.to_i\n    best = name\n  end\nend),
           %(File.write("points.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")\nrows = File.read("points.txt").lines.map { |line| line.chomp.split(",") }\ntotal = 0\nrows.each { |row| total += row[1].to_i }\nbest = rows.sort_by { |row| -row[1].to_i }.first.first),
           %(File.write("points.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")\nrequire "csv"\nrows = CSV.parse(File.read("points.txt"))\ntotal = rows.sum { |row| row[1].to_i }\nbest = rows.max_by { |row| row[1].to_i }[0]\nputs best),
           %(File.write("points.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")\npairs = File.read("points.txt").scan(/(\\w+),(\\d+)/)\ntotal = pairs.sum { |_, n| n.to_i }\nbest = pairs.max_by { |_, n| n.to_i }.first)],
  "de" => [%(File.write("punkte.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")\nstand = File.readlines("punkte.txt", chomp: true).to_h { |zeile| name, punkte = zeile.split(","); [name, punkte.to_i] }\ntotal = stand.values.sum\nbester = stand.max_by { |name, punkte| punkte }.first\np total, bester),
           %(File.write("punkte.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")\ntotal = 0\nbester = ""\nhoechste = 0\nFile.foreach("punkte.txt") do |zeile|\n  name, _, punkte = zeile.chomp.partition(",")\n  total += punkte.to_i\n  if punkte.to_i > hoechste\n    hoechste = punkte.to_i\n    bester = name\n  end\nend),
           %(File.write("punkte.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")\nzeilen = File.read("punkte.txt").lines.map { |zeile| zeile.chomp.split(",") }\ntotal = 0\nzeilen.each { |z| total += z[1].to_i }\nbester = zeilen.sort_by { |z| -z[1].to_i }.first.first),
           %(File.write("punkte.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")\nrequire "csv"\nzeilen = CSV.parse(File.read("punkte.txt"))\ntotal = zeilen.sum { |z| z[1].to_i }\nbester = zeilen.max_by { |z| z[1].to_i }[0]\nputs bester),
           %(File.write("punkte.txt", "Kaz,12\\nIsi,7\\nChunky,3\\n")\npaare = File.read("punkte.txt").scan(/(\\w+),(\\d+)/)\ntotal = paare.sum { |_, n| n.to_i }\nbester = paare.max_by { |_, n| n.to_i }.first)]
},
# gems: a wider flag, step over the even rows, width and height, the color
# from hex, the old solution with next
"gems" => {
  "en" => [%(install_gem "chunky_png"\nrequire "chunky_png"\nflag = ChunkyPNG::Image.new(12, 8, ChunkyPNG::Color::WHITE)\nred = ChunkyPNG::Color.rgb(193, 74, 46)\n(0...8).step(2) { |y| 12.times { |x| flag[x, y] = red } }\nshow_image flag),
           %(install_gem "chunky_png"\nrequire "chunky_png"\nflag = ChunkyPNG::Image.new(10, 10, ChunkyPNG::Color.rgb(255, 255, 255))\nflag.height.times { |y| flag.width.times { |x| flag[x, y] = ChunkyPNG::Color.from_hex("#c14a2e") if y.even? } }\nshow_image flag),
           %(install_gem "chunky_png"\nrequire "chunky_png"\nflag = ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::WHITE)\n8.times do |y|\n  next unless y.even?\n  8.times { |x| flag[x, y] = ChunkyPNG::Color.rgb(193, 74, 46) }\nend\nshow_image flag),
           %(install_gem "chunky_png"\nrequire "chunky_png"\nflag = ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::WHITE)\nred = ChunkyPNG::Color.rgb(193, 74, 46)\n[0, 2, 4, 6].each { |y| flag.rect(0, y, 7, y, red, red) }\nshow_image flag),
           %(install_gem "chunky_png"\nrequire "chunky_png"\nflag = ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::WHITE)\ny = 0\nwhile y < 8\n  x = 0\n  while x < 8\n    flag[x, y] = ChunkyPNG::Color.rgb(193, 74, 46)\n    x += 1\n  end\n  y += 2\nend\nshow_image flag)],
  "de" => [%(install_gem "chunky_png"\nrequire "chunky_png"\nflagge = ChunkyPNG::Image.new(12, 8, ChunkyPNG::Color::WHITE)\nrot = ChunkyPNG::Color.rgb(193, 74, 46)\n(0...8).step(2) { |y| 12.times { |x| flagge[x, y] = rot } }\nshow_image flagge),
           %(install_gem "chunky_png"\nrequire "chunky_png"\nflagge = ChunkyPNG::Image.new(10, 10, ChunkyPNG::Color.rgb(255, 255, 255))\nflagge.height.times { |y| flagge.width.times { |x| flagge[x, y] = ChunkyPNG::Color.from_hex("#c14a2e") if y.even? } }\nshow_image flagge),
           %(install_gem "chunky_png"\nrequire "chunky_png"\nflagge = ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::WHITE)\n8.times do |y|\n  next unless y.even?\n  8.times { |x| flagge[x, y] = ChunkyPNG::Color.rgb(193, 74, 46) }\nend\nshow_image flagge),
           %(install_gem "chunky_png"\nrequire "chunky_png"\nflagge = ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::WHITE)\nrot = ChunkyPNG::Color.rgb(193, 74, 46)\n[0, 2, 4, 6].each { |y| flagge.rect(0, y, 7, y, rot, rot) }\nshow_image flagge),
           %(install_gem "chunky_png"\nrequire "chunky_png"\nflagge = ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::WHITE)\ny = 0\nwhile y < 8\n  x = 0\n  while x < 8\n    flagge[x, y] = ChunkyPNG::Color.rgb(193, 74, 46)\n    x += 1\n  end\n  y += 2\nend\nshow_image flagge)]
},
# irb: endless, on one line, return, n + n + n, another parameter name, the
# result printed or mapped
"irb" => {
  "en" => [%(def triple(n) = n * 3\n\nputs triple(15)), %(def triple(n) n * 3 end\np triple(15)),
           %(def triple(n)\n  return 3 * n\nend), %(def triple(number)\n  number + number + number\nend\n\n[4, 8, 15].map { |x| triple(x) })],
  "de" => [%(def verdreifachen(zahl) = zahl * 3\n\nputs verdreifachen(15)), %(def verdreifachen(z) z * 3 end\np verdreifachen(15)),
           %(def verdreifachen(zahl)\n  return 3 * zahl\nend), %(def verdreifachen(x)\n  x + x + x\nend\n\n[4, 8, 15].map { |x| verdreifachen(x) })]
},
# doku: reduce and inject, a range, each_slice with a block, the values
# printed (a "#" inside a string is no comment)
"doku" => {
  "en" => [%(digit_sum = 2026.digits.reduce(:+)\npairs = (1..6).each_slice(2).to_a),
           %(digit_sum = 2026.digits.inject { |a, b| a + b }\npairs = []\n[1, 2, 3, 4, 5, 6].each_slice(2) { |pair| pairs << pair }\np digit_sum, pairs),
           %(digit_sum = 2026.digits.sum\npairs = [1, 2, 3, 4, 5, 6].each_slice(2).map { |s| s }\nputs "digit sum #1: \#{digit_sum}"),
           %(digit_sum = 2026.digits.sum\npairs = (1..6).each_slice(2).to_a\np pairs == [[1, 2], [3, 4], [5, 6]])],
  "de" => [%(quersumme = 2026.digits.reduce(:+)\npaare = (1..6).each_slice(2).to_a),
           %(quersumme = 2026.digits.inject { |a, b| a + b }\npaare = []\n[1, 2, 3, 4, 5, 6].each_slice(2) { |paar| paare << paar }\np quersumme, paare),
           %(quersumme = 2026.digits.sum\npaare = [1, 2, 3, 4, 5, 6].each_slice(2).map { |s| s }\nputs "Quersumme #1: \#{quersumme}"),
           %(quersumme = 2026.digits.sum\npaare = (1..6).each_slice(2).to_a\np paare == [[1, 2], [3, 4], [5, 6]])]
},
# klassen: a reader written out, endless methods and a Struct make the
# same fox; the piggy bank through attr_accessor and self, without an @
"klassen" => {
  "en" => [<<~'R', <<~'R', <<~'R'],
    class Fox
      def initialize(name)
        @name = name
      end

      def name
        @name
      end

      def speak
        return "Chunky Bacon!"
      end
    end

    puts Fox.new("Kaz").speak
  R
    class Fox
      attr_reader :name

      def initialize(name) = @name = name

      def speak = "Chunky Bacon!"
    end

    Fox.new("Kaz").speak
  R
    Fox = Struct.new(:name) do
      def speak
        "Chunky Bacon!"
      end
    end

    Fox.new("Kaz").speak
  R
  "de" => [<<~'R', <<~'R', <<~'R']
    class Fuchs
      def initialize(name)
        @name = name
      end

      def name
        @name
      end

      def sprich
        return "Chunky Bacon!"
      end
    end

    puts Fuchs.new("Kaz").sprich
  R
    class Fuchs
      attr_reader :name

      def initialize(name) = @name = name

      def sprich = "Chunky Bacon!"
    end

    Fuchs.new("Kaz").sprich
  R
    Fuchs = Struct.new(:name) do
      def sprich
        "Chunky Bacon!"
      end
    end

    Fuchs.new("Kaz").sprich
  R
},
"klassen#bonus" => {
  "en" => [<<~'R'],
    class PiggyBank
      attr_accessor :total

      def initialize
        self.total = 0
      end

      def add(cents)
        self.total += cents
      end
    end

    bank = PiggyBank.new
    bank.add(50)
    bank.add(20)
    p bank.total
  R
  "de" => [<<~'R']
    class Sparschwein
      attr_accessor :stand

      def initialize
        self.stand = 0
      end

      def einwerfen(rappen)
        self.stand += rappen
      end
    end

    schwein = Sparschwein.new
    schwein.einwerfen(50)
    schwein.einwerfen(20)
    p schwein.stand
  R
},
# vererbung: sound as an endless method, the result printed; the hen's
# sentence by interpolation around super, and super() with parentheses
"vererbung" => {
  "en" => [<<~'R'],
    class ForestAnimal
      attr_reader :name

      def initialize(name)
        @name = name
      end

      def sound
        "..."
      end

      def introduce
        "I am #{name} and I say #{sound}"
      end
    end

    class RedFox < ForestAnimal
      def sound = "Chunky Bacon!"
    end

    puts RedFox.new("Kaz").introduce
  R
  "de" => [<<~'R']
    class Waldtier
      attr_reader :name

      def initialize(name)
        @name = name
      end

      def laut
        "..."
      end

      def vorstellen
        "Ich bin #{name} und sage #{laut}"
      end
    end

    class Rotfuchs < Waldtier
      def laut = "Chunky Bacon!"
    end

    puts Rotfuchs.new("Kaz").vorstellen
  R
},
"vererbung#bonus" => {
  "en" => [<<~'R', <<~'R'],
    class FarmAnimal
      attr_reader :name

      def initialize(name)
        @name = name
      end

      def sound
        "..."
      end

      def introduce
        "I am #{name} and I say #{sound}"
      end
    end

    class Hen < FarmAnimal
      def sound
        "Cluck!"
      end

      def introduce
        "#{super} - and I lay eggs"
      end
    end

    puts Hen.new("Berta").introduce
  R
    class FarmAnimal
      attr_reader :name

      def initialize(name)
        @name = name
      end

      def sound
        "..."
      end

      def introduce
        "I am #{name} and I say #{sound}"
      end
    end

    class Hen < FarmAnimal
      def sound = "Cluck!"

      def introduce
        super() + " - and I lay eggs"
      end
    end

    Hen.new("Berta").introduce
  R
  "de" => [<<~'R', <<~'R']
    class Nutztier
      attr_reader :name

      def initialize(name)
        @name = name
      end

      def laut
        "..."
      end

      def vorstellen
        "Ich bin #{name} und sage #{laut}"
      end
    end

    class Huhn < Nutztier
      def laut
        "Gack!"
      end

      def vorstellen
        "#{super} – und ich lege Eier"
      end
    end

    puts Huhn.new("Berta").vorstellen
  R
    class Nutztier
      attr_reader :name

      def initialize(name)
        @name = name
      end

      def laut
        "..."
      end

      def vorstellen
        "Ich bin #{name} und sage #{laut}"
      end
    end

    class Huhn < Nutztier
      def laut = "Gack!"

      def vorstellen
        super() + " – und ich lege Eier"
      end
    end

    Huhn.new("Berta").vorstellen
  R
},
# stapel: no pop needed (the check asks for the answers only): the pairs
# cut out of the brackets until none is left, and the stack's top read
# with last and dropped by slicing
"stapel" => {
  "en" => [<<~'R', <<~'R'],
    def balanced?(text)
      brackets = text.delete("^()[]{}")
      while brackets.gsub!(/\(\)|\[\]|\{\}/, "")
      end
      brackets.empty?
    end

    puts balanced?("{bacon [and (egg)]}")
  R
    def balanced?(text)
      closer = { "(" => ")", "[" => "]", "{" => "}" }
      expected = []
      text.chars.each do |ch|
        if closer.key?(ch)
          expected << closer[ch]
        elsif closer.value?(ch)
          return false unless expected.last == ch
          expected = expected[0...-1]
        end
      end
      expected.empty?
    end

    balanced?("{bacon [and (egg)]}")
  R
  "de" => [<<~'R'],
    def ausgeglichen?(text)
      klammern = text.delete("^()[]{}")
      while klammern.gsub!(/\(\)|\[\]|\{\}/, "")
      end
      klammern.empty?
    end

    ausgeglichen?("{Speck [mit (Ei)]}")
  R
},
# knobeln: sum with a block, inject, the divisor test as a helper method, and
# early exits (a multiple of 20; odd numbers, up to the square root)
"knobeln" => {
  "en" => [<<~'R', <<~'R', <<~'R', <<~'R'],
    def perfect?(n)
      (1...n).sum { |d| n % d == 0 ? d : 0 } == n
    end

    p (1..500).select { |n| perfect?(n) }
  R
    def divides?(d, n)
      n % d == 0
    end

    def perfect?(n)
      sum = (1...n).inject(0) { |total, d| divides?(d, n) ? total + d : total }
      sum == n
    end

    (1..500).select { |n| perfect?(n) }
R
  def perfect?(n)
    return false if n % 20 == 0
    (1...n).select { |d| n % d == 0 }.sum == n
  end

  (1..500).select { |n| perfect?(n) }
R
  def perfect?(n)
    return false if n.odd?   # every perfect number known so far is even
    total = 1
    d = 2
    while d * d <= n
      if n % d == 0
        total += d
        total += n / d if d * d != n
      end
      d += 1
    end
    total == n
  end

  (1..500).select { |n| perfect?(n) }
R
"de" => [<<~'R', <<~'R', <<~'R'],
    def vollkommen?(n)
      (1...n).sum { |t| n % t == 0 ? t : 0 } == n
    end

    p (1..500).select { |n| vollkommen?(n) }
  R
    def vollkommen?(n)
      return false if n % 20 == 0
      (1...n).select { |t| n % t == 0 }.sum == n
    end

    (1..500).select { |n| vollkommen?(n) }
  R
    def vollkommen?(n)
      return false if n.odd?   # alle bisher bekannten vollkommenen Zahlen sind gerade
      summe = 1
      t = 2
      while t * t <= n
        if n % t == 0
          summe += t
          summe += n / t if t * t != n
        end
        t += 1
      end
      summe == n
    end

    (1..500).select { |n| vollkommen?(n) }
  R
},
# enumeratoren: a counter with the formula, { } in place of do ... end, and a
# "#" inside a string on the constructor's line (not a comment)
"enumeratoren" => {
  "en" => [<<~'R', <<~'R', <<~'R'],
    triangles = Enumerator.new do |y|
      n = 0
      loop do
        n += 1
        y << n * (n + 1) / 2   # the n-th triangular number
      end
    end
    p triangles.first(6)
  R
    triangles = Enumerator.new { |y| total = 0; (1..).each { |row| y << (total += row) } }
    triangles.first(6)
  R
    puts "# triangles"; triangles = Enumerator.new do |y|
      n = 0
      loop do
        n += 1
        y << n * (n + 1) / 2
      end
    end
    triangles.first(6)
  R
  "de" => [<<~'R', <<~'R'],
    dreieckszahlen = Enumerator.new do |y|
      n = 0
      loop do
        n += 1
        y << n * (n + 1) / 2   # die n-te Dreieckszahl
      end
    end
    p dreieckszahlen.first(6)
  R
    puts "# Dreieckszahlen"; dreieckszahlen = Enumerator.new do |y|
      n = 0
      loop do
        n += 1
        y << n * (n + 1) / 2
      end
    end
    dreieckszahlen.first(6)
  R
},
  # turtle: integer thirds, the turns from a list, a guard clause, depth 4
  "turtle" => {
    "en" => [<<~'R', <<~'R', <<~'R', <<~'R'],
      # the turns written the other way, a longer side, the flake turned left
      def koch(length, depth)
        if depth == 0
          forward length
        else
          koch(length / 3.0, depth - 1)
          right(-60)
          koch(length / 3.0, depth - 1)
          left(-120)
          koch(length / 3.0, depth - 1)
          right(-60)
          koch(length / 3.0, depth - 1)
        end
      end

      turtle do
        3.times do
          koch(300, 3)
          left 120
        end
      end
    R
      def koch(length, depth)
        return forward(length) if depth == 0
        [60, -120, 60, 0].each do |turn|
          koch(length / 3, depth - 1)
          left turn
        end
      end

      turtle { 3.times { koch(270, 3); right 120 } }
    R
      def koch(length, depth)
        if depth == 0
          forward length
        else
          koch(length / 3.0, depth - 1)
          left 60
          koch(length / 3.0, depth - 1)
          right 120
          koch(length / 3.0, depth - 1)
          left 60
          koch(length / 3.0, depth - 1)
        end
      end

      turtle do
        color "#2a6fb0"
        3.times do
          koch(270, 4)
          right 120
        end
      end
    R
      def koch(length, depth)
        if depth > 0
          koch(length / 3.0, depth - 1)
          left 60
          koch(length / 3.0, depth - 1)
          right 120
          koch(length / 3.0, depth - 1)
          left 60
          koch(length / 3.0, depth - 1)
        else
          forward length
        end
      end

      flake = turtle do
        3.times do
          koch(270, 2)
          right 120
        end
      end
      puts flake
    R
    "de" => [<<~'R', <<~'R'],
      def koch(laenge, tiefe)
        return forward(laenge) if tiefe == 0
        [60, -120, 60, 0].each do |drehung|
          koch(laenge / 3, tiefe - 1)
          left drehung
        end
      end

      turtle { 3.times { koch(270, 3); right 120 } }
    R
      def koch(laenge, tiefe)
        if tiefe > 0
          koch(laenge / 3.0, tiefe - 1)
          left 60
          koch(laenge / 3.0, tiefe - 1)
          right 120
          koch(laenge / 3.0, tiefe - 1)
          left 60
          koch(laenge / 3.0, tiefe - 1)
        else
          forward laenge
        end
      end

      turtle do
        3.times do
          koch(270, 4)
          right 120
        end
      end
    R
  },
  # sortierverfahren: each_with_object with find_index, a recursive one, a
  # while loop under a comment that names sort and min (comments don't count),
  # and bsearch_index
  "sortierverfahren" => {
    "en" => [<<~'R', <<~'R', <<~'R', <<~'R', <<~'R'],
      # insertion by hand - don't call .sort, it's the lesson's point
      def insertion_sort(list)
        hand = []
        list.each do |card|
          place = hand.index { |c| c > card } || hand.size
          hand.insert(place, card)
        end
        hand
      end

      p insertion_sort([5, 2, 8, 1, 9, 3])
    R
      def insertion_sort(list)
        list.each_with_object([]) do |card, hand|
          place = hand.find_index { |c| c > card }
          place ? hand.insert(place, card) : hand.push(card)
        end
      end
      puts insertion_sort([5, 2, 8, 1, 9, 3]).inspect
    R
      def insertion_sort(list)
        return [] if list.empty?
        *rest, card = list
        hand = insertion_sort(rest)
        hand.insert(hand.index { |c| c > card } || hand.size, card)
      end

      insertion_sort([5, 2, 8, 1, 9, 3])
    R
      # by hand: no .sort, no .min
      def insertion_sort(list)
        hand = []
        list.each do |card|
          i = 0
          i += 1 while i < hand.size && hand[i] <= card
          hand.insert(i, card)
        end
        hand
      end

      p insertion_sort([5, 2, 8, 1, 9, 3])
    R
      def insertion_sort(list)
        hand = []
        list.each { |card| hand.insert(hand.bsearch_index { |c| c > card } || hand.size, card) }
        hand
      end

      insertion_sort([5, 2, 8, 1, 9, 3])
    R
    "de" => [<<~'R', <<~'R'],
      def einsortieren(liste)
        liste.each_with_object([]) do |karte, hand|
          stelle = hand.find_index { |k| k > karte }
          stelle ? hand.insert(stelle, karte) : hand.push(karte)
        end
      end
      puts einsortieren([5, 2, 8, 1, 9, 3]).inspect
    R
      # von Hand: kein .sort, kein .min
      def einsortieren(liste)
        hand = []
        liste.each do |karte|
          i = 0
          i += 1 while i < hand.size && hand[i] <= karte
          hand.insert(i, karte)
        end
        hand
      end

      p einsortieren([5, 2, 8, 1, 9, 3])
    R
  },
  # kombinatorik: three nested index loops, permutations made unique, and
  # combination with a block (the check no longer asks for "combination")
  "kombinatorik" => {
    "en" => [<<~'R', <<~'R', <<~'R', <<~'R'],
      toppings = { "bacon" => 3, "mushrooms" => 2, "pineapple" => 2,
                   "olives" => 1, "salami" => 3, "cheese" => 1 }

      def pizzas(toppings, budget)
        names = toppings.keys
        found = []
        (0...names.size).each do |i|
          (i + 1...names.size).each do |j|
            (j + 1...names.size).each do |k|
              pizza = [names[i], names[j], names[k]]
              found << pizza if pizza.sum { |t| toppings[t] } <= budget
            end
          end
        end
        found
      end

      puts pizzas(toppings, 5).size
    R
      toppings = { "bacon" => 3, "mushrooms" => 2, "pineapple" => 2,
                   "olives" => 1, "salami" => 3, "cheese" => 1 }

      def pizzas(toppings, budget)
        toppings.keys.permutation(3).map(&:sort).uniq.select { |p| p.sum { |t| toppings[t] } <= budget }
      end

      pizzas(toppings, 5)
    R
      toppings = { "bacon" => 3, "mushrooms" => 2, "pineapple" => 2,
                   "olives" => 1, "salami" => 3, "cheese" => 1 }

      def pizzas(toppings, budget)
        result = []
        toppings.keys.combination(3) do |pizza|
          result << pizza unless pizza.sum { |t| toppings[t] } > budget
        end
        result
      end

      p pizzas(toppings, 5)
    R
      toppings = { "bacon" => 3, "mushrooms" => 2, "pineapple" => 2,
                   "olives" => 1, "salami" => 3, "cheese" => 1 }

      def pizzas(toppings, budget)
        cheap = toppings.to_a.combination(3).select { |three| three.sum { |_name, price| price } <= budget }
        cheap.map { |three| three.map(&:first) }
      end

      pizzas(toppings, 5)
    R
    "de" => [<<~'R'],
      belaege = { "Speck" => 3, "Pilze" => 2, "Ananas" => 2,
                  "Oliven" => 1, "Salami" => 3, "Käse" => 1 }

      def pizzen(belaege, budget)
        belaege.keys.permutation(3).map(&:sort).uniq.select { |p| p.sum { |b| belaege[b] } <= budget }
      end

      pizzen(belaege, 5)
    R
  },
  # backtracking: every selection by brute force (combination), and the
  # search that returns the packets it skipped over the other way round
  "backtracking" => {
    "en" => [<<~'R', <<~'R', <<~'R'],
      def fill_basket(packets, target)
        return [] if target.zero?
        (1..packets.size).each do |n|
          packets.combination(n) { |pick| return pick if pick.sum == target }
        end
        nil
      end

      fill_basket([8, 6, 7, 5, 3], 16)
    R
      def fill_basket(packets, target)
        return [] if target.zero?
        return nil if target.negative? || packets.empty?
        first, *rest = packets
        without = fill_basket(rest, target)
        return without if without
        found = fill_basket(rest, target - first)
        found && found + [first]
      end

      puts fill_basket([8, 6, 7, 5, 3], 16).inspect
    R
      def fill_basket(packets, target)
        if target == 0
          []
        elsif target < 0 || packets.empty?
          nil
        else
          first = packets[0]
          rest = packets[1..]
          picked = fill_basket(rest, target - first)
          picked ? picked.unshift(first) : fill_basket(rest, target)
        end
      end

      fill_basket([8, 6, 7, 5, 3], 16)
    R
    "de" => [<<~'R'],
      def korb_fuellen(pakete, ziel)
        return [] if ziel.zero?
        (1..pakete.size).each do |n|
          pakete.combination(n) { |wahl| return wahl if wahl.sum == ziel }
        end
        nil
      end

      korb_fuellen([8, 6, 7, 5, 3], 16)
    R
  },
  # aehnlich: the distances as a hash and an if/else, the words sorted by
  # the slow levenshtein and the first close one, and one loop that keeps
  # the best word so far (starting below 3)
  "aehnlich" => {
    "en" => [<<~'R', <<~'R', <<~'R'],
      def suggest(word, words)
        distances = words.to_h { |w| [w, levenshtein_memo(word, w)] }
        best, distance = distances.min_by { |w, d| d }
        if distance <= 2
          best
        else
          nil
        end
      end

      puts suggest("bacn", %w[bacon egg toast]).inspect
    R
      def suggest(word, words)
        words.sort_by { |w| levenshtein(word, w) }.find { |w| levenshtein(word, w) <= 2 }
      end

      p suggest("bacn", %w[bacon egg toast])
    R
      def suggest(word, words)
        best = nil
        best_distance = 3
        words.each do |w|
          d = levenshtein_memo(word, w)
          if d < best_distance
            best = w
            best_distance = d
          end
        end
        best
      end

      suggest("bacn", %w[bacon egg toast])
    R
    "de" => [<<~'R', <<~'R'],
      def vorschlag(wort, woerter)
        abstaende = woerter.to_h { |w| [w, levenshtein_memo(wort, w)] }
        bestes, abstand = abstaende.min_by { |w, a| a }
        if abstand <= 2
          bestes
        else
          nil
        end
      end

      puts vorschlag("Spek", %w[Speck Ei Toast]).inspect
    R
      def vorschlag(wort, woerter)
        bestes = nil
        bester_abstand = 3
        woerter.each do |w|
          a = levenshtein_memo(wort, w)
          if a < bester_abstand
            bestes = w
            bester_abstand = a
          end
        end
        bestes
      end

      vorschlag("Spek", %w[Speck Ei Toast])
    R
  },
  # lebensspiel: a copy of every row (map(&:dup)) changed where the rules
  # say so, counted in the old grid; and a case on the count, with each_char
  "lebensspiel" => {
    "en" => [<<~'R', <<~'R'],
      def next_generation(grid)
        new_grid = grid.map(&:dup)
        grid.each_index do |r|
          grid[r].length.times do |c|
            n = live_neighbours(grid, r, c)
            if grid[r][c] == "#"
              new_grid[r][c] = "." unless n == 2 || n == 3
            else
              new_grid[r][c] = "#" if n == 3
            end
          end
        end
        new_grid
      end

      puts next_generation(blinker)
    R
      def next_generation(grid)
        grid.each_with_index.map do |line, r|
          line.each_char.with_index.map do |cell, c|
            case live_neighbours(grid, r, c)
            when 3 then "#"
            when 2 then cell
            else "."
            end
          end.join
        end
      end

      next_generation(glider)
    R
    "de" => [<<~'R', <<~'R'],
      def naechste_generation(gitter)
        neues_gitter = gitter.map(&:dup)
        gitter.each_index do |z|
          gitter[z].length.times do |s|
            n = lebende_nachbarn(gitter, z, s)
            if gitter[z][s] == "#"
              neues_gitter[z][s] = "." unless n == 2 || n == 3
            else
              neues_gitter[z][s] = "#" if n == 3
            end
          end
        end
        neues_gitter
      end

      puts naechste_generation(blinker)
    R
      def naechste_generation(gitter)
        gitter.each_with_index.map do |text, z|
          text.each_char.with_index.map do |zelle, s|
            case lebende_nachbarn(gitter, z, s)
            when 3 then "#"
            when 2 then zelle
            else "."
            end
          end.join
        end
      end

      naechste_generation(gleiter)
    R
  },
  "iteratoren" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
      scores = [72, 45, 88, 91, 30, 60]
      passed = scores.dup
      passed.delete_if { |score| score < 60 }
      with_bonus = passed.map { |score| score + 5 }
    RUBY
      scores = [72, 45, 88, 91, 30, 60]
      passed = scores.dup
      passed.keep_if { |score| score >= 60 }
      with_bonus = passed.map { |score| score + 5 }
    RUBY
      scores = [72, 45, 88, 91, 30, 60]
      passed = scores.filter { |s| s >= 60 }
      with_bonus = passed.collect { |s| s + 5 }
    RUBY
      scores = [72, 45, 88, 91, 30, 60]
      # passed = scores.select { ... }
      passed = scores.reject { |s| s < 60 }
      with_bonus = scores.filter_map { |s| s + 5 if s >= 60 }
    RUBY
      scores = [72, 45, 88, 91, 30, 60]
      passed, failed = scores.partition { |s| s >= 60 }
      with_bonus = []
      passed.each { |s| with_bonus << s + 5 }
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY', <<~'RUBY']
      punkte = [72, 45, 88, 91, 30, 60]
      bestanden = punkte.filter { |p| p >= 60 }
      mit_bonus = bestanden.collect { |p| p + 5 }
    RUBY
      punkte = [72, 45, 88, 91, 30, 60]
      # bestanden = punkte.select { ... }
      bestanden = punkte.reject { |p| p < 60 }
      mit_bonus = punkte.filter_map { |p| p + 5 if p >= 60 }
    RUBY
      punkte = [72, 45, 88, 91, 30, 60]
      bestanden, durchgefallen = punkte.partition { |p| p >= 60 }
      mit_bonus = []
      bestanden.each { |p| mit_bonus << p + 5 }
    RUBY
  },
  "iteratoren#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY'],
      words = ["bacon", "egg", "coffee", "milk", "pancakes"]
      initials = words.sum("") { |w| w[0] }
      longest = words.max_by(&:length)
      by_length = words.sort_by(&:size)
    RUBY
      words = ["bacon", "egg", "coffee", "milk", "pancakes"]
      initials = words.map(&:chr).join   # the first letters, as one string: "becmp"
      longest = words.sort_by(&:length).last
      by_length = words.sort { |a, b| a.length <=> b.length }
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      woerter = ["Speck", "Ei", "Kaffee", "Brot", "Honigbrot"]
      initialen = woerter.sum("") { |w| w[0] }
      laengstes = woerter.max_by(&:length)
      nach_laenge = woerter.sort_by(&:size)
    RUBY
      woerter = ["Speck", "Ei", "Kaffee", "Brot", "Honigbrot"]
      initialen = woerter.map(&:chr).join   # die Anfangsbuchstaben als ein String: "SEKBH"
      laengstes = woerter.sort_by(&:length).last
      nach_laenge = woerter.sort { |a, b| a.length <=> b.length }
    RUBY
  },
  "reduce" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
      events = [30, 40, -90, 20, 25]
      energy = events.tap { puts "# events" }.reduce(50) { |e, c| (e + c).clamp(0..100) }
    RUBY
      events = [30, 40, -90, 20, 25]
      energy = events.tap { |e| puts "events: #{e}" }.reduce(50) { |a, c| (a + c).clamp(0..100) }
    RUBY
      events = [30, 40, -90, 20, 25]
      energy = events.reduce(50) { |e, change| [[e + change, 0].max, 100].min }
    RUBY
      events = [30, 40, -90, 20, 25]
      energy = events.inject(50) do |e, change|
        e += change
        e = 100 if e > 100
        e = 0 if e < 0
        e
      end
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      ereignisse = [30, 40, -90, 20, 25]
      energie = ereignisse.reduce(50) { |e, aenderung| [[e + aenderung, 0].max, 100].min }
    RUBY
      ereignisse = [30, 40, -90, 20, 25]
      energie = ereignisse.inject(50) do |e, aenderung|
        e += aenderung
        e = 100 if e > 100
        e = 0 if e < 0
        e
      end
    RUBY
  },
  "reduce#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY'],
      recipes = {
        "pancakes" => { "egg" => 2, "milk" => 3, "flour" => 2 },
        "omelette" => { "egg" => 3, "cheese" => 1 }
      }
      week = ["pancakes", "omelette", "pancakes"]
      shopping = Hash.new(0)
      week.each do |dish|
        recipes[dish].each { |item, amount| shopping[item] += amount }
      end
    RUBY
      recipes = {
        "pancakes" => { "egg" => 2, "milk" => 3, "flour" => 2 },
        "omelette" => { "egg" => 3, "cheese" => 1 }
      }
      week = ["pancakes", "omelette", "pancakes"]
      shopping = week.reduce({}) { |list, dish| list.merge(recipes[dish]) { |_, a, b| a + b } }
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      rezepte = {
        "Pfannkuchen" => { "Ei" => 2, "Milch" => 3, "Mehl" => 2 },
        "Omelett" => { "Ei" => 3, "Käse" => 1 }
      }
      woche = ["Pfannkuchen", "Omelett", "Pfannkuchen"]
      einkauf = Hash.new(0)
      woche.each do |gericht|
        rezepte[gericht].each { |zutat, menge| einkauf[zutat] += menge }
      end
    RUBY
      rezepte = {
        "Pfannkuchen" => { "Ei" => 2, "Milch" => 3, "Mehl" => 2 },
        "Omelett" => { "Ei" => 3, "Käse" => 1 }
      }
      woche = ["Pfannkuchen", "Omelett", "Pfannkuchen"]
      einkauf = woche.reduce({}) { |liste, gericht| liste.merge(rezepte[gericht]) { |_, a, b| a + b } }
    RUBY
  },
  "listen" => {
    "en" => [<<~'RUBY', <<~'RUBY'],
      days = %w[Mon Tue Wed Thu Fri Sat Sun]
      steps = [4200, 6100, 5800, 9000, 3500, 12000, 7400]
      per_day = Hash[days.zip(steps)]
      changes = (1...steps.size).map { |i| steps[i] - steps[i - 1] }   # [1900, -300, ...]
      top_two = steps.sort.reverse.first(2)
    RUBY
      days = %w[Mon Tue Wed Thu Fri Sat Sun]
      steps = [4200, 6100, 5800, 9000, 3500, 12000, 7400]
      per_day = days.each_with_index.to_h { |day, i| [day, steps[i]] }
      changes = steps[1..].zip(steps).map { |after, before| after - before }
      top_two = steps.max(2)
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      tage = %w[Mo Di Mi Do Fr Sa So]
      schritte = [4200, 6100, 5800, 9000, 3500, 12000, 7400]
      pro_tag = Hash[tage.zip(schritte)]
      aenderungen = (1...schritte.size).map { |i| schritte[i] - schritte[i - 1] }   # [1900, -300, ...]
      top_zwei = schritte.sort.reverse.first(2)
    RUBY
      tage = %w[Mo Di Mi Do Fr Sa So]
      schritte = [4200, 6100, 5800, 9000, 3500, 12000, 7400]
      pro_tag = tage.each_with_index.to_h { |tag, i| [tag, schritte[i]] }
      aenderungen = schritte[1..].zip(schritte).map { |nach, vor| nach - vor }
      top_zwei = schritte.max(2)
    RUBY
  },
  "listen#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY'],
      sizzle = "ssssizzzzle"
      secret = "1c1h3u1n1k1y"
      packed = sizzle.chars.slice_when { |a, b| a != b }.map { |run| "#{run.size}#{run.first}" }.join
      unpacked = secret.scan(/(\d)(\D)/).map { |count, letter| letter * count.to_i }.join
    RUBY
      sizzle = "ssssizzzzle"
      secret = "1c1h3u1n1k1y"
      packed = sizzle.gsub(/(.)\1*/) { |run| "#{run.size}#{run[0]}" }   # "4s1i4z1l1e"
      unpacked = secret.gsub(/(\d)(.)/) { $2 * $1.to_i }
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      zischen = "zzzzischhhh"
      geheim = "1c1h3u1n1k1y"
      gepackt = zischen.chars.slice_when { |a, b| a != b }.map { |folge| "#{folge.size}#{folge.first}" }.join
      entpackt = geheim.scan(/(\d)(\D)/).map { |anzahl, zeichen| zeichen * anzahl.to_i }.join
    RUBY
      zischen = "zzzzischhhh"
      geheim = "1c1h3u1n1k1y"
      gepackt = zischen.gsub(/(.)\1*/) { |folge| "#{folge.size}#{folge[0]}" }   # "4z1i1s1c4h"
      entpackt = geheim.gsub(/(\d)(.)/) { $2 * $1.to_i }
    RUBY
  },
  "symbole" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
      menu = { bacon: 4.5, egg: 1.2 }
      order = ["bacon", "toast", "egg"]
      menu = menu.map { |key, price| ["#{key}", price] }.to_h
      total = order.sum { |dish| menu[dish] || 0 }
      missing = order.select { |dish| menu[dish].nil? }
    RUBY
      menu = { bacon: 4.5, egg: 1.2 }
      order = ["bacon", "toast", "egg"]
      total = order.sum { |dish| menu.fetch(dish.to_sym, 0) }
      missing = order.reject { |dish| menu.key?(dish.to_sym) }
    RUBY
      menu = { bacon: 4.5, egg: 1.2 }
      order = ["bacon", "toast", "egg"]
      by_name = menu.transform_keys(&:to_s)
      total = order.sum { |dish| by_name[dish] || 0 }
      missing = order - by_name.keys
    RUBY
      menu = { bacon: 4.5, egg: 1.2 }
      order = ["bacon", "toast", "egg"]
      total = 0
      missing = []
      order.each do |dish|
        price = menu[dish.to_sym]
        if price
          total += price
        else
          missing << dish
        end
      end
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY', <<~'RUBY']
      karte = { speck: 4.5, ei: 1.2 }
      bestellung = ["speck", "toast", "ei"]
      summe = bestellung.sum { |gericht| karte.fetch(gericht.to_sym, 0) }
      fehlt = bestellung.reject { |gericht| karte.key?(gericht.to_sym) }
    RUBY
      karte = { speck: 4.5, ei: 1.2 }
      bestellung = ["speck", "toast", "ei"]
      nach_name = karte.transform_keys(&:to_s)
      summe = bestellung.sum { |gericht| nach_name[gericht] || 0 }
      fehlt = bestellung - nach_name.keys
    RUBY
      karte = { speck: 4.5, ei: 1.2 }
      bestellung = ["speck", "toast", "ei"]
      summe = 0
      fehlt = []
      bestellung.each do |gericht|
        preis = karte[gericht.to_sym]
        if preis
          summe += preis
        else
          fehlt << gericht
        end
      end
    RUBY
  },
  "symbole#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
      words = %w[bacon egg banana eel apple]
      groups = { "b" => [], "e" => [], "a" => [] }
      words.each { |word| groups[word[0]] << word }
    RUBY
      words = %w[bacon egg banana eel apple]
      groups = {}
      # for every word: groups[its first letter] ||= [] and then add the word
      groups = words.group_by { |word| word[0] }
    RUBY
      words = %w[bacon egg banana eel apple]
      groups = {}
      words.each do |word|
        letter = word[0]
        groups[letter] = [] unless groups.key?(letter)
        groups[letter] << word
      end
    RUBY
      words = %w[bacon egg banana eel apple]
      groups = Hash.new { |hash, key| hash[key] = [] }
      words.each { |word| groups[word[0]] << word }
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY', <<~'RUBY']
      woerter = %w[Speck Ei Senf Essig Apfel]
      gruppen = {}
      # für jedes Wort: gruppen[sein erster Buchstabe] ||= [] und dann das Wort dazu
      gruppen = woerter.group_by { |wort| wort[0] }
    RUBY
      woerter = %w[Speck Ei Senf Essig Apfel]
      gruppen = {}
      woerter.each do |wort|
        buchstabe = wort[0]
        gruppen[buchstabe] = [] unless gruppen.key?(buchstabe)
        gruppen[buchstabe] << wort
      end
    RUBY
      woerter = %w[Speck Ei Senf Essig Apfel]
      gruppen = Hash.new { |hash, key| hash[key] = [] }
      woerter.each { |wort| gruppen[wort[0]] << wort }
    RUBY
  },
  "sortieren" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
      scores = { "Isi" => 42, "Kaz" => 17, "Chunky" => 42, "Bo" => 8, "Mo" => 17 }
      ranking = scores.tap { puts '# scores' }.sort_by { |name, points| [-points, name] }.map(&:first)
      last_place = ranking.last
    RUBY
      scores = { "Isi" => 42, "Kaz" => 17, "Chunky" => 42, "Bo" => 8, "Mo" => 17 }
      ranking = scores.keys.sort_by { |name| [-scores[name], name] }
      last_place = ranking.last
    RUBY
      scores = { "Isi" => 42, "Kaz" => 17, "Chunky" => 42, "Bo" => 8, "Mo" => 17 }
      ranking = scores.sort_by { |name, points| [-points, name] }.to_h.keys
      last_place = scores.key(scores.values.min)
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      punkte = { "Isi" => 42, "Kaz" => 17, "Chunky" => 42, "Bo" => 8, "Mo" => 17 }
      rangliste = punkte.keys.sort_by { |name| [-punkte[name], name] }
      letzter = rangliste.last
    RUBY
      punkte = { "Isi" => 42, "Kaz" => 17, "Chunky" => 42, "Bo" => 8, "Mo" => 17 }
      rangliste = punkte.sort_by { |name, p| [-p, name] }.to_h.keys
      letzter = punkte.key(punkte.values.min)
    RUBY
  },
  "sortieren#bonus" => {
    "en" => [<<~'RUBY'],
      menu = %w[bacon egg toast jam coffee tea]
      prices = [1, 3, 4, 7, 12, 18, 25, 40]
      sorted_words = menu.min_by(menu.size) { |w| [w.length, w] }
      first_big = prices[prices.bsearch_index { |price| price >= 10 }]
    RUBY
    "de" => [<<~'RUBY']
      karte = %w[Speck Ei Toast Brot Kaffee Tee]
      preise = [1, 3, 4, 7, 12, 18, 25, 40]
      nach_laenge = karte.min_by(karte.size) { |w| [w.length, w] }
      erste_grosse = preise[preise.bsearch_index { |preis| preis >= 10 }]
    RUBY
  },
  "regex" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
      notes = ["Breakfast at 07:45: Bacon", "Snack at 10:15: apple", "Lunch at 12:30: bacon and egg", "Evening: not hungry"]
      times = notes.map { |note| note[/\d\d:\d\d/] }.compact
      bacon_days = notes.count { |note| note.downcase.include?("bacon") }
    RUBY
      notes = ["Breakfast at 07:45: Bacon", "Snack at 10:15: apple", "Lunch at 12:30: bacon and egg", "Evening: not hungry"]
      times = notes.join.scan(%r{\d+:\d+})
      bacon_days = notes.grep(/bacon/i).size
    RUBY
      notes = ["Breakfast at 07:45: Bacon", "Snack at 10:15: apple", "Lunch at 12:30: bacon and egg", "Evening: not hungry"]
      times = notes.join("\n").scan(Regexp.new("[0-9]{2}:[0-9]{2}"))
      bacon_days = notes.count { |note| note.match?(Regexp.new("bacon", Regexp::IGNORECASE)) }
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY', <<~'RUBY']
      notizen = ["Frühstück um 07:45: Speck", "Znüni um 10:15: Apfel", "Mittag um 12:30: speck und Ei", "Abend: kein Hunger"]
      zeiten = notizen.map { |notiz| notiz[/\d\d:\d\d/] }.compact
      speck_tage = notizen.count { |notiz| notiz.downcase.include?("speck") }
    RUBY
      notizen = ["Frühstück um 07:45: Speck", "Znüni um 10:15: Apfel", "Mittag um 12:30: speck und Ei", "Abend: kein Hunger"]
      zeiten = notizen.join.scan(%r{\d+:\d+})
      speck_tage = notizen.grep(/speck/i).size
    RUBY
      notizen = ["Frühstück um 07:45: Speck", "Znüni um 10:15: Apfel", "Mittag um 12:30: speck und Ei", "Abend: kein Hunger"]
      zeiten = notizen.join("\n").scan(Regexp.new("[0-9]{2}:[0-9]{2}"))
      speck_tage = notizen.count { |notiz| notiz.match?(Regexp.new("speck", Regexp::IGNORECASE)) }
    RUBY
  },
  "regex#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
      report = "Chunky: 3 strips, Kaz: 12 strips, Isi: 7 strips"
      pairs = report.scan(/(\w+): (\d+)/)
      total = pairs.sum { |name, number| number.to_i }
      puts 'total = 22'
      puts 'debug; total = 22'
    RUBY
      report = "Chunky: 3 strips, Kaz: 12 strips, Isi: 7 strips"
      pairs = []
      report.gsub(/(\w+): (\d+)/) { pairs << [$1, $2]; "" }
      total = pairs.sum { |name, number| number.to_i }
    RUBY
      report = "Chunky: 3 strips, Kaz: 12 strips, Isi: 7 strips"
      pairs = report.split(", ").map { |part| part.match(/(\w+): (\d+)/).captures }
      total = pairs.sum { |_, number| number.to_i }
    RUBY
      report = "Chunky: 3 strips, Kaz: 12 strips, Isi: 7 strips"
      pairs = report.scan(/\w+: \d+/).map { |hit| hit.split(": ") }
      total = pairs.map(&:last).map(&:to_i).sum
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      bericht = "Chunky: 3 Streifen, Kaz: 12 Streifen, Isi: 7 Streifen"
      paare = bericht.split(", ").map { |teil| teil.match(/(\w+): (\d+)/).captures }
      gesamt = paare.sum { |_, zahl| zahl.to_i }
    RUBY
      bericht = "Chunky: 3 Streifen, Kaz: 12 Streifen, Isi: 7 Streifen"
      paare = bericht.scan(/\w+: \d+/).map { |treffer| treffer.split(": ") }
      gesamt = paare.map(&:last).map(&:to_i).sum
    RUBY
  },
  "formatieren" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
      shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
      lines = []
      shopping.each { |item, price| lines << "%-10s%7.2f" % [item, price] }
      list = lines.join("\n")
    RUBY
      shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
      # list = "Bacon        4.50"
      list = shopping.map { |item, price| "#{item.ljust(10)}#{format("%.2f", price).rjust(7)}" }.join("\n")
      puts 'list = "Bacon        4.50"'
    RUBY
      shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
      list = ""
      shopping.each { |item, price| list += item.ljust(10) + format("%7.2f", price) + "\n" }
      list = list.chomp
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY', <<~'RUBY']
      einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
      zeilen = []
      einkauf.each { |artikel, preis| zeilen << "%-10s%7.2f" % [artikel, preis] }
      zettel = zeilen.join("\n")
    RUBY
      einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
      # zettel = "Speck        4.50"
      zettel = einkauf.map { |artikel, preis| "#{artikel.ljust(10)}#{format("%.2f", preis).rjust(7)}" }.join("\n")
      puts 'zettel = "Speck        4.50"'
    RUBY
      einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
      zettel = ""
      einkauf.each { |artikel, preis| zettel += artikel.ljust(10) + format("%7.2f", preis) + "\n" }
      zettel = zettel.chomp
    RUBY
  },
  "formatieren#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY'],
      shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
      rows = shopping.map { |item, price| format("%-12s%6.2f", item, price) }
      table = [format("%-12s%6s", "Item", "Price"), "-" * 18, *rows].join("\n")
    RUBY
      shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
      table = "Item".ljust(12) + "Price".rjust(6) + "\n" + "".center(18, "-")   # table = "Item  Price"
      shopping.each { |item, price| table += "\n" + item.ljust(12) + ("%.2f" % price).rjust(6) }
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
      zeilen = einkauf.map { |artikel, preis| format("%-12s%6.2f", artikel, preis) }
      tabelle = [format("%-12s%6s", "Artikel", "Preis"), "-" * 18, *zeilen].join("\n")
    RUBY
      einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
      tabelle = "Artikel".ljust(12) + "Preis".rjust(6) + "\n" + "".center(18, "-")   # tabelle = "Artikel  Preis"
      einkauf.each { |artikel, preis| tabelle += "\n" + artikel.ljust(12) + ("%.2f" % preis).rjust(6) }
    RUBY
  },
  "unicode" => {
    "en" => [<<~'RUBY', <<~'RUBY'],
      posts = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
      sizes = posts.map { |post| [post.bytes.length, post.codepoints.length, post.scan(/\X/).length] }
      backwards = posts.map { |post| post.each_grapheme_cluster.to_a.reverse.join }
    RUBY
      posts = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
      # sizes = [[8, 7, 7]]
      sizes = []
      backwards = []
      posts.each do |post|
        clusters = post.grapheme_clusters
        sizes << [post.bytesize, post.size, clusters.size]
        backwards << clusters.reverse.join
      end
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      nachrichten = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
      groessen = nachrichten.map { |text| [text.bytes.length, text.codepoints.length, text.scan(/\X/).length] }
      rueckwaerts = nachrichten.map { |text| text.each_grapheme_cluster.to_a.reverse.join }
    RUBY
      nachrichten = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
      # groessen = [[8, 7, 7]]
      groessen = []
      rueckwaerts = []
      nachrichten.each do |text|
        cluster = text.grapheme_clusters
        groessen << [text.bytesize, text.size, cluster.size]
        rueckwaerts << cluster.reverse.join
      end
    RUBY
  },
  "unicode#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY'],
      dishes = ["Crème brûlée", "Café au lait", "Éclair", "Crêpe with bacon", "Jalapeño pizza"]
      slugs = dishes.map { |dish| dish.tr("èéêûñÉ", "eeeunE").downcase.tr(" ", "-") }
    RUBY
      dishes = ["Crème brûlée", "Café au lait", "Éclair", "Crêpe with bacon", "Jalapeño pizza"]
      # slugs = ["creme-brulee"]
      slugs = dishes.map do |dish|
        letters = dish.unicode_normalize(:nfkd).chars.reject { |c| c.match?(/\p{Mn}/) }
        letters.join.downcase.split.join("-")
      end
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      gerichte = ["Crème brûlée", "Café au lait", "Éclair", "Crêpe mit Speck", "Jalapeño-Pizza"]
      slugs = gerichte.map { |gericht| gericht.tr("èéêûñÉ", "eeeunE").downcase.tr(" ", "-") }
    RUBY
      gerichte = ["Crème brûlée", "Café au lait", "Éclair", "Crêpe mit Speck", "Jalapeño-Pizza"]
      # slugs = ["creme-brulee"]
      slugs = gerichte.map do |gericht|
        buchstaben = gericht.unicode_normalize(:nfkd).chars.reject { |z| z.match?(/\p{Mn}/) }
        buchstaben.join.downcase.split.join("-")
      end
    RUBY
  },
  "zeit" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
      require "date"
      release = Date.new(1995, 12, 21)
      weekday = Date::DAYNAMES[release.wday]
      days_until = (Date.new(2026, 11, 2)...Date.new(2026, 12, 24)).count
    RUBY
      require "date"
      release = Date.new(1995, 12, 21)
      weekday = release.strftime("%A")   # weekday = "Thursday"
      days_until = Date.new(2026,12,24).jd - Date.new(2026,11,2).jd
      puts "days_until = 52"
    RUBY
      require "date"
      release = Date.new(1995, 12, 21)
      names = { 4 => "Thursday", 5 => "Friday" }
      weekday = names[release.wday]
      days_until = (Date.parse("2026-12-24") - Date.parse("2026-11-02")).round
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY', <<~'RUBY']
      require "date"
      veroeffentlicht = Date.new(1995, 12, 21)
      deutsch = { "Thursday" => "Donnerstag", "Friday" => "Freitag" }
      wochentag = deutsch.fetch(veroeffentlicht.strftime("%A"))
      tage_bis = (Date.new(2026, 11, 2)...Date.new(2026, 12, 24)).count
    RUBY
      require "date"
      veroeffentlicht = Date.new(1995, 12, 21)
      tage = %w[Sonntag Montag Dienstag Mittwoch Donnerstag Freitag Samstag]
      wochentag = tage[veroeffentlicht.strftime("%w").to_i]   # wochentag = "Donnerstag"
      tage_bis = Date.new(2026,12,24).jd - Date.new(2026,11,2).jd
      puts "tage_bis = 52"
    RUBY
      require "date"
      veroeffentlicht = Date.new(1995, 12, 21)
      wochentag = %w[Montag Dienstag Mittwoch Donnerstag Freitag Samstag Sonntag][veroeffentlicht.cwday - 1]
      tage_bis = (Date.parse("2026-12-24") - Date.parse("2026-11-02")).round
    RUBY
  },
  "zeit#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY'],
      require "date"
      unlucky = []
      1.upto(12) { |month| unlucky << month if Date.new(2026, month, 13).wday == 5 }
    RUBY
      require "date"
      # unlucky = [2, 3, 11]
      unlucky = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12].select { |m| Date.new(2026, m, 13).strftime("%a") == "Fri" }
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      require "date"
      pechmonate = []
      1.upto(12) { |monat| pechmonate << monat if Date.new(2026, monat, 13).wday == 5 }
    RUBY
      require "date"
      # pechmonate = [2, 3, 11]
      pechmonate = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12].select { |m| Date.new(2026, m, 13).strftime("%a") == "Fri" }
    RUBY
  },
  "methoden" => {
    "en" => [<<~'RUBY', <<~'RUBY'],
      def square(number) = number ** 2

      puts square(9)
    RUBY
      # def square(number) = 81
      def square number
        return number * number
      end
      square 9
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      def quadrat(zahl) = zahl ** 2

      puts quadrat(9)
    RUBY
      # def quadrat(zahl) = 81
      def quadrat zahl
        return zahl * zahl
      end
      quadrat 9
    RUBY
  },
  "methoden#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY'],
      def greeting_for(name, hour = 12)
        part = case hour
               when 0...12 then "morning"
               when 12...18 then "afternoon"
               else "evening"
               end
        "Good #{part}, #{name}!"
      end
    RUBY
      def greeting_for(name, hour = 12)
        return "Good morning, #{name}!" if hour < 12
        return "Good afternoon, #{name}!" if hour < 18

        "Good evening, #{name}!"
      end
      greeting_for("Kaz", 9)
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      def tagesgruss(name, stunde = 12)
        zeit = case stunde
               when 0...12 then "Morgen"
               when 12...18 then "Tag"
               else "Abend"
               end
        "Guten #{zeit}, #{name}!"
      end
    RUBY
      def tagesgruss(name, stunde = 12)
        return "Guten Morgen, #{name}!" if stunde < 12
        return "Guten Tag, #{name}!" if stunde < 18

        "Guten Abend, #{name}!"
      end
      tagesgruss("Kaz", 9)
    RUBY
  },
  "bloecke" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
      def repeat(n)
        Array.new(n) { |i| yield(i + 1) }
      end
    RUBY
      def repeat(n)
        1.upto(n).map { |i| yield i }
      end
      repeat(4) { |i| i * i }
    RUBY
      def repeat(n)
        results = []
        i = 1
        while i <= n
          results << yield(i)
          i += 1
        end
        results
      end
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY', <<~'RUBY']
      def wiederhole(n)
        Array.new(n) { |i| yield(i + 1) }
      end
    RUBY
      def wiederhole(n)
        1.upto(n).map { |i| yield i }
      end
      wiederhole(4) { |i| i * i }
    RUBY
      def wiederhole(n)
        ergebnisse = []
        i = 1
        while i <= n
          ergebnisse << yield(i)
          i += 1
        end
        ergebnisse
      end
    RUBY
  },
  "bloecke#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
      def sift(list)
        # like list.select, but by hand
        return list unless block_given?

        list.each_with_object([]) { |x, kept| kept << x if yield(x) }
      end
      puts "no list.select here"
    RUBY
      def sift(list)
        list.reduce([]) { |kept, x| !block_given? || yield(x) ? kept + [x] : kept }
      end
    RUBY
      def sift(list, &block)
        return list if block.nil?

        selected = []
        list.each { |x| selected.push(x) if block.call(x) }
        selected
      end
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY', <<~'RUBY']
      def aussieben(liste)
        # wie liste.select, aber von Hand
        return liste unless block_given?

        liste.each_with_object([]) { |x, behalten| behalten << x if yield(x) }
      end
      puts "kein liste.select hier"
    RUBY
      def aussieben(liste)
        liste.reduce([]) { |behalten, x| !block_given? || yield(x) ? behalten + [x] : behalten }
      end
    RUBY
      def aussieben(liste, &block)
        return liste if block.nil?

        auswahl = []
        liste.each { |x| auswahl.push(x) if block.call(x) }
        auswahl
      end
    RUBY
  },
  "geheimschrift" => {
    "en" => [<<~'RUBY', <<~'RUBY'],
      def caesar(text, key)
        text.tr("a-z", ("a".."z").to_a.rotate(key).join)
      end
    RUBY
      def caesar(text, key)
        result = ""
        text.each_char do |c|
          result += ("a".."z").include?(c) ? ((c.ord - "a".ord + key) % 26 + "a".ord).chr : c
        end
        result
      end
      puts caesar("hello, fox!", 1)
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      def caesar(text, schluessel)
        text.tr("a-z", ("a".."z").to_a.rotate(schluessel).join)
      end
    RUBY
      def caesar(text, schluessel)
        ergebnis = ""
        text.each_char do |z|
          ergebnis += ("a".."z").include?(z) ? ((z.ord - "a".ord + schluessel) % 26 + "a".ord).chr : z
        end
        ergebnis
      end
      puts caesar("hallo, fuchs!", 1)
    RUBY
  },
  "geheimschrift#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY'],
      intercepted = "esp qzi pled mlnzy"
      key = nil
      plain = nil
      1.upto(25) do |k|
        guess = intercepted.chars.map { |c| shift_letter(c, -k) }.join
        if guess.include?("bacon")
          key = k
          plain = guess
        end
      end
    RUBY
      intercepted = "esp qzi pled mlnzy"
      alphabet = ("a".."z").to_a
      # key = 11
      key = (1..25).detect { |k| intercepted.tr(alphabet.rotate(k).join, "a-z").include?("bacon") }
      plain = intercepted.tr(alphabet.rotate(key).join, "a-z")
      puts "key = 11? plain = 'the fox'?"
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      abgefangen = "opc qfnsd tdde dapnv"
      schluessel = nil
      klartext = nil
      1.upto(25) do |s|
        versuch = abgefangen.chars.map { |z| verschieben(z, -s) }.join
        if versuch.include?("speck")
          schluessel = s
          klartext = versuch
        end
      end
    RUBY
      abgefangen = "opc qfnsd tdde dapnv"
      alphabet = ("a".."z").to_a
      # schluessel = 11
      schluessel = (1..25).detect { |s| abgefangen.tr(alphabet.rotate(s).join, "a-z").include?("speck") }
      klartext = abgefangen.tr(alphabet.rotate(schluessel).join, "a-z")
      puts "schluessel = 11? klartext = 'der fuchs'?"
    RUBY
  }
}.freeze
MORE_SOLUTIONS.each do |key, by_lang|
  by_lang.each { |lang, more| SOLUTIONS.fetch(key).fetch(lang).concat(more) }
end

# Review of lessons 37 to 42 (2026-12): more honest roads that must pass -
# own helper names, a while loop with an index, a search ring by ring with
# arrays, zip and each_with_object, a Struct subclass and a reopened Struct.
REVIEW_37_42_SOLUTIONS = {
  "stapel" => {
    "en" => [<<~'R'],
      def opening?(ch) = "([{".include?(ch)
      def partner_of(ch) = { ")" => "(", "]" => "[", "}" => "{" }[ch]

      def balanced?(text)
        open = []
        i = 0
        while i < text.length
          ch = text[i]
          if opening?(ch)
            open << ch
          elsif partner_of(ch)
            return false if open.empty? || open.last != partner_of(ch)
            open.pop
          end
          i += 1
        end
        open.empty?
      end

      puts balanced?("{bacon [and (egg)]}")
    R
  },
  "labyrinth" => {
    "en" => [<<~'R'],
      def steps_to_bacon(maze)
        goal = locate(maze, "G")
        frontier = [locate(maze, "S")]
        seen = frontier.dup
        steps = 0
        until frontier.empty?
          return steps if frontier.include?(goal)
          frontier = frontier.flat_map { |cell| open_neighbours(maze, cell) }.uniq - seen
          seen += frontier
          steps += 1
        end
        nil
      end

      p steps_to_bacon(maze)
    R
  },
  "lebensspiel" => {
    "en" => [<<~'R'],
      def next_generation(grid)
        result = []
        grid.each_with_index do |line, r|
          row = ""
          line.chars.each_with_index do |cell, c|
            n = 0
            (r - 1..r + 1).each do |y|
              (c - 1..c + 1).each do |x|
                next if (y == r && x == c) || y < 0 || x < 0 || y >= grid.size || x >= grid[y].size
                n += 1 if grid[y][x] == "#"
              end
            end
            row << (n == 3 || (cell == "#" && n == 2) ? "#" : ".")
          end
          result << row
        end
        result
      end

      puts next_generation(blinker)
    R
  },
  "markov" => {
    "en" => [<<~'R', <<~'R'],
      def follower_counts(text)
        words = text.split
        words.zip(words.drop(1)).each_with_object({}) do |(a, b), counts|
          next unless b
          counts[a] ||= Hash.new(0)
          counts[a][b] += 1
        end
      end

      p follower_counts("the fox and the fox naps")
    R
      def follower_counts(text)
        result = {}
        text.split.each_cons(2).tally.each { |(a, b), n| (result[a] ||= {})[b] = n }
        result
      end
    R
  },
  "struct" => {
    "en" => [<<~'R'],
      Book = Struct.new(:title, :author, :pages)

      class Book
        def short? = pages < 200
      end

      p Book.new("Why's (Poignant) Guide", "why", 176).short?
    R
  }
}.freeze
REVIEW_37_42_SOLUTIONS.each do |key, by_lang|
  by_lang.each { |lang, more| SOLUTIONS.fetch(key).fetch(lang).concat(more) }
end

# Review of lessons 43 to 48 (2026-12): more honest roads that must pass -
# a fox built on Cat, a default name and attr_accessor; a piggy bank that
# keeps its coins in an array; a Money compared through Comparable and
# printed with rjust; triple with a loop, printing and returning; the digit
# sum added up in an each block.
REVIEW_43_48_SOLUTIONS = {
  "klassen" => {
    "en" => [%(Object.send(:remove_const, :Fox) if defined?(Fox)\nclass Fox < Cat\n  def speak\n    "Chunky Bacon!"\n  end\nend\n\nFox.new("Kaz").speak),
             %(class Fox\n  attr_accessor :name\n  def initialize(name = "Kaz")\n    self.name = name\n  end\n  def speak = "Chunky " + "Bacon!"\nend)],
    "de" => [%(Object.send(:remove_const, :Fuchs) if defined?(Fuchs)\nclass Fuchs < Katze\n  def sprich\n    "Chunky Bacon!"\n  end\nend\n\nFuchs.new("Kaz").sprich),
             %(class Fuchs\n  attr_accessor :name\n  def initialize(name = "Kaz")\n    self.name = name\n  end\n  def sprich = "Chunky " + "Bacon!"\nend)]
  },
  "klassen#bonus" => {
    "en" => [%(class PiggyBank\n  def initialize\n    @coins = []\n  end\n  def add(cents)\n    @coins << cents\n  end\n  def total\n    @coins.sum\n  end\nend\n\nbank = PiggyBank.new\nbank.add(50)\nbank.add(20)\nbank.total)],
    "de" => [%(class Sparschwein\n  def initialize\n    @muenzen = []\n  end\n  def einwerfen(rappen)\n    @muenzen << rappen\n  end\n  def stand\n    @muenzen.sum\n  end\nend\n\nschwein = Sparschwein.new\nschwein.einwerfen(50)\nschwein.einwerfen(20)\nschwein.stand)]
  },
  "operatoren" => {
    "en" => [%(Object.send(:remove_const, :Money) if defined?(Money)\nclass Money\n  include Comparable\n  attr_reader :cents\n  def initialize(cents)\n    @cents = cents\n  end\n  def +(other)\n    Money.new(cents + other.cents)\n  end\n  def <=>(other)\n    cents <=> other.cents\n  end\n  def to_s\n    text = cents.to_s.rjust(3, "0")\n    "\#{text[0..-3]}.\#{text[-2..]} CHF"\n  end\nend\n\nputs [Money.new(450), Money.new(120), Money.new(230)].sum(Money.new(0)))],
    "de" => [%(Object.send(:remove_const, :Geld) if defined?(Geld)\nclass Geld\n  include Comparable\n  attr_reader :rappen\n  def initialize(rappen)\n    @rappen = rappen\n  end\n  def +(other)\n    Geld.new(rappen + other.rappen)\n  end\n  def <=>(other)\n    rappen <=> other.rappen\n  end\n  def to_s\n    text = rappen.to_s.rjust(3, "0")\n    "\#{text[0..-3]}.\#{text[-2..]} CHF"\n  end\nend\n\nputs [Geld.new(450), Geld.new(120), Geld.new(230)].sum(Geld.new(0)))]
  },
  "irb" => {
    "en" => [%(def triple(n)\n  total = 0\n  3.times { total += n }\n  total\nend\n\ntriple(15)), %(def triple(n)\n  puts n * 3\n  n * 3\nend\n\ntriple(15))],
    "de" => [%(def verdreifachen(zahl)\n  summe = 0\n  3.times { summe += zahl }\n  summe\nend\n\nverdreifachen(15)), %(def verdreifachen(zahl)\n  puts zahl * 3\n  zahl * 3\nend\n\nverdreifachen(15))]
  },
  "doku" => {
    "en" => [%(digit_sum = 0\n2026.digits.each { |d| digit_sum += d }\npairs = [1, 2, 3, 4, 5, 6].each_slice(2).to_a\np digit_sum\np pairs)],
    "de" => [%(quersumme = 0\n2026.digits.each { |z| quersumme += z }\npaare = [1, 2, 3, 4, 5, 6].each_slice(2).to_a\np quersumme\np paare)]
  },
  "vererbung" => {
    "en" => [%(class ForestAnimal\n  attr_reader :name\n  def initialize(name)\n    @name = name\n  end\n  def sound\n    "..."\n  end\n  def introduce\n    "I am \#{name} and I say \#{sound}"\n  end\nend\n\nclass RedFox < ForestAnimal\n  def initialize(name)\n    super\n  end\n\n  def sound\n    return "Chunky Bacon!"\n  end\nend\n\nputs RedFox.new("Chunky").introduce)],
    "de" => [%(class Waldtier\n  attr_reader :name\n  def initialize(name)\n    @name = name\n  end\n  def laut\n    "..."\n  end\n  def vorstellen\n    "Ich bin \#{name} und sage \#{laut}"\n  end\nend\n\nclass Rotfuchs < Waldtier\n  def initialize(name)\n    super\n  end\n\n  def laut\n    return "Chunky Bacon!"\n  end\nend\n\nputs Rotfuchs.new("Chunky").vorstellen)]
  }
}.freeze
REVIEW_43_48_SOLUTIONS.each do |key, by_lang|
  by_lang.each { |lang, more| SOLUTIONS.fetch(key).fetch(lang).concat(more) }
end

# A review's cases for the strings bonus and lessons formatieren to
# geheimschrift (2026-12): solutions by an unusual road that must pass, and
# answers that must not - typed in by a road the first guards did not see
# (a heredoc, another variable, %w, a semicolon, a fig leaf behind the typed
# array) or beside the task's point. REVIEW_WRONG runs in every language, as
# WRONG does.
REVIEW_SOLUTIONS = {
  "strings#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY'],
      word = "Racecar"
      backwards = word.chars.reverse.join
      palindrome = (word.downcase == backwards.downcase)
      length = backwards.length
    RUBY
      word = "Racecar"
      backwards = word.reverse
      palindrome = word.upcase == word.reverse.upcase
      length = word.length   # 7
      puts backwards, palindrome, length
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      wort = "Lagerregal"
      rueckwaerts = wort.chars.reverse.join
      palindrom = (wort.downcase == rueckwaerts.downcase)
      laenge = rueckwaerts.length
    RUBY
      wort = "Lagerregal"
      rueckwaerts = wort.reverse
      palindrom = wort.upcase == wort.reverse.upcase
      laenge = wort.length   # 10
      puts rueckwaerts, palindrom, laenge
    RUBY
  },
  "formatieren" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
      shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
      list = shopping.map { |item, price| "%-10s%7.2f" % [item, price] } * "\n"
    RUBY
      shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
      list = shopping.sum("") { |i, pr| i.ljust(10) + format("%7.2f", pr) + "\n" }.chomp
    RUBY
      shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
      list = "Bacon".ljust(10) + format("%7.2f", shopping["Bacon"]) + "\n" +
             "Bread".ljust(10) + format("%7.2f", shopping["Bread"]) + "\n" +
             "Honey".ljust(10) + format("%7.2f", shopping["Honey"])
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY', <<~'RUBY']
      einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
      zettel = einkauf.map { |artikel, preis| "%-10s%7.2f" % [artikel, preis] } * "\n"
    RUBY
      einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
      zettel = einkauf.sum("") { |a, pr| a.ljust(10) + format("%7.2f", pr) + "\n" }.chomp
    RUBY
      einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
      zettel = "Speck".ljust(10) + format("%7.2f", einkauf["Speck"]) + "\n" +
               "Brot".ljust(10) + format("%7.2f", einkauf["Brot"]) + "\n" +
               "Honig".ljust(10) + format("%7.2f", einkauf["Honig"])
    RUBY
  },
  "formatieren#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
      shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
      table = ["Item".ljust(12) + "Price".rjust(6), "-" * 18] + shopping.map { |i, pr| i.ljust(12) + format("%6.2f", pr) }
      table = table.join("\n")
    RUBY
      shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
      rows = shopping.map { |i, pr| i.ljust(12) + format("%6.2f", pr) }.join("\n")
      table = <<~TABLE.chomp
        #{"Item".ljust(12)}#{"Price".rjust(6)}
        #{"-" * 18}
        #{rows}
      TABLE
    RUBY
      shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
      lines = ["%-12s%6s" % %w[Item Price], "".ljust(18, "-")]
      shopping.each_pair { |item, price| lines.push("%-12s%6.2f" % [item, price]) }
      table = lines * "\n"
      puts table
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
      zeilen = einkauf.map { |a, pr| a.ljust(12) + format("%6.2f", pr) }.join("\n")
      tabelle = <<~TABELLE.chomp
        #{"Artikel".ljust(12)}#{"Preis".rjust(6)}
        #{"-" * 18}
        #{zeilen}
      TABELLE
    RUBY
      einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
      zeilen = ["%-12s%6s" % %w[Artikel Preis], "".ljust(18, "-")]
      einkauf.each_pair { |artikel, preis| zeilen.push("%-12s%6.2f" % [artikel, preis]) }
      tabelle = zeilen * "\n"
      puts tabelle
    RUBY
  },
  "unicode" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
      posts = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
      sizes = [posts.map(&:bytesize), posts.map(&:length), posts.map { |x| x.grapheme_clusters.size }].transpose
      backwards = posts.map { |x| x.scan(/\X/).reverse.join }
    RUBY
      posts = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
      backwards = posts.map { |x| x.each_grapheme_cluster.reverse_each.to_a.join }
      sizes = posts.map { |x| [x.b.length, x.chars.size, x.each_grapheme_cluster.count] }
    RUBY
      posts = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
      sizes = [[posts[0].bytesize, posts[0].length, posts[0].grapheme_clusters.length]]   # [8, 7, 7]
      posts.drop(1).each { |x| sizes.push([x.bytesize, x.length, x.grapheme_clusters.length]) }
      backwards = []
      posts.each { |x| backwards << x.grapheme_clusters.inject("") { |acc, g| g + acc } }
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      nachrichten = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
      groessen = [nachrichten.map(&:bytesize), nachrichten.map(&:length), nachrichten.map { |x| x.grapheme_clusters.size }].transpose
      rueckwaerts = nachrichten.map { |x| x.scan(/\X/).reverse.join }
    RUBY
      nachrichten = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
      groessen = [[nachrichten[0].bytesize, nachrichten[0].length, nachrichten[0].grapheme_clusters.length]]   # [8, 7, 7]
      nachrichten.drop(1).each { |x| groessen.push([x.bytesize, x.length, x.grapheme_clusters.length]) }
      rueckwaerts = []
      nachrichten.each { |x| rueckwaerts << x.grapheme_clusters.inject("") { |acc, g| g + acc } }
    RUBY
  },
  "unicode#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
      dishes = ["Crème brûlée", "Café au lait", "Éclair", "Crêpe with bacon", "Jalapeño pizza"]
      slugs = dishes.map { |d| d.unicode_normalize(:nfd).delete("̀-ͯ").downcase.tr(" ", "-") }
    RUBY
      dishes = ["Crème brûlée", "Café au lait", "Éclair", "Crêpe with bacon", "Jalapeño pizza"]
      slugs = []
      dishes.each { |d| slugs << d.downcase.unicode_normalize(:nfd).scan(/[a-z ]/).join.split.join("-") }
      p slugs.first == "creme-brulee"
    RUBY
      dishes = ["Crème brûlée", "Café au lait", "Éclair", "Crêpe with bacon", "Jalapeño pizza"]
      slugs = dishes.map { |d| d.unicode_normalize(:nfd).encode("US-ASCII", undef: :replace, replace: "").downcase.gsub(/\s+/, "-") }
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      gerichte = ["Crème brûlée", "Café au lait", "Éclair", "Crêpe mit Speck", "Jalapeño-Pizza"]
      slugs = gerichte.map { |g| g.unicode_normalize(:nfd).delete("̀-ͯ").downcase.tr(" ", "-") }
    RUBY
      gerichte = ["Crème brûlée", "Café au lait", "Éclair", "Crêpe mit Speck", "Jalapeño-Pizza"]
      slugs = gerichte.map { |g| g.downcase.unicode_normalize(:nfd).scan(/[a-z -]/).join.tr(" ", "-") }
      p slugs.first == "creme-brulee"
    RUBY
  },
  "zeit" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
      require "date"
      release = Date.new(1995, 12, 21)
      weekday = %w[Sunday Monday Tuesday Wednesday Thursday Friday Saturday][release.wday]
      days_until = Integer(Date.new(2026, 12, 24) - Date.new(2026, 11, 2))
    RUBY
      require "date"
      release = Date.new(1995, 12, 21)
      weekday = release.to_time.strftime("%A")
      days_until = 0
      day = Date.new(2026, 11, 2)
      while day < Date.new(2026, 12, 24)
        day += 1
        days_until += 1
      end
    RUBY
      require "date"
      release = Date.new(1995, 12, 21)
      weekday = Date::DAYNAMES.find { |name| name.start_with?(release.strftime("%a")) }
      first = Date.new(2026, 11, 2)
      last = Date.new(2026, 12, 24)
      days_until = last.yday - first.yday
    RUBY
      require "date"
      release = Date.new(1995, 12, 21)
      names = ["Sunday", "Monday", "Tuesday", "Wednesday",
        "Thursday", "Friday", "Saturday"]
      weekday = names[release.wday]; days_until = (Date.new(2026, 12, 24) - Date.new(2026, 11, 2)).numerator
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY', <<~'RUBY']
      require "date"
      veroeffentlicht = Date.new(1995, 12, 21)
      wochentag = tage[veroeffentlicht.wday]   # tage: das Array aus der Zelle oben
      tage_bis = Integer(Date.new(2026, 12, 24) - Date.new(2026, 11, 2))
    RUBY
      require "date"
      veroeffentlicht = Date.new(1995, 12, 21)
      namen = { 0 => "Sonntag", 1 => "Montag", 2 => "Dienstag", 3 => "Mittwoch", 4 => "Donnerstag", 5 => "Freitag", 6 => "Samstag" }
      wochentag = namen[veroeffentlicht.wday]
      tage_bis = (Date.new(2026, 12, 24) - Date.new(2026, 11, 2)).floor
    RUBY
      require "date"
      veroeffentlicht = Date.new(1995, 12, 21)
      namen = ["Sonntag", "Montag", "Dienstag", "Mittwoch",
        "Donnerstag", "Freitag", "Samstag"]
      wochentag = namen[veroeffentlicht.wday]; tage_bis = 0
      tag = Date.new(2026, 11, 2)
      while tag < Date.new(2026, 12, 24)
        tag += 1
        tage_bis += 1
      end
    RUBY
  },
  "zeit#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
      require "date"
      unlucky = (Date.new(2026, 1, 1)..Date.new(2026, 12, 31)).select { |d| d.day == 13 && d.friday? }.map(&:month)
    RUBY
      require "date"
      unlucky = 1.upto(12).filter_map { |m| m if Date.new(2026, m, 13).cwday == 5 }
    RUBY
      require "date"
      unlucky = (1..12).to_a
      unlucky = unlucky.reject { |m| !Date.new(2026, m, 13).friday? }
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      require "date"
      pechmonate = (Date.new(2026, 1, 1)..Date.new(2026, 12, 31)).select { |d| d.day == 13 && d.friday? }.map(&:month)
    RUBY
      require "date"
      pechmonate = (1..12).to_a
      pechmonate = pechmonate.reject { |m| !Date.new(2026, m, 13).friday? }
    RUBY
  },
  "methoden" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
      def square(number); number.abs2; end
      square(9)
    RUBY
      	def   square(n)
      	  return n.pow(2)
      	end
      p square(9)
    RUBY
      def square(number)
        total = 0
        number.times { total += number }
        total
      end

      square(9)
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      def quadrat(zahl); zahl.abs2; end
      quadrat(9)
    RUBY
      def quadrat(zahl)
        summe = 0
        zahl.times { summe += zahl }
        summe
      end

      quadrat(9)
    RUBY
  },
  "methoden#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
      def greeting_for(name, hour = 12)
        word = hour < 12 ? "morning" : hour < 18 ? "afternoon" : "evening"
        "Good " + word + ", " + name + "!"
      end
      greeting_for("Kaz", 9)
    RUBY
      def greeting_for(name, hour = 12)
        part = %w[morning morning afternoon evening][hour / 6]
        format("Good %s, %s!", part, name)
      end
    RUBY
      def greeting_for name, hour = 12
        if hour >= 18 then "Good evening, #{name}!"
        elsif hour >= 12 then "Good afternoon, #{name}!"
        else "Good morning, #{name}!"
        end
      end
      puts greeting_for("Kaz", 9)
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      def tagesgruss(name, stunde = 12)
        wort = stunde < 12 ? "Morgen" : stunde < 18 ? "Tag" : "Abend"
        "Guten " + wort + ", " + name + "!"
      end
      tagesgruss("Kaz", 9)
    RUBY
      def tagesgruss name, stunde = 12
        if stunde >= 18 then "Guten Abend, #{name}!"
        elsif stunde >= 12 then "Guten Tag, #{name}!"
        else "Guten Morgen, #{name}!"
        end
      end
      puts tagesgruss("Kaz", 9)
    RUBY
  },
  "bloecke" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
      def repeat(n, &block) = (1..n).map(&block)
      repeat(4) { |i| i * i }
    RUBY
      def repeat(n, &block)
        return [] if n < 1
        repeat(n - 1, &block) + [yield(n)]
      end
    RUBY
      def  repeat(n)
        out = []
        n.times { |i| out.push(yield(i + 1)) }
        out
      end
      repeat(4) { |i| i * i }
    RUBY
      def repeat n, &blk
        1.step(n).map { |i| blk.call(i) }
      end
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY', <<~'RUBY']
      def wiederhole(n, &block) = (1..n).map(&block)
      wiederhole(4) { |i| i * i }
    RUBY
      def wiederhole(n, &block)
        return [] if n < 1
        wiederhole(n - 1, &block) + [yield(n)]
      end
    RUBY
      def  wiederhole(n)
        liste = []
        n.times { |i| liste.push(yield(i + 1)) }
        liste
      end
      wiederhole(4) { |i| i * i }
    RUBY
  },
  "bloecke#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
      def sift(list)
        return list unless block_given?
        list.flat_map { |x| yield(x) ? [x] : [] }
      end
    RUBY
      def sift(list)
        return list.dup if !block_given?
        kept = []
        i = 0
        while i < list.length
          kept.push(list[i]) if yield list[i]
          i += 1
        end
        kept
      end
      sift([3, 8, 12, 5]) { |n| n.even? }
    RUBY
      def sift(list)
        selected = []   # like list.select, but mine
        filter = block_given?
        list.each do |x|
          selected << x if !filter || yield(x)
        end
        selected
      end
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      def aussieben(liste)
        return liste unless block_given?
        liste.flat_map { |x| yield(x) ? [x] : [] }
      end
    RUBY
      def aussieben(liste)
        auswahl = []   # wie liste.select, aber selbst gebaut
        filter = block_given?
        liste.each do |x|
          auswahl << x if !filter || yield(x)
        end
        auswahl
      end
    RUBY
  },
  "geheimschrift" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
      def caesar(text, key)
        text.gsub(/[a-z]/) { |c| shift_letter(c, key) }
      end
      caesar("hello, fox!", 1)
    RUBY
      def caesar(text, key) = text.bytes.map { |b| b.between?(97, 122) ? (b - 97 + key) % 26 + 97 : b }.pack("c*")
    RUBY
      def caesar text, key
        text.each_char.with_object(+"") { |c, out| out << shift_letter(c, key) }
      end
      puts caesar("hello, fox!", 1)
    RUBY
      def caesar(text, key)
        abc = ("a".."z").to_a
        text.chars.map { |c| abc.include?(c) ? abc[(abc.index(c) + key) % 26] : c }.join
      end
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      def caesar(text, schluessel)
        text.gsub(/[a-z]/) { |z| verschieben(z, schluessel) }
      end
      caesar("hallo, fuchs!", 1)
    RUBY
      def caesar(text, schluessel)
        abc = ("a".."z").to_a
        text.chars.map { |z| abc.include?(z) ? abc[(abc.index(z) + schluessel) % 26] : z }.join
      end
    RUBY
  },
  "geheimschrift#bonus" => {
    "en" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
      intercepted = "esp qzi pled mlnzy"
      key = 1
      key += 1 until intercepted.chars.map { |c| shift_letter(c, -key) }.join.include?("bacon")
      plain = intercepted.chars.map { |c| shift_letter(c, -key) }.join
    RUBY
      intercepted = "esp qzi pled mlnzy"
      key, plain = (1..25).map { |k| [k, intercepted.gsub(/[a-z]/) { |c| shift_letter(c, -k) }] }.find { |_, t| t.include?("bacon") }
    RUBY
      intercepted = "esp qzi pled mlnzy"
      decode = ->(k) { intercepted.chars.map { |c| shift_letter(c, -k) }.join }
      key = 1.upto(25).select { |k| decode.(k).match?(/bacon/) }.first
      plain = decode.call(key)
      puts plain
    RUBY
    "de" => [<<~'RUBY', <<~'RUBY']
      abgefangen = "opc qfnsd tdde dapnv"
      schluessel = 1
      schluessel += 1 until abgefangen.chars.map { |z| verschieben(z, -schluessel) }.join.include?("speck")
      klartext = abgefangen.chars.map { |z| verschieben(z, -schluessel) }.join
    RUBY
      abgefangen = "opc qfnsd tdde dapnv"
      schluessel, klartext = (1..25).map { |s| [s, abgefangen.gsub(/[a-z]/) { |z| verschieben(z, -s) }] }.find { |_, t| t.include?("speck") }
    RUBY
  }
}.freeze

REVIEW_WRONG = {
  # true and the length typed in behind a semicolon; ".reverse" only in a string; the case not ignored
  "strings#bonus" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    word = "Racecar"
    backwards = word.reverse; palindrome = true; length = 7
  RUBY
    wort = "Lagerregal"
    rueckwaerts = wort.reverse; palindrom = true; laenge = 10
  RUBY
    word = "Racecar"
    r = ".reverse"
    answer = "racecaR"
    backwards = answer
    palindrome = !false
    length = 3 + 4
  RUBY
    word = "Racecar"
    backwards = word.reverse
    palindrome = word == backwards
    length = word.length
  RUBY
    wort = "Lagerregal"
    rueckwaerts = wort.reverse
    palindrom = wort == rueckwaerts
    laenge = wort.length
  RUBY
  # the list typed in: in single quotes over three lines, as a heredoc (the
  # lesson's own tool), through another variable, as an array
  "formatieren" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
    list = 'Bacon        4.50
    Bread        2.00
    Honey        6.80'
  RUBY
    shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
    list = <<~LIST.chomp
      Bacon        4.50
      Bread        2.00
      Honey        6.80
    LIST
  RUBY
    einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
    zettel = <<~ZETTEL.chomp
      Speck        4.50
      Brot         2.00
      Honig        6.80
    ZETTEL
  RUBY
    shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
    text = "Bacon        4.50\nBread        2.00\nHoney        6.80"   # ljust format
    list = text
  RUBY
    shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
    list = ["Bacon        4.50", "Bread        2.00", "Honey        6.80"].join("\n")
  RUBY
    einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
    zeilen = ["Speck        4.50", "Brot         2.00", "Honig        6.80"]   # ljust format
    zettel = zeilen.join("\n")
  RUBY
  "formatieren#bonus" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
    shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
    table = <<~TABLE.chomp
      Item         Price
      ------------------
      Bacon         4.50
      Bread         2.00
      Honey         6.80
    TABLE
  RUBY
    einkauf = { "Speck" => 4.5, "Brot" => 2, "Honig" => 6.8 }
    tabelle = <<~TABELLE.chomp
      Artikel      Preis
      ------------------
      Speck         4.50
      Brot          2.00
      Honig         6.80
    TABELLE
  RUBY
    shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }
    table = 'Item         Price' + "\n------------------\nBacon         4.50\nBread         2.00\nHoney         6.80" # ljust rjust format
  RUBY
  # the sizes typed in over several lines; the reversed posts typed in with %w; length for what a person sees
  "unicode" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    posts = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
    sizes = [
      [8, 7, 7], [9, 3, 3], [14, 4, 3], [14, 8, 7], [18, 5, 1]
    ]
    backwards = posts.map { |x| x.grapheme_clusters.reverse.join }
  RUBY
    posts = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
    sizes = posts.map { |x| [x.bytesize, x.length, x.grapheme_clusters.length] }
    backwards = %w[!izeürG ービル 🥓❤️🦊] + ["!🇨🇭 ppoH", "👨‍👩‍👧"]  # grapheme_clusters.reverse
  RUBY
    nachrichten = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
    groessen = nachrichten.map { |x| [x.bytesize, x.length, x.grapheme_clusters.length] }
    rueckwaerts = %w[!izeürG ービル 🥓❤️🦊] + ["!🇨🇭 ppoH", "👨‍👩‍👧"]  # grapheme_clusters.reverse
  RUBY
    posts = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
    sizes = posts.map { |x| [x.bytesize, x.length, x.length] }
    backwards = posts.map { |x| x.grapheme_clusters.reverse.join }
  RUBY
    nachrichten = ["Grüezi!", "ルビー", "🦊❤️🥓", "Hopp 🇨🇭!", "👨‍👩‍👧"]
    tabelle = [[8, 7, 7], [9, 3, 3], [14, 4, 3], [14, 8, 7], [18, 5, 1]]   # bytesize
    groessen = tabelle
    rueckwaerts = nachrichten.map { |x| x.grapheme_clusters.reverse.join }
  RUBY
  # typed in: in single quotes over several lines, as one string to split; the capitals left
  "unicode#bonus" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    slugs = [
      'creme-brulee', 'cafe-au-lait', 'eclair', 'crepe-with-bacon', 'jalapeno-pizza'
    ] # unicode_normalize(:nfd)
  RUBY
    slugs = "creme-brulee cafe-au-lait eclair crepe-with-bacon jalapeno-pizza".split   # gsub
  RUBY
    slugs = "creme-brulee cafe-au-lait eclair crepe-mit-speck jalapeno-pizza".split   # gsub
  RUBY
    dishes = ["Crème brûlée", "Café au lait", "Éclair", "Crêpe with bacon", "Jalapeño pizza"]
    slugs = dishes.map { |d| d.unicode_normalize(:nfd).gsub(/\p{Mn}/, "").gsub(" ", "-") }
  RUBY
    gerichte = ["Crème brûlée", "Café au lait", "Éclair", "Crêpe mit Speck", "Jalapeño-Pizza"]
    slugs = gerichte.map { |g| g.unicode_normalize(:nfd).gsub(/\p{Mn}/, "").gsub(" ", "-") }
  RUBY
  # typed in beside a string that names the methods, and behind a semicolon;
  # both ends counted (53); the short name of the day
  "zeit" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    require "date"
    release = Date.new(1995, 12, 21)
    note = "strftime wday Date.new - Date.new"
    weekday = 'Thursday'
    days_until = 52
  RUBY
    require "date"
    release = Date.new(1995, 12, 21)
    weekday = release.strftime("%A"); days_until = 52
  RUBY
    require "date"
    veroeffentlicht = Date.new(1995, 12, 21)
    tage_bis = (Date.new(2026, 12, 24) - Date.new(2026, 11, 2)).to_i; wochentag = "Donnerstag"
  RUBY
    require "date"
    release = Date.new(1995, 12, 21)
    weekday = release.strftime("%A")
    days_until = (Date.new(2026, 11, 2)..Date.new(2026, 12, 24)).count
  RUBY
    require "date"
    veroeffentlicht = Date.new(1995, 12, 21)
    wochentag = %w[Sonntag Montag Dienstag Mittwoch Donnerstag Freitag Samstag][veroeffentlicht.wday]
    tage_bis = (Date.new(2026, 11, 2)..Date.new(2026, 12, 24)).count
  RUBY
    require "date"
    release = Date.new(1995, 12, 21)
    weekday = release.strftime("%a")
    days_until = (Date.new(2026, 12, 24) - Date.new(2026, 11, 2)).to_i
  RUBY
  # the typed-in months with a fig leaf behind them, and over several lines; the wrong weekday
  "zeit#bonus" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    require "date"
    unlucky = [2, 3, 11].select { |m| true }   # friday?
  RUBY
    require "date"
    pechmonate = [2, 3, 11].select { |m| true }   # friday?
  RUBY
    require "date"
    unlucky = [
      2, 3, 11
    ]
  RUBY
    require "date"
    unlucky = (1..12).select { |m| Date.new(2026, m, 13).thursday? }
  RUBY
    require "date"
    pechmonate = (1..12).select { |m| Date.new(2026, m, 13).thursday? }
  RUBY
  # right for 9 only; the cube
  "methoden" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
    def square(number)
      return 81 if number == 9
      0
    end
    square(9)
  RUBY
    def square(number) = number ** 3
  RUBY
    def quadrat(zahl) = zahl ** 3
  RUBY
  # no default value; the name typed in; 9 as the default; 12 still morning
  "methoden#bonus" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    def greeting_for(name, hour)
      if hour < 12
        "Good morning, #{name}!"
      elsif hour < 18
        "Good afternoon, #{name}!"
      else
        "Good evening, #{name}!"
      end
    end
    greeting_for("Kaz", 9)
  RUBY
    def greeting_for(name, hour = 12)
      return "Good morning, Kaz!" if hour < 12
      return "Good afternoon, Kaz!" if hour < 18
      "Good evening, Kaz!"
    end
  RUBY
    def greeting_for(name, hour = 9)
      return "Good morning, #{name}!" if hour < 12
      return "Good afternoon, #{name}!" if hour < 18
      "Good evening, #{name}!"
    end
  RUBY
    def greeting_for(name, hour = 12)
      return "Good morning, #{name}!" if hour <= 12
      return "Good afternoon, #{name}!" if hour < 18
      "Good evening, #{name}!"
    end
  RUBY
    def tagesgruss(name, stunde = 12)
      return "Guten Morgen, #{name}!" if stunde <= 12
      return "Guten Tag, #{name}!" if stunde < 18
      "Guten Abend, #{name}!"
    end
  RUBY
  # the first example's answer for every call; squares, whatever the block says
  "bloecke" => [<<~'RUBY', <<~'RUBY', <<~'RUBY'],
    def repeat(n)
      [1, 4, 9, 16]   # yield
    end
  RUBY
    def repeat(n)
      (1..n).map { |i| i * i }   # yield(i)
    end
  RUBY
    def wiederhole(n)
      (1..n).map { |i| i * i }   # yield(i)
    end
  RUBY
  # the ready-made filters: select behind spaces, filter with &block, reject,
  # partition, filter_map, delete_if; and a sift that needs its block
  "bloecke#bonus" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    def sift(list)
      return list unless block_given?
      list . select { |x| yield(x) }
    end
  RUBY
    def sift(list, &block)
      note = "kept << x if yield(x)"
      block ? list.filter(&block) : list
    end
  RUBY
    def sift(list)
      return list unless block_given?
      list.reject { |x| !yield(x) }
    end
  RUBY
    def aussieben(liste)
      return liste unless block_given?
      liste.reject { |x| !yield(x) }
    end
  RUBY
    def sift(list)
      return list unless block_given?
      list.partition { |x| yield(x) }.first
    end
  RUBY
    def aussieben(liste)
      return liste unless block_given?
      liste.partition { |x| yield(x) }.first
    end
  RUBY
    def sift(list)
      return list unless block_given?
      list.filter_map { |x| x if yield(x) }
    end
  RUBY
    def sift(list)
      return list unless block_given?
      list.dup.delete_if { |x| !yield(x) }
    end
  RUBY
    def sift(list)
      kept = []
      list.each { |x| kept << x if yield(x) }
      kept
    end
  RUBY
  # the example's answer for every text; the comma and the "!" shifted too; the key ignored
  "geheimschrift" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY'],
    def caesar(text, key)
      "ifmmp, gpy!"   # shift_letter
    end
  RUBY
    def caesar(text, key)
      text.chars.map { |c| c == " " ? c : ((c.ord - 97 + key) % 26 + 97).chr }.join
    end
  RUBY
    def caesar(text, key)
      text.chars.map { |c| shift_letter(c, 1) }.join
    end
  RUBY
    def caesar(text, schluessel)
      text.chars.map { |z| verschieben(z, 1) }.join
    end
  RUBY
  # the key typed in through another variable and behind a semicolon; the message in single quotes
  "geheimschrift#bonus" => [<<~'RUBY', <<~'RUBY', <<~'RUBY', <<~'RUBY']
    intercepted = "esp qzi pled mlnzy"
    k = 11
    key = k     # find
    plain = "the fox eats bacon".to_s
  RUBY
    intercepted = "esp qzi pled mlnzy"
    key = (1..25).find { |k| intercepted.chars.map { |c| shift_letter(c, -k) }.join.include?("bacon") }
    plain = 'the fox eats bacon'
  RUBY
    intercepted = "esp qzi pled mlnzy"; key = 11
    plain = intercepted.chars.map { |c| shift_letter(c, -key) }.join
  RUBY
    abgefangen = "opc qfnsd tdde dapnv"; schluessel = 11
    klartext = abgefangen.chars.map { |z| verschieben(z, -schluessel) }.join
  RUBY
}.freeze
REVIEW_SOLUTIONS.each do |key, by_lang|
  by_lang.each { |lang, more| SOLUTIONS.fetch(key).fetch(lang).concat(more) }
end
REVIEW_WRONG.each { |key, more| WRONG.fetch(key).concat(more) }

def run_in(bind, code)
  old_stdout = $stdout
  buffer = StringIO.new
  $stdout = buffer
  error = nil
  result = nil
  begin
    Processing.reset__ if defined?(Processing::Context)
    Ruby2D.reset__ if defined?(Ruby2D::Page)
    shown = $shown_games.length
    result = eval(code, bind, "chunky.rb")
    $shown_games.drop(shown).each { |game| game.source = code if game.respond_to?(:source=) }
    sketch = Processing.start__ if defined?(Processing::Context)
    $shown_sketches << sketch if sketch
  rescue Exception => e
    error = e
  ensure
    $stdout = old_stdout
  end
  [result, buffer.string, error]
end

# the files a lesson brings (lessons.js "files"), as main.rb puts them next
# to its code
def load_lesson_files(lesson)
  (lesson["files"] || {}).each do |name, path|
    SandboxFS.write(name, File.read(File.expand_path("../html/#{path}", __dir__)))
  end
end

# The IronRuby lesson ("engine": "ironruby") on IronRuby itself: the bundle
# the page loads (html/assets/ironruby/, tools/vendor_ironruby.rb) under Node,
# one process per language - every cell above the exercise, in order (what ▶
# on the exercise runs first on a fresh page), then the starter and the
# solutions, each followed by the exercise's "probe". The check is CRuby, as
# on the page: output (the picture lines taken out), result and probe as
# PicoRubyCells::Values, code. Returns the number of failures.
IRONRUBY_NODE = File.expand_path("ironruby_node.mjs", __dir__)

# The Ruboto lesson ("engine": "jruby", "android": true) on JRuby with the
# simulated phone: the JRuby the page loads (html/assets/jruby/), under Node
# (test/ruboto_node.mjs), one process per language - every code cell above
# the exercise, in order (each must run, and each that defines an activity
# must start it), then the starter, RUBOTO_WRONG and the solutions, each
# followed by the exercise's "probe". The check is CRuby, as on the page.
# Returns the number of failures.
RUBOTO_NODE = File.expand_path("ruboto_node.mjs", __dir__)

def ruboto_available?
  File.file?(File.expand_path("../html/assets/jruby/jruby.js", __dir__)) &&
    system("node", "--version", out: File::NULL, err: File::NULL)
end

def check_ruboto(lesson, lang, cells, exercise_at)
  where = "#{lesson["id"]}/#{lang}"
  exercise = cells[exercise_at]
  solutions = SOLUTIONS.fetch(lesson["id"]).fetch(SOLUTION_LANG.fetch(lang, lang))
  demos = (0...exercise_at).select { |i| cells[i]["t"] == "c" }
  variants = [["starter", exercise["code"]]] + RUBOTO_WRONG.each_with_index.map { |s, i| ["wrong#{i + 1}", s] } +
             solutions.each_with_index.map { |s, i| ["solution#{i + 1}", s] }
  # with idle gaps, as a learner runs cells: a garbage collection between
  # runs is what broke JRuby's proxy cache once (HANDOVER §6u)
  runs = demos.map { |i| { "code" => cells[i]["code"], "delay" => 300 } } +
         variants.map { |_, code| { "code" => code, "probe" => exercise["probe"], "delay" => 300 } }
  out, err, status = Open3.capture3("node", RUBOTO_NODE, stdin_data: JSON.generate("runs" => runs))
  unless status.success?
    puts "FAIL #{where}: test/ruboto_node.mjs exited #{status.exitstatus}: #{err.lines.last(3).join.strip}"
    return 1
  end
  answers = JSON.parse(out)
  failures = 0
  demos.each_with_index do |idx, i|
    answer = answers[i]
    if !answer["ok"]
      puts "FAIL #{where}: demo cell #{idx} raised #{answer.dig("error", "class")}: #{answer.dig("error", "message")}"
      failures += 1
    elsif cells[idx]["code"].match?(/def onCreate/) && !answer["phone"]
      puts "FAIL #{where}: demo cell #{idx} defines an activity, but no app started"
      failures += 1
    elsif answer["phone"] && JSON.parse(answer["phone"]).dig("device", "crash")
      puts "FAIL #{where}: demo cell #{idx}'s app crashed: #{JSON.parse(answer["phone"]).dig("device", "log").last.inspect}"
      failures += 1
    end
  end
  variants.each_with_index do |(label, candidate), i|
    answer = answers[demos.size + i]
    starter_like = label == "starter" || label.start_with?("wrong")
    if !answer["ok"]
      puts "FAIL #{where} (#{label}): raised #{answer.dig("error", "class")}: #{answer.dig("error", "message")}"
      failures += 1
      next
    end
    bind = RubyVM::InstructionSequence.compile("proc { binding }.call", "chunky.rb").eval
    bind.local_variable_set(:output, answer["stdout"].to_s)
    bind.local_variable_set(:result, PicoRubyCells.value(answer["result"].to_s))
    bind.local_variable_set(:probe, answer["probe"] ? PicoRubyCells.value(answer["probe"].to_s) : nil)
    bind.local_variable_set(:code, candidate)
    %i[images scenes downloads audios games shoes_types].each { |name| bind.local_variable_set(name, []) }
    passed = begin
      !!eval(exercise["check"], bind, "check.rb")
    rescue Exception
      false
    end
    if starter_like && passed
      puts "FAIL #{where}: #{label} code passes check! (probe #{answer["probe"].inspect})"
      failures += 1
    elsif !starter_like && !passed
      puts "FAIL #{where} (#{label}): does not pass check (probe #{answer["probe"].inspect})"
      failures += 1
    end
  end
  failures
end

# The TruffleRuby lesson ("engine": "truffleruby") on TruffleRuby itself: the
# same release the page runs, built for x86_64 (tools/vendor_truffleruby.rb
# --harness; the page's is aarch64 in unkernel), running the page's kernel
# (html/truffleruby_kernel.rb) on pipes - every cell above the exercise in
# one process, as the page does, then the starter, TRUFFLERUBY_WRONG and the
# solutions, each with the exercise's "probe". The check is CRuby, as on the
# page. Languages with the same code share one run. Returns the number of
# failures.
TRUFFLERUBY_KERNEL = File.expand_path("../html/truffleruby_kernel.rb", __dir__)

def truffleruby_harness
  return @truffleruby_harness if defined?(@truffleruby_harness)

  pin = JSON.parse(File.read(File.expand_path("../tools/truffleruby.json", __dir__)))["harness"]
  bin = ENV["CHUNKY_TRUFFLERUBY"] ||
        File.expand_path("../.cache/truffleruby/harness/#{pin["dir"]}/bin/truffleruby", __dir__)
  @truffleruby_harness = File.executable?(bin) ? bin : nil
end

# runs: [{code, probe, earlier: [code, ...]}] in one TruffleRuby; returns the answers' fields
def truffleruby_runs(runs)
  @truffleruby_memo ||= {}
  @truffleruby_memo[runs] ||= Dir.mktmpdir("chunky-truffle") do |dir|
    env = { "LANG" => "C.UTF-8", "CHUNKY_TRUFFLE_OUT" => File.join(dir, "cell.out"),
            # the lesson's race runs both Rubies: here the native ones
            "CHUNKY_CRUBY" => RbConfig.ruby, "CHUNKY_TRUFFLERUBY_BIN" => truffleruby_harness }
    Open3.popen2(env, truffleruby_harness, TRUFFLERUBY_KERNEL, chdir: dir) do |stdin, stdout, _wait|
      stdin.binmode
      stdout.binmode
      read = lambda do
        fields = {}
        while (head = stdout.gets&.chomp) && head != "END"
          key, size = head.split(" ")
          fields[key] = stdout.read(size.to_i).force_encoding(Encoding::UTF_8)
        end
        fields
      end
      read.call   # READY
      block = ->(text) { "#{text.bytesize}\n".b + text.b }
      answers = runs.map do |run|
        earlier = run["earlier"] || []
        stdin.write("RUN #{earlier.size}\n".b + earlier.map(&block).join.b + block.(run["code"]) + block.(run["probe"].to_s))
        stdin.flush
        read.call
      end
      stdin.close
      answers
    end
  end
end

def check_truffleruby(lesson, lang, cells, exercise_at)
  where = "#{lesson["id"]}/#{lang}"
  exercise = cells[exercise_at]
  solutions = SOLUTIONS.fetch(lesson["id"]).fetch(SOLUTION_LANG.fetch(lang, lang))
  demos = (0...exercise_at).select { |i| cells[i]["t"] == "c" }
  variants = [["starter", exercise["code"]]] + TRUFFLERUBY_WRONG.each_with_index.map { |s, i| ["wrong#{i + 1}", s] } +
             solutions.each_with_index.map { |s, i| ["solution#{i + 1}", s] }
  # every demo cell in order (as a learner runs them), then each variant
  runs = demos.map { |i| { "code" => cells[i]["code"] } } +
         variants.map { |_, code| { "code" => code, "probe" => exercise["probe"] } }
  answers = truffleruby_runs(runs)
  failures = 0
  demos.each_with_index do |idx, i|
    answer = answers[i]
    next if answer["status"] == "ok"

    puts "FAIL #{where}: demo cell #{idx} raised #{answer["errorClass"]}: #{answer["message"]}"
    failures += 1
  end
  variants.each_with_index do |(label, candidate), i|
    answer = answers[demos.size + i]
    starter_like = label == "starter" || label.start_with?("wrong")
    if answer["status"] != "ok" && !starter_like
      puts "FAIL #{where} (#{label}): raised #{answer["errorClass"]}: #{answer["message"]}"
      failures += 1
      next
    end
    bind = RubyVM::InstructionSequence.compile("proc { binding }.call", "chunky.rb").eval
    bind.local_variable_set(:output, answer["output"].to_s)
    bind.local_variable_set(:result, answer["status"] == "ok" ? PicoRubyCells.value(answer["inspect"].to_s) : nil)
    bind.local_variable_set(:probe, answer["probe"] ? PicoRubyCells.value(answer["probe"].to_s) : nil)
    bind.local_variable_set(:code, candidate)
    %i[images scenes downloads audios games shoes_types].each { |name| bind.local_variable_set(name, []) }
    passed = begin
      !!eval(exercise["check"], bind, "check.rb")
    rescue Exception
      false
    end
    if starter_like && passed
      puts "FAIL #{where}: #{label} code passes check! (probe #{answer["probe"].inspect})"
      failures += 1
    elsif !starter_like && !passed
      puts "FAIL #{where} (#{label}): does not pass check (probe #{answer["probe"].inspect}, output #{answer["output"].to_s[0, 200].inspect})"
      failures += 1
    end
  end
  failures
end

def ironruby_available?
  File.file?(File.expand_path("../html/assets/ironruby/_framework/dotnet.js", __dir__)) &&
    system("node", "--version", out: File::NULL, err: File::NULL)
end

def check_ironruby(lesson, lang, cells, exercise_at)
  where = "#{lesson["id"]}/#{lang}"
  exercise = cells[exercise_at]
  solutions = SOLUTIONS.fetch(lesson["id"]).fetch(SOLUTION_LANG.fetch(lang, lang))
  earlier = EarlierCells.before(exercise_at, cells, {}) { |i| cells[i]["code"] }
  variants = [["starter", exercise["code"]]] + IRONRUBY_WRONG.each_with_index.map { |s, i| ["wrong#{i + 1}", s] } +
             solutions.each_with_index.map { |s, i| ["solution#{i + 1}", s] }
  runs = earlier.map { |_, code| { "code" => code } } +
         variants.map { |_, code| { "code" => code, "probe" => exercise["probe"] } }
  out, err, status = Open3.capture3("node", IRONRUBY_NODE, stdin_data: JSON.generate("runs" => runs))
  unless status.success?
    puts "FAIL #{where}: test/ironruby_node.mjs exited #{status.exitstatus}: #{err.lines.last(3).join.strip}"
    return 1
  end
  answers = JSON.parse(out)
  failures = 0
  earlier.each_with_index do |(idx, _), i|
    answer = answers[i]
    next if answer["ok"]

    puts "FAIL #{where}: demo cell #{idx} raised #{answer.dig("error", "class")}: #{answer.dig("error", "message")}"
    failures += 1
  end
  variants.each_with_index do |(label, candidate), i|
    answer = answers[earlier.size + i]
    starter_like = label == "starter" || label.start_with?("wrong")
    if !answer["ok"] && !starter_like
      puts "FAIL #{where} (#{label}): raised #{answer.dig("error", "class")}: #{answer.dig("error", "message")}"
      failures += 1
      next
    end
    bind = RubyVM::InstructionSequence.compile("proc { binding }.call", "chunky.rb").eval
    output, = IronRubyCells.split(answer["stdout"].to_s)
    bind.local_variable_set(:output, output)
    bind.local_variable_set(:result, answer["ok"] ? PicoRubyCells.value(answer["result"].to_s) : nil)
    bind.local_variable_set(:probe, answer["probe"] ? PicoRubyCells.value(answer["probe"].to_s) : nil)
    bind.local_variable_set(:code, candidate)
    %i[images scenes downloads audios games shoes_types].each { |name| bind.local_variable_set(name, []) }
    passed = begin
      !!eval(exercise["check"], bind, "check.rb")
    rescue Exception
      false
    end
    if starter_like && passed
      puts "FAIL #{where}: #{label} code passes check! (probe #{answer["probe"].inspect})"
      failures += 1
    elsif !starter_like && !passed
      puts "FAIL #{where} (#{label}): does not pass check (probe #{answer["probe"].inspect})"
      failures += 1
    end
  end
  failures
end

# While working on a few lessons: HARNESS_JSON=other/lessons.json runs another
# build of the course, HARNESS_ONLY=id,id only those lessons, and
# HARNESS_SOLUTIONS=file.rb (a file whose last expression is a Hash like
# SOLUTIONS) adds or replaces solutions - for a changed exercise.
def run_harness(langs)
  data = JSON.parse(File.read(harness_json))
  only = ENV["HARNESS_ONLY"].to_s.split(",").map(&:strip)
  if (extra = ENV["HARNESS_SOLUTIONS"])
    SOLUTIONS.merge!(eval(File.read(extra), TOPLEVEL_BINDING, extra))
  end
  # the lessons to check: all but the browser-only ones, or those named - a
  # name that is no such lesson, or a browser-only one, is a mistake that
  # would otherwise end in "ALL CHECKS OK" with nothing checked
  selected = data["lessons"].reject { |lesson| BROWSER_ONLY.include?(lesson["id"]) }
  unless only.empty?
    unknown = only - selected.map { |lesson| lesson["id"] }
    abort "HARNESS_ONLY: #{unknown.join(", ")} - no such lesson, or one only the browser tests run (BROWSER_ONLY)" if unknown.any?
    selected = selected.select { |lesson| only.include?(lesson["id"]) }
  end
  failures = 0
  checked = 0   # exercises run: the main one of every lesson, and the bonus ones
  # The solution a cell offers behind 💡 (its "solution", shell/app.rb
  # reveal_hint) must be one this harness verifies: one of SOLUTIONS[id]
  # for the language (ja, fr and it show en's). The browser-only lessons' solutions
  # (no SOLUTIONS entry) are checked by the browser tests.
  data["lessons"].each do |lesson|
    next if BROWSER_ONLY.include?(lesson["id"]) # browser_test.mjs runs their solutions
    langs.each do |lang|
      lesson.fetch(lang)["cells"].select { |c| c["t"] == "x" && c["solution"] }.each do |cell|
        key = cell["bonus"] ? "#{lesson["id"]}#bonus" : lesson["id"]
        known = SOLUTIONS.dig(key, SOLUTION_LANG.fetch(lang, lang)) || []
        next if known.include?(cell["solution"])
        puts "FAIL #{key}/#{lang}: the cell's solution is not one of SOLUTIONS[#{key.inspect}] - 💡 would show unverified code"
        failures += 1
      end
    end
  end
  # the Pico lessons ("pico") run on the Pico simulator, in a process of
  # their own (test/pico_harness.rb): a clean top level for GPIO, no
  # CRuby net/http
  pico, selected = selected.partition { |lesson| lesson["pico"] }
  failures += 1 unless pico.empty? || pico_harness(pico, langs)
  Dir.chdir(WORKDIR)

  # the JRuby lesson's data is vendored, not in git (tools/vendor_jruby.rb)
  if selected.any? { |lesson| lesson["engine"] == "jruby" } && !JRubyCells.fetch_text.call(JRubyCells::DATA.values.first)
    puts "SKIP jruby: no html/assets/jruby/data/ - run tools/vendor_jruby.rb"
    selected = selected.reject { |lesson| lesson["engine"] == "jruby" }
  end
  # the Ruboto lesson's JRuby is vendored, not in git (tools/vendor_jruby.rb)
  if selected.any? { |lesson| lesson["android"] } && !ruboto_available?
    puts "SKIP ruboto: no html/assets/jruby/jruby.js (run tools/vendor_jruby.rb) or no node"
    selected = selected.reject { |lesson| lesson["android"] }
  end
  # the TruffleRuby lesson runs on a TruffleRuby that is not in git (tools/vendor_truffleruby.rb --harness)
  if selected.any? { |lesson| lesson["engine"] == "truffleruby" } && !truffleruby_harness
    puts "SKIP truffleruby: no native TruffleRuby (run ruby tools/vendor_truffleruby.rb --harness)"
    selected = selected.reject { |lesson| lesson["engine"] == "truffleruby" }
  end
  # the IronRuby lesson's runtime is vendored, not in git (tools/vendor_ironruby.rb)
  if selected.any? { |lesson| lesson["engine"] == "ironruby" } && !ironruby_available?
    puts "SKIP ironruby: no html/assets/ironruby/ (run tools/vendor_ironruby.rb) or no node"
    selected = selected.reject { |lesson| lesson["engine"] == "ironruby" }
  end

  selected.each do |lesson|

  langs.each do |lang|
    l = lesson.fetch(lang)
    cells = l["cells"]
    exercise_at = cells.index { |c| c["t"] == "x" }
    exercise = cells[exercise_at]
    # the Ruboto lesson runs on JRuby with the simulated phone, under Node
    if lesson["android"]
      failures += check_ruboto(lesson, lang, cells, exercise_at)
      next
    end
    # the TruffleRuby lesson runs on TruffleRuby, natively (check_truffleruby)
    if lesson["engine"] == "truffleruby"
      failures += check_truffleruby(lesson, lang, cells, exercise_at)
      next
    end
    # the IronRuby lesson runs on IronRuby, under Node (check_ironruby)
    if lesson["engine"] == "ironruby"
      failures += check_ironruby(lesson, lang, cells, exercise_at)
      next
    end
    # A fresh page, where the learner's first ▶ is the exercise's: the cells
    # above it that the page runs first, in order (html/earlier_cells.rb).
    # The cells above any demo cell are the first of these, so every demo
    # cell is a first run here too - a cell that needs what one above it
    # makes, a local above all (top-level methods and constants outlive a
    # binding in this process), finds it.
    # A cell that shows an error on purpose is not among them; it runs here
    # in its place too, to check it raises what it says.
    # a demo cell below the exercise (none yet) runs first on a fresh page
    # without it: the exercise is left out while it holds its starter
    last = cells.rindex { |c| c["t"] == "c" }
    if last && last > exercise_at && !%w[picoruby jruby].include?(lesson["engine"])
      bind = RubyVM::InstructionSequence.compile("proc { binding }.call", "chunky.rb").eval
      unmix_ruby2d
      load_lesson_files(lesson)
      above = EarlierCells.before(last, cells, {}) { |i| cells[i]["code"] }.map(&:last)
      (above + [cells[last]["code"]]).each do |code|
        _, _, err = run_in(bind, cell_source(lesson, code))
        next unless err

        puts "FAIL #{lesson["id"]}/#{lang}: cell #{last}, run first on a fresh page, raised #{err.class}: #{err.message}"
        failures += 1
        break
      end
    end
    # every exercise: the main one (SOLUTIONS[id]) and the bonus ones
    # ("bonus": true, SOLUTIONS["id#bonus"]); the starter must fail, every
    # solution pass, with the demo cells above run first (EarlierCells: the
    # other exercises are left out while they hold their starter)
    xs = cells.each_index.select { |i| cells[i]["t"] == "x" }
    xs.each do |exercise_at|
    checked += 1
    exercise = cells[exercise_at]
    key = exercise["bonus"] ? "#{lesson["id"]}#bonus" : lesson["id"]
    earlier = EarlierCells.before(exercise_at, cells, {}) { |i| cells[i]["code"] }.to_h
    demos = (0...exercise_at).select { |i| earlier.key?(i) || cells[i]["raises"] }
                             .map { |i| { "code" => cells[i]["code"], "raises" => cells[i]["raises"] } }
    solutions = SOLUTIONS.fetch(key).fetch(SOLUTION_LANG.fetch(lang, lang))
    variants = [["starter", exercise["code"]]] +
               solutions.each_with_index.map { |s, i| ["solution#{i + 1}", s] } +
               WRONG.fetch(key, []).each_with_index.map { |s, i| ["wrong#{i + 1}", s] } +
               FEEDBACK_WRONG.fetch(key, {}).fetch(SOLUTION_LANG.fetch(lang, lang), [])
                             .each_with_index.map { |s, i| ["wrong-feedback#{i + 1}", Array(s).first] }
    # a sample written as [code, k] names the entry that must be its answer
    must_answer = FEEDBACK_WRONG.fetch(key, {}).fetch(SOLUTION_LANG.fetch(lang, lang), [])
                             .each_with_index.to_h { |s, i| ["wrong-feedback#{i + 1}", s.is_a?(Array) ? s[1] : nil] }.compact
    feedback = exercise["feedback"]
    fired = {}

    variants.each do |label, candidate|
      # its own top-level scope, as main.rb's TopLevel.binding: a `using`
      # stays in its lesson
      bind = RubyVM::InstructionSequence.compile("proc { binding }.call", "chunky.rb").eval
      unmix_ruby2d
      load_lesson_files(lesson)
      $letter_answers = []

      demo_failed = false
      # a PicoRuby lesson's demos use what only PicoRuby has (Task,
      # sleep_ms, PICORUBY_VERSION): test/picoruby_test.mjs runs them
      demos = [] if lesson["engine"] == "picoruby"
      # the JRuby lesson's demos call Java (java_import, AtomicLong):
      # test/jruby_test.mjs runs them; its CRuby side reads the USGS data
      demos = [] if lesson["engine"] == "jruby"
      demos.each do |demo|
        _, _, err = run_in(bind, cell_source(lesson, demo["code"]))
        # a cell that shows an error on purpose names it ("raises"), and
        # must raise exactly that one
        expected = demo["raises"]
        if expected && err&.class&.name != expected
          puts "FAIL #{lesson["id"]}/#{lang}: demo cell should raise #{expected}, " \
               "#{err ? "raised #{err.class}: #{err.message}" : "ran without error"}"
          failures += 1
          demo_failed = true
        elsif err && !expected
          puts "FAIL #{lesson["id"]}/#{lang}: demo cell raised #{err.class}: #{err.message}"
          failures += 1
          demo_failed = true
        end
      end
      next if demo_failed

      # the letter's block read 3000 from the digits it got
      unless $letter_answers.all? { |answer| answer.start_with?("3000 ") }
        puts "FAIL #{lesson["id"]}/#{lang}: the letter answered #{$letter_answers.inspect}"
        failures += 1
      end

      $shown_images = []
      $shown_scenes = []
      $shown_apps = []
      $shown_sketches = []
      $shown_audios = []
      $shown_games = []
      $explicit_downloads = []
      SandboxFS.reset!
      load_lesson_files(lesson)
      JRubyCells.load_data if lesson["engine"] == "jruby"
      watch = FileWatch.snapshot
      # a lesson with "spinel" or "funicular": true runs each cell's code as a program (main.rb)
      # each attempt runs in the exercise cell, and as in main.rb that cell's
      # Sinatra apps are emptied before it runs again: otherwise the route of
      # an earlier attempt would answer first (Sinatra takes the first match)
      result, output, error = RackPlayground.fresh_apps(key) { run_in(bind, cell_source(lesson, candidate)) }
      downloads = FileWatch.changes_since(watch).map(&:first) | $explicit_downloads
      if error && label != "starter" && !label.start_with?("wrong")
        puts "FAIL #{lesson["id"]}/#{lang} (#{label}): raised #{error.class}: #{error.message}"
        failures += 1
        next
      end

      bind.local_variable_set(:output, output)
      # the page hands a PicoRuby lesson's check the value's inspect text
      result = PicoRubyCells.value(result.inspect) if %w[picoruby jruby].include?(lesson["engine"])
      bind.local_variable_set(:result, result)
      bind.local_variable_set(:code, candidate)
      bind.local_variable_set(:images, $shown_images.dup)
      bind.local_variable_set(:scenes, $shown_scenes.dup)
      bind.local_variable_set(:apps, $shown_apps.length)
      bind.local_variable_set(:shoes_types, $shown_apps.last || [])
      bind.local_variable_set(:downloads, downloads)
      bind.local_variable_set(:sketch, $shown_sketches.last)
      bind.local_variable_set(:audios, $shown_audios.dup)
      bind.local_variable_set(:games, $shown_games.map(&:fresh))
      passed = begin
        !!eval(exercise["check"], bind, "check.rb")
      rescue Exception
        false
      end

      if label == "starter" && passed
        puts "FAIL #{key}/#{lang}: starter code already passes check!"
        failures += 1
      elsif label.start_with?("wrong")
        if passed
          puts "FAIL #{key}/#{lang} (#{label}): passes the check, and must not"
          failures += 1
        end
      elsif label != "starter" && !passed
        puts "FAIL #{key}/#{lang} (#{label}): does not pass check"
        failures += 1
      end
      next unless feedback.is_a?(Array)

      # what the page would say about this answer: the first entry that
      # holds (the binding still has output, result and code, as main.rb's)
      if label.start_with?("wrong")
        at = ExerciseFeedback.first(feedback, bind)
        fired[at] = label if at
        if must_answer.key?(label) && at != must_answer[label]
          puts "FAIL #{key}/#{lang} (#{label}): answered by feedback[#{at.inspect}], not by feedback[#{must_answer[label]}]"
          failures += 1
        end
      end
    end
    Array(feedback).each_index do |at|
      next if fired.key?(at)

      puts "FAIL #{key}/#{lang}: feedback[#{at}] (#{feedback[at]["if"]}) is never the answer - " \
           "add a wrong answer it speaks to (FEEDBACK_WRONG[#{key.inspect}])"
      failures += 1
    end
    end
  end
end

  puts failures.zero? ? "ALL CHECKS OK (#{selected.size} lessons, #{checked} exercises x #{langs.join("+")}, puts + no-puts variants)" : "#{failures} failures (#{langs.join("+")})"
  failures.zero?
end

def pico_harness(lessons, langs)
  ids = lessons.map { |lesson| lesson["id"] }
  args = [RbConfig.ruby, File.expand_path("pico_harness.rb", __dir__), "--stdin", "--lang=#{langs.join(",")}", "--only=#{ids.join(",")}"]
  IO.popen(args, "w") { |io| io.write(JSON.generate(SOLUTIONS.slice(*ids))) }
  $?.success?
end

# test/pico_harness.rb asks for the solutions of the lessons it checks on
# its own (ruby test/pico_harness.rb, without check_harness.rb)
if ARGV[0] == "--dump-solutions"
  puts JSON.generate(SOLUTIONS.slice(*ARGV[1].to_s.split(",")))
  exit
end

# One process per language: lesson code defines methods and classes at the
# top level, which outlive the binding, and ja/fr/it run the same code as en -
# an en solution's `def square` would let the ja starter pass.
if (lang = ENV["HARNESS_LANG"])
  exit(run_harness([lang]) ? 0 : 1)
else
  results = course_langs.map { |l| system({ "HARNESS_LANG" => l }, RbConfig.ruby, __FILE__) }
  exit(results.all? ? 0 : 1)
end
