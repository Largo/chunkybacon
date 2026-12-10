# The course as JavaScript parsed it (window.LESSONS, shell/bridge.js).
# Fields are read through the bridge, about a microsecond each. Parsing the
# lessons.js JSON in PicoRuby itself would take over half a minute.
module ChunkyShell
  class Course
    attr_reader :ids, :langs

    def initialize(data)
      @ui = data.ui
      @lessons = data.lessons.to_a
      @ids = @lessons.map { |lesson| lesson.id }
      @langs = JSG.w.Object.keys(@ui).to_a
    end

    def size = @lessons.length
    def index(id) = @ids.index(id)
    def id(idx) = @ids[idx]
    def lang?(lang) = @langs.include?(lang)
    def ui(lang) = @ui[lang]

    # a lesson in one language; English when a translation is missing
    def l10n(idx, lang)
      lesson = @lessons[idx]
      lesson[lang] || lesson.en
    end

    # lessons.js titles have no number: a lesson's number is its place
    # (html/lesson_refs.rb)
    def title(idx, lang) = l10n(idx, lang).title
    def numbered_title(idx, lang) = "#{idx + 1}. #{title(idx, lang)}"
    def cells(idx, lang) = l10n(idx, lang).cells.to_a

    # The word in a lesson's permalink, /en/variables (lessons.js "slug",
    # tools/lesson_slugs.rb); German, and a language without one, use the
    # lesson's id. Read with brackets, as an optional field.
    def slug(idx, lang)
      own = @lessons[idx][lang]
      slug = own && own[:slug]
      slug ? slug.to_s : @ids[idx]
    end

    # the workshop's, /en/workshop (ui "workshopSlug"; else its id)
    def workshop_slug(lang)
      strings = @ui[lang]
      slug = strings && strings[:workshopSlug]
      slug ? slug.to_s : WORKSHOP_ID
    end

    # The heading a lesson opens in the index with, if any. An optional
    # field is read with brackets: a dot read of a missing property also
    # answers nil, but PicoRuby logs "Method not found" for it.
    def section(idx, lang)
      section = @lessons[idx][:section]
      section && (section[lang] || section[:en])
    end

    # false for a lesson whose cells compute too much for live runs
    # ("live": false in lessons.js, the music lesson); read like section
    def live?(idx) = @lessons[idx][:live] != false

    # true for a lesson whose code cells get ⏯ beside ▶ ("stepper": true,
    # the Basics with plain Ruby: a run recorded line by line, stepper.js)
    def stepper?(idx) = @lessons[idx][:stepper] == true

    # true for a lesson whose every cell is a program for Spinel ("spinel":
    # true, lesson 45: the page compiles the cell's code, spinel.rb runs it)
    def spinel?(idx) = @lessons[idx][:spinel] == true

    # true for a lesson whose every cell is a program for Fluxpinel
    # ("fluxpinel": true, lesson `fluxpinel`: shell/spinel.rb runs it)
    def fluxpinel?(idx) = @lessons[idx][:fluxpinel] == true

    # the Rubies that run a code cell of the lesson, for the label above
    # it (View.cell_html), or nil: the course's own Ruby, no label. A
    # Fluxpinel lesson's cell runs on Fluxpinel and on CRuby (spinel.rb).
    def runs_on(idx) = fluxpinel?(idx) ? "Fluxpinel + CRuby" : nil

    # true for a lesson whose cells run on PicoRuby.wasm instead of CRuby
    # ("engine": "picoruby", the PicoRuby lesson: html/picoruby_lab.js)
    def picoruby?(idx) = @lessons[idx][:engine] == "picoruby"

    # true for a lesson whose cells run on JRuby (TeaVM) instead of CRuby
    # ("engine": "jruby", the JRuby lesson: html/jruby_lab.js)
    def jruby?(idx) = @lessons[idx][:engine] == "jruby"
    # a JRuby lesson with the simulated phone ("android": true, the Ruboto
    # lesson: html/ruboto_sim/, html/ruboto_phone.js)
    def android?(idx) = jruby?(idx) && @lessons[idx][:android] == true
    # a Pico lesson's cell (docs/HANDOVER.md §6r): its tabs, the files
    # beside the main one ([] without), and whether it runs on a board
    def tabs(cell)
      tabs = cell[:tabs]
      tabs.nil? ? [] : tabs.to_a
    end

    def board?(cell) = !cell[:board].nil?
    # true for a lesson whose cells run on IronRuby (.NET in WebAssembly)
    # instead of CRuby ("engine": "ironruby", the IronRuby lesson: html/ironruby_lab.js)
    def ironruby?(idx) = @lessons[idx][:engine] == "ironruby"
    # true for the TruffleRuby lesson ("engine": "truffleruby"): its cells
    # run on TruffleRuby in Linux in WebAssembly (html/truffleruby_lab.js)
    def truffleruby?(idx) = @lessons[idx][:engine] == "truffleruby"
  end
end
