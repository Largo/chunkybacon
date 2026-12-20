# Realistic beginner mistakes, mined from the exercises of html/lessons.js,
# for friendly_errors_harness.rb and friendly_errors_robustness.rb
# (lesson id in +lesson+). Each is what a learner might type into the
# exercise cell; +setup+ is an earlier cell of the lesson (it runs first, in
# the same binding), +live+ runs it under the live-run time limit, +expect+
# is the rule that should explain it (nil: no rule is expected to). +text+
# is a pattern the English explanation must match, +not_text+ one it must
# not; +corrections+ stands in for Ruby's own spelling candidates, in the
# order given (ruby.wasm and a Ruby on a computer do not agree on it).
module FriendlyErrors
  CORPUS = [
    # ---- 1 hallo
    { id: "hello-unclosed-string", lesson: "hallo", code: %(puts "Hello, World!), expect: :syn_string },
    { id: "hello-no-quotes", lesson: "hallo", code: %(puts Hello), expect: :constant },
    { id: "hello-capital-puts", lesson: "hallo", code: %(Puts "Hello, World!"), expect: :method_typo },
    # `put`: Ruby offers puts and putc, in either order - never "Did you mean putc?"
    { id: "hello-put", lesson: "hallo", code: %(# Write your line here\nput "Hello, World!"), expect: :name_lower,
      text: /Did you mean `puts`\?/, not_text: /putc/ },
    { id: "hello-put-putc-first", lesson: "hallo", code: %(put "Hello, World!"), corrections: %i[putc puts], expect: :name_lower,
      text: /Did you mean `puts`\?/, not_text: /putc/ },
    { id: "hello-capital-puts-putc-first", lesson: "hallo", code: %(Puts "Hello, World!"), corrections: %i[putc puts],
      expect: :method_typo, text: /it has `puts`/, not_text: /putc/ },
    { id: "hello-pust", lesson: "hallo", code: %(pust "Hello, World!"), expect: :name_lower, text: /Did you mean `puts`\?/ },
    # two candidates the course teaches neither of: both are named
    { id: "typo-two-unknown-candidates", lesson: "hallo", code: %(putx "Hello"), corrections: %i[putc pute], expect: :name_lower,
      text: /Did you mean `putc` or `pute`\?/ },
    # two candidates, one of them a name from this cell
    { id: "typo-own-name-wins", lesson: "variablen", code: %(count = 3\ncoun + 1), corrections: %i[conj count], expect: :name_lower,
      text: /Did you mean `count`\?/, not_text: /conj/ },
    # quotation marks a phone or a word processor puts in, full-width characters
    { id: "hello-curly-quotes", lesson: "hallo", code: %(# Write your line here\nputs \u201CHello, World!\u201D), expect: :odd_character,
      text: /Line 2 has typographic quotation marks \(\u201C \u201D\).*straight one: `"`/m },
    { id: "de-hello-low-quotes", lesson: "hallo", lang: "de", code: %(puts \u201EHallo, Welt!\u201C), expect: :odd_character,
      text: /\(\u201E \u201C\)/ },
    { id: "ja-hello-right-quotes", lesson: "hallo", lang: "ja", code: %(puts \u201DHello, World!\u201D), expect: :odd_character },
    { id: "fr-hello-guillemets", lesson: "hallo", lang: "fr", code: %(puts \u00ABBonjour\u00BB), expect: :odd_character, text: /\u00AB \u00BB/ },
    { id: "hello-curly-single", lesson: "hallo", code: %(puts \u2018Hi\u2019), expect: :odd_character, text: /straight one: `'`/ },
    { id: "ja-fullwidth-parens", lesson: "hallo", lang: "ja", code: %(puts\uFF08"Hello, World!"\uFF09), expect: :odd_character,
      text: /full-width character \(\uFF08\).*half-width form: `\(`/m },
    { id: "ja-fullwidth-space", lesson: "hallo", lang: "ja", code: %(puts\u3000"Hello, World!"), expect: :odd_character,
      text: /full-width space/, not_text: /Did you mean/ },
    # typographic quotes inside a proper string are text: the real mistake is explained
    { id: "curly-quotes-inside-string", lesson: "hallo", code: %(puts "She said \u201Chi\u201D), expect: :syn_string },
    { id: "curly-quotes-in-string-other-error", lesson: "hallo", code: %(pust "\u201CChunky Bacon!\u201D"), expect: :name_lower },
    # a forgotten quote: the quotes first, no "class or constant"
    { id: "hello-no-quotes-two-words", lesson: "hallo", code: %(puts Hello, World!), expect: :constant,
      text: /Is `Hello` meant as text\?\s+.*Then put it in quotes: `"Hello"`/m, not_text: /class or constant/ },
    # ---- 2 rechnen
    { id: "decimal-comma", lesson: "rechnen", code: %(3 * 17 / 4,0), expect: :syn_decimal_comma, text: /Write `4\.0` instead of `4,0`/ },
    { id: "de-decimal-comma-puts", lesson: "rechnen", lang: "de", code: %(puts 12,75 +), expect: :syn_decimal_comma },
    { id: "comma-in-brackets-is-a-list", lesson: "arrays", code: %(list = [1,2 3]), expect: :syn_generic },
    # ...also where the bracket was opened on a line above
    { id: "comma-in-brackets-over-lines", lesson: "arrays", code: %(list = [\n  1,2 3\n]), expect: :syn_generic },
    { id: "comma-in-parens-over-lines", lesson: "rechnen", code: %(half = (\n  7 / 2,0\n)), expect: :syn_generic },
    # `1,2` are two values for puts, and what Ruby stumbles over is something else
    { id: "comma-arguments-then-a-number", lesson: "rechnen", code: %(puts 1,2 3), expect: :syn_generic },
    { id: "comma-arguments-extra-end", lesson: "rechnen", code: %(puts 1,2; end), expect: :syn_extra_end },
    # a string over two lines: what is in it is no code on its second line either
    { id: "decimal-comma-after-string-over-lines", lesson: "rechnen", code: %(note = "costs\n1,5 or so"; 3,5 * 2), expect: :syn_decimal_comma,
      text: /Write `3\.5` instead of `3,5`/ },
    # ?' is one character, no string that runs on into the next line
    { id: "decimal-comma-after-character-literal", lesson: "rechnen", code: %(mark = ?'\n3 * 17 / 4,0), expect: :syn_decimal_comma,
      text: /Write `4\.0` instead of `4,0`/ },
    { id: "curly-quotes-in-string-over-lines", lesson: "hallo", code: %(text = "hello\n\u201Cworld\u201D"; puts \(), expect: :syn_bracket },
    { id: "times-as-x", lesson: "rechnen", code: %(6 x 7), expect: :syn_times_x },
    { id: "unexpected-paren", lesson: "rechnen", code: %{puts (6 * 7))}, expect: :syn_generic },
    { id: "number-times-string", lesson: "rechnen", code: %(6 * "7"), expect: :num_plus_str },
    # ---- 3 variablen
    { id: "string-without-quotes", lesson: "variablen", code: %(name = Kaz\nage = 7), expect: :constant,
      text: /Is `Kaz` meant as text\?/, not_text: /class or constant/ },
    { id: "age-is-text", lesson: "variablen", code: %(name = "Kaz"\nage = "7"\nage + 1), expect: :str_numeric },
    { id: "name-typo", lesson: "variablen", code: %(name = "Kaz"\nage = 7\nnmae.upcase), expect: :name_lower },
    { id: "de-string-plus-int", lesson: "variablen", lang: "de", code: %(name = "Kaz"\nalter = 7\nputs "Ich bin " + alter + " Jahre alt"), expect: :str_plus },
    { id: "used-before-assigned", lesson: "variablen", code: %(puts name\nname = "Kaz"), expect: :name_lower },
    # ---- 4 strings
    { id: "interpolation-unclosed", lesson: "strings", code: %(favorite_food = "Chunky Bacon"\n"On the menu: \#{favorite_food!"), expect: :syn_interpolation },
    { id: "interpolation-typo", lesson: "strings", code: %(favorite_food = "Chunky Bacon"\n"On the menu: \#{favorite_fod}!"), expect: :name_lower },
    # ---- 5 wenn
    { id: "if-missing-end", lesson: "wenn", code: %(number = 7\nif number > 5\n  "big"\nelse\n  "small"), expect: :syn_missing_end },
    { id: "if-python-colon", lesson: "wenn", code: %(number = 7\nif number > 5:\n  "big"\nelse:\n  "small"\nend), expect: :syn_python_colon },
    { id: "else-if", lesson: "wenn", code: %(number = 7\nif number > 5\n  "big"\nelse if number < 0\n  "negative"\nelse\n  "small"\nend), expect: :syn_else_if },
    { id: "eq-space-gt", lesson: "wenn", code: %(number = 7\nif number = > 5\n  "big"\nend), expect: :syn_eq_gt },
    { id: "if-braces", lesson: "wenn", code: %(number = 7\nif number > 5 {\n  "big"\n}), expect: :syn_if_brace },
    { id: "de-elseif", lesson: "wenn", lang: "de", code: %(zahl = 7\nif zahl > 5\n  "groß"\nelseif zahl < 0\n  "negativ"\nend), expect: :name_elseif },
    # ---- 6 schleifen
    { id: "times-missing-end", lesson: "schleifen", code: %(5.times do\n  puts "Chunky Bacon!"), expect: :syn_missing_end },
    { id: "python-for-range", lesson: "schleifen", code: %(for i in range(5):\n  puts "Chunky Bacon!"), expect: :syn_python_for },
    { id: "while-never-counts", lesson: "schleifen", live: true, code: %(i = 0\nwhile i < 5\n  puts "Chunky Bacon!"\nend), expect: :endless_loop },
    { id: "plusplus", lesson: "schleifen", code: %(i = 0\nwhile i < 5\n  puts "Chunky Bacon!"\n  i++\nend), expect: :syn_plusplus },
    { id: "loop-without-break", lesson: "schleifen", live: true, code: %(loop do\n  puts "Chunky Bacon!"\nend), expect: :endless_loop },
    # ▶: the same mistakes, stopped by the ▶ time limit - or, a loop that
    # makes no event, not started at all
    { id: "run-while-never-counts", lesson: "schleifen", run: true, code: %(i = 0\nwhile i < 5\n  puts "Chunky Bacon!"\nend), expect: :endless_loop },
    { id: "run-one-line-loop", lesson: "schleifen", run: true, code: %(i = 0\nwhile i < 5 do x = i end), expect: :endless_loop },
    { id: "run-silent-loop", lesson: "schleifen", run: true, code: %(x = 0\nwhile true do x = 1 end), expect: :endless_loop },
    # ---- 7 arrays
    { id: "array-missing-bracket", lesson: "arrays", code: %(breakfast = ["egg", "toast"\nbreakfast << "bacon"), expect: :syn_bracket },
    { id: "push-missing-paren", lesson: "arrays", code: "breakfast = [\"egg\", \"toast\"]\nbreakfast.push(\"bacon\"\nbreakfast", expect: :syn_bracket },
    { id: "array-upcase", lesson: "arrays", code: %(breakfast = ["egg", "toast"]\nbreakfast.upcase), expect: :method_wrong_type },
    { id: "array-index-past-end", lesson: "arrays", code: %(breakfast = ["egg", "toast"]\nbreakfast[2].upcase), expect: :nil_receiver },
    { id: "length-typo", lesson: "arrays", code: %(breakfast = ["egg", "toast"]\nbreakfast.lenght), expect: :method_typo },
    { id: "block-pipe-open", lesson: "arrays", code: %(breakfast = ["egg", "toast"]\nbreakfast.each do |item\n  puts item\nend), expect: :syn_block_pipe },
    # ---- 8 hashes
    { id: "hash-string-key", lesson: "hashes", code: %(fox = { name: "Chunky", food: "bacon" }\nfox["name"].upcase), expect: :nil_receiver },
    { id: "hash-key-typo", lesson: "hashes", code: %(fox = { name: "Chunky", food: "bacon" }\nfox[:nmae].upcase), expect: :nil_receiver },
    { id: "hash-key-other-cell", lesson: "hashes", setup: %(animal = { name: "Chunky", food: "bacon" }), code: %(animal[:age] + 1), expect: :nil_receiver },
    { id: "hash-no-colon", lesson: "hashes", code: %(fox = { name "Chunky", food: "bacon" }), expect: :syn_hash_rocket },
    { id: "hash-fetch-missing", lesson: "hashes", code: %(fox = { name: "Chunky", food: "bacon" }\nfox.fetch(:age)), expect: :key_error },
    # ---- 9 methoden
    { id: "square-two-args", lesson: "methoden", code: %(def square(number)\n  number * number\nend\n\nsquare(9, 2)), expect: :arity },
    { id: "square-called-before-def", lesson: "methoden", code: %(square(9)\n\ndef square(number)\n  number * number\nend), expect: :name_lower },
    { id: "param-typo", lesson: "methoden", code: %(def square(number)\n  numbr * numbr\nend\n\nsquare(9)), expect: :name_lower },
    { id: "outer-variable-in-def", lesson: "methoden", code: %(factor = 2\n\ndef double(n)\n  n * factor\nend\n\ndouble(4)), expect: :name_lower },
    { id: "def-python-colon", lesson: "methoden", code: %(def square(number):\n  number * number\nend), expect: :syn_python_colon },
    { id: "recursion-no-base", lesson: "methoden", code: %(def countdown(n)\n  puts n\n  countdown(n - 1)\nend\n\ncountdown(3)), expect: :stack },
    { id: "extra-end", lesson: "methoden", code: %(def square(number)\n  number * number\nend\nend), expect: :syn_extra_end },
    # ---- 11 klassen
    { id: "class-lowercase", lesson: "klassen", code: %(class fox\n  def speak\n    "Chunky Bacon!"\n  end\nend), expect: :syn_class_name },
    { id: "class-def-missing-end", lesson: "klassen", code: %(class Fox\n  def initialize(name)\n    @name = name\n  end\n\n  def speak\n    "Chunky Bacon!"\nend\n\nFox.new("Kaz").speak), expect: :syn_missing_end },
    { id: "no-attr-reader", lesson: "klassen", code: %(class Fox\n  def initialize(name)\n    @name = name\n  end\nend\n\nf = Fox.new("Kaz")\nf.name), expect: :attr_missing },
    { id: "ivar-typo", lesson: "klassen", code: %(class Fox\n  def initialize(name)\n    @name = name\n  end\n\n  def speak\n    @nmae.upcase + "!"\n  end\nend\n\nFox.new("Kaz").speak), expect: :nil_receiver },
    { id: "new-without-name", lesson: "klassen", code: %(class Fox\n  attr_reader :name\n\n  def initialize(name)\n    @name = name\n  end\nend\n\nFox.new), expect: :arity },
    { id: "class-name-typo", lesson: "klassen", setup: %(class Fox\n  def initialize(name) = @name = name\nend), code: %(Fxo.new("Kaz")), expect: :constant },
    { id: "de-class-in-other-cell", lesson: "klassen", lang: "de", code: %(f = Fuchs.new("Kaz")\nf.sprich), expect: :constant,
      text: /no class or constant `Fuchs`/, not_text: /meant as text\?/ },
    # ---- 12 module
    { id: "module-missing-end", lesson: "module", code: %(module Polite\n  def thanks\n    "Thank you!"\n  end\n\nclass Badger\n  include Polite\nend), expect: :syn_missing_end },
    # ---- 38 tl-collections
    { id: "array-of-hashes-key", lesson: "tl-collections", setup: %(entries = [\n  { project: "ProjectX", hours: 3.5 },\n  { project: "Intern",   hours: 2.0 }\n]), code: %(entries[:project]), expect: :array_key },
    { id: "sum-into-empty-hash", lesson: "tl-collections", setup: %(entries = [\n  { project: "ProjectX", hours: 3.5 },\n  { project: "Intern",   hours: 2.0 }\n]), code: %(hours = {}\nentries.each { |e| hours[e[:project]] += e[:hours] }\nhours), expect: :nil_receiver },
    { id: "average-of-empty", lesson: "tl-collections", code: %(def average(list)\n  list.sum / list.length\nend\n\naverage([])), expect: :zero_div },
    { id: "mixed-max", lesson: "tl-collections", code: %(hours = [3, "2", 1]\nhours.max), expect: :comparison },
    # ---- 39 tl-parsing
    { id: "match-found-nothing", lesson: "tl-parsing", code: %(line = "coffee break"\nhit = line.match(/(?<from>\\d{2}:\\d{2}) (?<project>\\S+)/)\nhit[:project]), expect: :nil_receiver },
    { id: "integer-of-time", lesson: "tl-parsing", code: %(Integer("08:30")), expect: :int_parse },
    # ---- 40 tl-methods
    { id: "keyword-missing", lesson: "tl-methods", code: %(def add_entry(project:, from:, to:, note: nil)\n  { project: project, from: from, to: to, note: note }\nend\n\nadd_entry(project: "X", from: "08:30")), expect: :keywords },
    { id: "keyword-as-positional", lesson: "tl-methods", code: %(def add_entry(project:, from:, to:, note: nil)\n  { project: project, from: from, to: to, note: note }\nend\n\nadd_entry("X", "08:30", "10:00")), expect: :arity },
    { id: "keyword-typo", lesson: "tl-methods", code: %(def add_entry(project:, from:, to:, note: nil)\n  { project: project, from: from, to: to, note: note }\nend\n\nadd_entry(project: "X", from: "08:30", to: "10:00", notes: "docs")), expect: :keywords },
    { id: "uniq-bang-nil", lesson: "tl-methods", code: %(projects = ["X", "Intern"]\nunique = projects.uniq!\nunique.length), expect: :nil_receiver },
    { id: "puts-returns-nil", lesson: "tl-methods", code: %(total = puts 3.5 + 2.0\ntotal.round), expect: :nil_receiver },
    # ---- 36/37 tl-mixins, tl-blocks
    { id: "frozen-constant", lesson: "tl-mixins", code: %(PROJECTS = ["ProjectX", "Intern"].freeze\nPROJECTS << "Docs"), expect: :frozen },
    { id: "lambda-two-args", lesson: "tl-blocks", code: %(square = ->(x) { x * x }\nsquare.call(2, 3)), expect: :arity },
    { id: "find-nothing", lesson: "tl-blocks", code: %(projects = ["ProjectX", "Intern"]\nprojects.find { |p| p.start_with?("Docs") }.upcase), expect: :nil_receiver },
    # ---- 45 tl-errors
    { id: "own-error-unrescued", lesson: "tl-errors", code: %(class TimelogError < StandardError; end\n\ndef sync\n  raise TimelogError, "network error"\nend\n\nsync), expect: :own_error },
    # ---- 48 tl-pattern
    { id: "case-in-no-else", lesson: "tl-pattern", code: %(def dispatch(command)\n  case command\n  in ["add", project, hours]\n    "Entry: \#{project} (\#{hours}h)"\n  in ["report"]\n    "Report"\n  end\nend\n\ndispatch(["dance"])), expect: :no_pattern },
    # ---- turtle (html/turtle.rb, loaded by the harnesses)
    { id: "turtle-forward-outside", lesson: "turtle", code: %(forward 100\nright 90), expect: :turtle_outside },
    { id: "turtle-right-outside-def", lesson: "turtle", code: %(def square\n  4.times { forward 100; right 90 }\nend\n\nsquare), expect: :turtle_outside },
    { id: "turtle-own-method-typo", lesson: "turtle", code: %(turtle do\n  4.times { forwrad 100; right 90 }\nend), expect: :name_lower },
    # ---- 39/40 tl-formats, gems
    { id: "require-typo", lesson: "gems", code: %(require "chunky_pgn"), expect: :load_error },
    { id: "python-true", lesson: "tl-cli", code: %(verbose = True\nputs "on" if verbose), expect: :name_python_kw },
    { id: "json-parse-error", lesson: "tl-formats", code: %(require "json"\nJSON.parse("{name: 1}")), expect: nil },
    { id: "own-raise-string", lesson: "tl-errors", code: %(raise "line 7 is not a time entry"), expect: nil },
  ].freeze
end
