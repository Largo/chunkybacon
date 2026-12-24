# Wrong answers for processing to llm-rag (the side trips and the RubyLLM
# lessons): [code, k] names the feedback entry that must answer it.

# processing: the block mousePressed do, no question at all, from the new to
# the old position, x and y mixed up, a circle, and the wrong question
SIDE2_PAINT = ->(draw) { %(require "processing"\nusing Processing\nsetup do\n  size 400, 300\n  background 255\nend\n#{draw}) }
SIDE2_PROCESSING = [
  [SIDE2_PAINT.("draw do\nend\nmousePressed do\n  line pmouseX, pmouseY, mouseX, mouseY\nend"), 0],
  [SIDE2_PAINT.("draw do\n  line pmouseX, pmouseY, mouseX, mouseY\nend"), 1],
  [SIDE2_PAINT.("draw do\n  line(pmouseX, pmouseY, mouseX, mouseY) unless mousePressed\nend"), 1],
  [SIDE2_PAINT.("draw do\n  line mouseX, mouseY, pmouseX, pmouseY if mousePressed\nend"), 2],
  [SIDE2_PAINT.("draw do\n  line pmouseX, mouseX, pmouseY, mouseY if mousePressed\nend"), 3],
  [SIDE2_PAINT.("draw do\n  line 0, 0, mouseX, mouseY if mousePressed\nend"), 3],
  [SIDE2_PAINT.("draw do\n  circle mouseX, mouseY, 10 if mousePressed\nend"), 4],
  [SIDE2_PAINT.("draw do\n  line pmouseX, pmouseY, mouseX, mouseY if keyPressed\nend"), 4],
  [SIDE2_PAINT.("draw do\n  background 255\n  line pmouseX, pmouseY, mouseX, mouseY if mousePressed\nend"), 5]
].freeze
FEEDBACK_WRONG["processing"] = { "en" => SIDE2_PROCESSING, "de" => SIDE2_PROCESSING }

# faker: no seed, a seed that is not handed to Faker, times without map, one
# customer, text keys, pairs, and the list typed in (its comment names Faker)
SIDE2_FAKER_TOP = %(install_gem "faker"\nrequire "faker"\n)
SIDE2_FAKER_SEED = "#{SIDE2_FAKER_TOP}Faker::Config.random = Random.new(2024)\n"
SIDE2_FAKER = [
  ["#{SIDE2_FAKER_TOP}customers = 5.times.map { { name: Faker::Name.name, email: Faker::Internet.email } }", 0],
  ["#{SIDE2_FAKER_TOP}Random.new(2024)\ncustomers = 5.times.map { { name: Faker::Name.name, email: Faker::Internet.email } }", 0],
  ["#{SIDE2_FAKER_SEED}customers = 5.times { { name: Faker::Name.name, email: Faker::Internet.email } }", 1],
  ["#{SIDE2_FAKER_SEED}customers = { name: Faker::Name.name, email: Faker::Internet.email }", 2],
  [%(#{SIDE2_FAKER_SEED}customers = 5.times.map { { "name" => Faker::Name.name, "email" => Faker::Internet.email } }), 3],
  ["#{SIDE2_FAKER_SEED}customers = 5.times.map { [Faker::Name.name, Faker::Internet.email] }", 3],
  [%(#{SIDE2_FAKER_SEED}# Faker::Name.name\ncustomers = %w[Ada Bo Cy Di Eve].map { |n| { name: n, email: "\#{n}@example.com" } }), 4],
  ["#{SIDE2_FAKER_TOP}customers = 5.times.map { { name: Faker::Name.name, email: Faker::Internet.email } }\nFaker::Config.random = Random.new(2024)\ncustomers", 5]
].freeze
FEEDBACK_WRONG["faker"] = { "en" => SIDE2_FAKER, "de" => IN_GERMAN.(SIDE2_FAKER, { customers: "kunden" }) }

# rubykaigi: each as the last line, puts at the end, the buffer itself in the
# result, a buffer never emptied (or emptied while it lies in the result),
# join without a line break, and Prism asked about one line
SIDE2_IRB = lambda do |body, ending = "  done"|
  %(require "prism"\ndef inputs(lines)\n  done = []\n  buffer = []\n  lines.each do |line|\n#{body}\n  end\n#{ending}\nend).sub(/\n\nend\z/, "\nend")
end
SIDE2_RUBYKAIGI = [
  [SIDE2_IRB.(%(    buffer << line\n    code = buffer.join("\\n")\n    if Prism.parse(code).success?\n      done << code\n      buffer = []\n    end), ""), 0],
  [SIDE2_IRB.(%(    buffer << line\n    code = buffer.join("\\n")\n    if Prism.parse(code).success?\n      done << code\n      buffer = []\n    end), "  puts done"), 0],
  [SIDE2_IRB.(%(    buffer << line\n    if Prism.parse(buffer.join("\\n")).success?\n      done << buffer\n      buffer = []\n    end)), 1],
  [SIDE2_IRB.(%(    buffer << line\n    if Prism.parse(buffer.join("\\n")).success?\n      done << buffer\n      buffer.clear\n    end)), 1],
  [SIDE2_IRB.(%(    buffer << line\n    code = buffer.join("\\n")\n    done << code if Prism.parse(code).success?)), 2],
  [SIDE2_IRB.(%(    buffer << line\n    code = buffer.join\n    if Prism.parse(code).success?\n      done << code\n      buffer = []\n    end)), 3],
  [SIDE2_IRB.(%(    buffer << line\n    code = buffer.join(" ")\n    if Prism.parse(code).success?\n      done << code\n      buffer = []\n    end)), 3],
  [SIDE2_IRB.(%(    done << line if Prism.parse(line).success?)), 4]
].freeze
FEEDBACK_WRONG["rubykaigi"] = {
  "en" => SIDE2_RUBYKAIGI,
  "de" => IN_GERMAN.(SIDE2_RUBYKAIGI, { inputs: "eingaben", lines: "zeilen", line: "zeile", done: "fertig", buffer: "puffer" })
}

# musik: only played, another file name, the samples without wav, only the
# notes, chord and notes mixed, everything in a row, and the notes twice
SIDE2_CHORD = "chord = mix(*%w[C4 E4 G4 C5].map { |name| envelope(tone(frequency(name), 1.0, :sine, 0.2)) })\n"
SIDE2_MUSIK = [
  [%(#{SIDE2_CHORD}show_audio wav(notes("C4 E4 G4 C5") + chord)), 0],
  [%(#{SIDE2_CHORD}File.binwrite("song.wav", wav(notes("C4 E4 G4 C5") + chord))), 0],
  [%(#{SIDE2_CHORD}File.binwrite("fanfare.wav", (notes("C4 E4 G4 C5") + chord).to_s)), 1],
  [%(File.binwrite("fanfare.wav", wav(notes("C4 E4 G4 C5")))), 2],
  [%(#{SIDE2_CHORD}File.binwrite("fanfare.wav", wav(mix(notes("C4 E4 G4 C5"), chord)))), 2],
  [%(chord = %w[C4 E4 G4 C5].flat_map { |name| tone(frequency(name), 1.0) }\nFile.binwrite("fanfare.wav", wav(notes("C4 E4 G4 C5") + chord))), 3],
  [%(File.binwrite("fanfare.wav", wav(notes("C4 E4 G4 C5") * 2))), 4],
  [%(chord = mix(*%w[C4 E4 G4].map { |name| tone(frequency(name), 1.0) })\nFile.binwrite("fanfare.wav", wav(notes("C4 E4 G4 C5") + chord))), 4]
].freeze
FEEDBACK_WRONG["musik"] = {
  "en" => SIDE2_MUSIK,
  "de" => IN_GERMAN.(SIDE2_MUSIK, { chord: "akkord", mix: "zusammen", envelope: "huelle", tone: "ton", frequency: "frequenz", sine: "sinus", notes: "noten", fanfare: "tusch", song: "lied" })
}

# snake: % without parentheses, the wall still ends the game (the bacon's
# colour changed instead), the wall question gone and nothing wrapped, a
# remainder by 17, only sideways, and 16 rows instead of 12
SIDE2_SNAKE_START = JSON.parse(File.read(harness_json))["lessons"].find { |l| l["id"] == "snake" }
                        .then { |l| %w[en de].to_h { |g| [g, l[g]["cells"].find { |c| c["t"] == "x" && !c["bonus"] }["code"]] } }
SIDE2_SNAKE = lambda do |lang|
  names = lang == "de" ? { "head" => "kopf", "heading" => "kurs", "fox" => "fuchs" } : {}
  de = ->(text) { text.gsub(/(?<!\w)(?:head|heading|fox)(?!\w)/) { |w| names.fetch(w, w) } }
  old_head = de.("head = [x + heading[0], y + heading[1]]")
  old_wall = de.("!g.inside?(*head) || fox.include?(head)")
  start = SIDE2_SNAKE_START[lang]
  raise "snake: the starter changed" unless start.include?(old_head) && start.include?(old_wall)

  edit = ->(head, wall = old_wall) { start.sub(old_head) { de.(head) }.sub(old_wall) { de.(wall) } }
  [
    [edit.("head = [x + heading[0] % 16, y + heading[1] % 12]", "fox.include?(head)"), 0],
    [edit.("head = [x + heading[0] % g.width, y + heading[1] % g.height]"), 0],
    [edit.(old_head, "!g.inside?(*head)"), 1],
    [edit.("head = [x + heading[0], (y + heading[1]) % 12]"), 1],
    [edit.(old_head, "fox.include?(head)"), 2],
    [edit.("head = [(x + heading[0]) % 17, (y + heading[1]) % 12]", "fox.include?(head)"), 2],
    [edit.("head = [(x + heading[0]) % 16, y + heading[1]]"), 3],
    [edit.("head = [(x + heading[0]) % 16, (y + heading[1]) % 16]", "fox.include?(head)"), 3]
  ]
end
FEEDBACK_WRONG["snake"] = { "en" => SIDE2_SNAKE.("en"), "de" => SIDE2_SNAKE.("de") }

# ruby2d: clamp's answer thrown away, clamp once below the block, only the
# left edge, up to Window.width, clamp before the step, only the right edge
SIDE2_WINDOW = lambda do |before: nil, after: nil, below: nil|
  [%(require "ruby2d"\nset title: "Chunky stays", width: 400, height: 300),
   %(fox = Rectangle.new(x: 170, y: 240, width: 60, height: 40, color: "orange")\non :key_held do |event|),
   before, "  fox.x -= 5 if event.key?(:left)\n  fox.x += 5 if event.key?(:right)", after, "end", below, "show"].compact.join("\n")
end
SIDE2_RUBY2D = [
  [SIDE2_WINDOW.(after: "  fox.x.clamp(0, Window.width - fox.width)"), 0],
  [SIDE2_WINDOW.(below: "fox.x = fox.x.clamp(0, Window.width - fox.width)"), 1],
  [SIDE2_WINDOW.(after: "  fox.x = 0 if fox.x < 0"), 1],
  [SIDE2_WINDOW.(after: "  fox.x = fox.x.clamp(0, Window.width)"), 2],
  [SIDE2_WINDOW.(after: "  fox.x = fox.x.clamp(0, 400)"), 2],
  [SIDE2_WINDOW.(before: "  fox.x = fox.x.clamp(0, Window.width - fox.width)"), 3],
  [SIDE2_WINDOW.(after: "  fox.x = [fox.x, Window.width - fox.width].min"), 4]
].freeze
FEEDBACK_WRONG["ruby2d"] = { "en" => SIDE2_RUBY2D, "de" => IN_GERMAN.(SIDE2_RUBY2D, { fox: "fuchs" }) }

# rubies: puts in the branches, RUBY_ENGINE asked instead of engine,
# capitalize, no else, and an else with a text of its own
SIDE2_CASE = ->(branches, on = "engine") { "def which_ruby(engine)\n  case #{on}\n#{branches}\n  end\nend\n\nwhich_ruby(RUBY_ENGINE)" }
SIDE2_NAMES = %(  when "ruby" then "CRuby"\n  when "jruby" then "JRuby"\n  when "truffleruby" then "TruffleRuby")
SIDE2_RUBIES = [
  [SIDE2_CASE.(%(  when "ruby" then puts "CRuby"\n  when "jruby" then puts "JRuby"\n  when "truffleruby" then puts "TruffleRuby"\n  else puts engine)), 0],
  [SIDE2_CASE.("#{SIDE2_NAMES}\n  else engine", "RUBY_ENGINE"), 1],
  [%(def which_ruby(engine)\n  if engine == "ruby" || "jruby"\n    "CRuby"\n  else\n    engine\n  end\nend), 1],
  [%(def which_ruby(engine)\n  engine == "ruby" ? "CRuby" : engine.capitalize\nend), 2],
  [SIDE2_CASE.(%(  when "ruby" then "CRuby"\n  when "jruby" then "Jruby"\n  when "truffleruby" then "Truffleruby"\n  else engine)), 2],
  [SIDE2_CASE.(%(#{SIDE2_NAMES}\n  when "mruby" then "mruby")), 3],
  [SIDE2_CASE.(%(#{SIDE2_NAMES}\n  when "mruby" then "mruby"\n  else "unknown")), 3]
].freeze
FEEDBACK_WRONG["rubies"] = { "en" => SIDE2_RUBIES, "de" => IN_GERMAN.(SIDE2_RUBIES, { which_ruby: "welches_ruby" }) }

# funicular: the method without the button, the state set without patch, the
# colours in the order of the lamps, no way back to red
SIDE2_LIGHT = lambda do |method, button = %(button(onclick: :next_light) { "Next" })|
  <<~RUBY.chomp
    class TrafficLight < Funicular::Component
      def initialize_state
        { light: "red" }
      end

      def next_light(event)
        #{method}
      end

      def render
        div do
          p { "Light: \#{state[:light]}" }
          #{button}
        end
      end
    end

    Funicular.start(TrafficLight, container: "app")
  RUBY
end
SIDE2_FUNICULAR = [
  [SIDE2_LIGHT.(%(patch(light: { "red" => "green", "green" => "yellow", "yellow" => "red" }[state[:light]])), %(button { "Next" })), 0],
  [SIDE2_LIGHT.(%(patch(light: "green")), %(button { "Next" })), 0],
  [SIDE2_LIGHT.(%(state[:light] = { "red" => "green", "green" => "yellow", "yellow" => "red" }[state[:light]])), 1],
  [SIDE2_LIGHT.(%({ "red" => "green", "green" => "yellow", "yellow" => "red" }[state[:light]])), 1],
  [SIDE2_LIGHT.(%(patch(light: { "red" => "yellow", "yellow" => "green", "green" => "red" }[state[:light]]))), 2],
  [SIDE2_LIGHT.(%(patch(light: { "red" => "green", "green" => "yellow" }[state[:light]]))), 3],
  [SIDE2_LIGHT.(%(patch(light: "green"))), 3]
].freeze
FEEDBACK_WRONG["funicular"] = {
  "en" => SIDE2_FUNICULAR,
  "de" => IN_GERMAN.(SIDE2_FUNICULAR, { TrafficLight: "Ampel", next_light: "weiter", light: "licht", Light: "Ampel", Next: "Weiter", red: "rot", green: "grün", yellow: "gelb" })
}

# spinel: no puts, while as the last line, the start counted as a step, an if
# in place of the loop, n instead of steps, and the 111 typed in
SIDE2_COLLATZ = ->(body, last = "puts collatz(27)") { "def collatz(n)\n#{body}\nend\n\n#{last}" }
SIDE2_LOOP = "  while n != 1\n    n = n.even? ? n / 2 : 3 * n + 1\n    steps += 1\n  end"
SIDE2_SPINEL = [
  [SIDE2_COLLATZ.("  steps = 0\n#{SIDE2_LOOP}\n  steps", "collatz(27)"), 0],
  [SIDE2_COLLATZ.("  steps = 0\n#{SIDE2_LOOP}"), 0],
  [SIDE2_COLLATZ.("  steps = 1\n#{SIDE2_LOOP}\n  steps"), 1],
  [SIDE2_COLLATZ.("  steps = 0\n  if n != 1\n    n = n.even? ? n / 2 : 3 * n + 1\n    steps += 1\n  end\n  steps"), 2],
  [SIDE2_COLLATZ.("  steps = 0\n#{SIDE2_LOOP}\n  n"), 2],
  [SIDE2_COLLATZ.("  111"), 3],
  ["# def collatz(n)\nputs 111", 3]
].freeze
FEEDBACK_WRONG["spinel"] = { "en" => SIDE2_SPINEL, "de" => IN_GERMAN.(SIDE2_SPINEL, { steps: "schritte" }) }

# llm-chat: a new chat for the question, a sentence Chunky Mini cannot read,
# no instructions, question and name swapped, another question, and a last
# line that is not the reply
SIDE2_LLM = %(install_gem "ruby_llm"\nrequire "ruby_llm"\nrequire "chunky_llm"\n)
SIDE2_CHAT = [
  [%(helper = RubyLLM.chat.with_instructions("Answer briefly.")\nhelper.ask "My name is Chunky."\nRubyLLM.chat.ask("What's my name?").content), 0],
  [%(helper = RubyLLM.chat.with_instructions("Answer briefly.")\nhelper.ask "Chunky here."\nhelper.ask("What's my name?").content), 0],
  [%(helper = RubyLLM.chat\nhelper.ask "My name is Chunky."\nhelper.ask("What's my name?").content), 1],
  [%(helper = RubyLLM.chat.with_instructions("Answer briefly.")\nhelper.ask("My name is Chunky.").content), 2],
  [%(helper = RubyLLM.chat.with_instructions("Answer briefly.")\nhelper.ask("What's my name?")\nhelper.ask("My name is Chunky.").content), 2],
  [%(helper = RubyLLM.chat.with_instructions("Answer briefly.")\nhelper.ask "My name is Chunky."\nhelper.ask("Do you remember me?").content), 3],
  [%(helper = RubyLLM.chat.with_instructions("Answer briefly.")\nhelper.ask "My name is Chunky."\nhelper.ask "What's my name?"\nhelper.messages.size), 4]
].map { |c, k| [SIDE2_LLM + c, k] }.freeze
SIDE2_CHAT_DE = IN_GERMAN.(SIDE2_CHAT, { helper: "helfer" }).map do |c, k|
  [c.gsub("Answer briefly.", "Antworte kurz.").gsub("My name is Chunky.", "Ich heisse Chunky.").gsub("Chunky here.", "Hier ist Chunky.")
    .gsub("What's my name?", "Wie heisse ich?").gsub("Do you remember me?", "Erinnerst du dich an mich?"), k]
end.freeze
FEEDBACK_WRONG["llm-chat"] = { "en" => SIDE2_CHAT, "de" => SIDE2_CHAT_DE }

# llm-tools: puts in execute, an empty execute, 9 per kilo, only the class, a
# chat without the tool, and a question about another weight
SIDE2_TOOL = lambda do |execute, ask = %(RubyLLM.chat.with_tools(Shipping).ask("What does shipping a 3 kg parcel cost?").content)|
  "#{SIDE2_LLM}class Shipping < RubyLLM::Tool\n  description \"Calculates the shipping cost of a parcel from its weight\"\n" \
    "  parameter :kilos, type: :number, description: \"Weight in kilograms\"\n\n  def execute(kilos:)\n#{execute}\n  end\nend\n#{ask}"
end
SIDE2_TOOLS = [
  [SIDE2_TOOL.("    puts 7 + 2 * kilos"), 0],
  [SIDE2_TOOL.("    # 7 + 2 * kilos"), 0],
  [SIDE2_TOOL.("    (7 + 2) * kilos"), 1],
  [SIDE2_TOOL.("    2 * kilos"), 1],
  [SIDE2_TOOL.("    7 + 2 * kilos", ""), 2],
  [SIDE2_TOOL.("    7 + 2 * kilos", %(# with_tools\nRubyLLM.chat.ask("What does shipping a 3 kg parcel cost?").content)), 2],
  [SIDE2_TOOL.("    7 + 2 * kilos", %(RubyLLM.chat.with_tools(Shipping).ask("What does shipping a 5 kg parcel cost?").content)), 3],
  [SIDE2_TOOL.("    7 + 2 * kilos", %(chat = RubyLLM.chat.with_tools(Shipping)\nnil)), 3]
].freeze
SIDE2_TOOLS_DE = IN_GERMAN.(SIDE2_TOOLS, { Shipping: "Versand", kilos: "kilo" }).map do |c, k|
  [c.gsub("Calculates the shipping cost of a parcel from its weight", "Berechnet die Versandkosten für ein Paket nach seinem Gewicht")
    .gsub(/What does shipping a (\d) kg parcel cost\?/, 'Was kostet der Versand eines Pakets mit \1 kg?'), k]
end.freeze
FEEDBACK_WRONG["llm-tools"] = { "en" => SIDE2_TOOLS, "de" => SIDE2_TOOLS_DE }

# llm-schema: puts, a chat without the schema, content instead of parsed, the
# snack without its choice, the count as a string, and no count at all
SIDE2_ORDER = lambda do |fields, ask = %(RubyLLM.chat.with_schema(SnackOrder).ask("Chunky would like 3 eggs, please.").parsed)|
  "#{SIDE2_LLM}Object.send(:remove_const, :SnackOrder) if defined?(SnackOrder)\nclass SnackOrder < Schematist::Schema\n#{fields}\nend\n#{ask}"
end
SIDE2_FIELDS = "  string :snack, enum: %w[bacon berries eggs]\n  integer :count"
SIDE2_SCHEMA = [
  [SIDE2_ORDER.(SIDE2_FIELDS, ""), 0],
  [SIDE2_ORDER.(SIDE2_FIELDS, %(RubyLLM.chat.ask("Chunky would like 3 eggs, please.").content)), 0],
  [SIDE2_ORDER.(SIDE2_FIELDS, %(puts RubyLLM.chat.with_schema(SnackOrder).ask("Chunky would like 3 eggs, please.").parsed)), 1],
  [SIDE2_ORDER.(SIDE2_FIELDS, %(RubyLLM.chat.with_schema(SnackOrder).ask("Chunky would like 3 eggs, please.").content)), 2],
  [SIDE2_ORDER.("  string :snack\n  integer :count"), 3],
  [SIDE2_ORDER.("  string :snack, enum: %w[bacon eggs]\n  integer :count"), 3],
  [SIDE2_ORDER.("  string :snack, enum: %w[bacon berries eggs]\n  string :count"), 4],
  [SIDE2_ORDER.("  string :snack, enum: %w[bacon berries eggs]"), 4]
].freeze
SIDE2_SCHEMA_DE = IN_GERMAN.(SIDE2_SCHEMA, { SnackOrder: "Snackbestellung", count: "anzahl", bacon: "speck", berries: "beeren" }).map do |c, k|
  [c.gsub("Chunky would like 3 eggs, please.", "Chunky möchte bitte 3 Eier.").gsub("eggs]", "eier]"), k]
end.freeze
FEEDBACK_WRONG["llm-schema"] = { "en" => SIDE2_SCHEMA, "de" => SIDE2_SCHEMA_DE }

# llm-rag: puts, only the note, a chat without it, the note between single
# quotes, instructions that do not say what the note is, a fixed question
SIDE2_RAG = lambda do |body|
  %(#{SIDE2_LLM}def shop_answer(question, texts, vectors)\n#{body}\nend\nshop_answer("When is the shop open?", faq, faq_vectors))
end
SIDE2_NOTE = "  note = closest(question, texts, vectors)\n"
SIDE2_RAGS = [
  [SIDE2_RAG.(%(#{SIDE2_NOTE}  puts RubyLLM.chat.with_instructions("Answer from these notes:\\n\#{note}").ask(question).content)), 0],
  [SIDE2_RAG.("  closest(question, texts, vectors)"), 1],
  [SIDE2_RAG.("  # RubyLLM.chat.with_instructions\n#{SIDE2_NOTE}  note"), 1],
  [SIDE2_RAG.(%(#{SIDE2_NOTE}  RubyLLM.chat.with_instructions('Answer from these notes: \#{note}').ask(question).content)), 2],
  [SIDE2_RAG.("  RubyLLM.chat.ask(question).content"), 3],
  [SIDE2_RAG.(%(#{SIDE2_NOTE}  RubyLLM.chat.with_instructions("Answer from these notes.").ask(question).content)), 3],
  [SIDE2_RAG.("#{SIDE2_NOTE}  RubyLLM.chat.with_instructions(note).ask(question).content"), 3],
  [SIDE2_RAG.(%(  note = closest("When is the shop open?", texts, vectors)\n  RubyLLM.chat.with_instructions("Answer from these notes:\\n\#{note}").ask("When is the shop open?").content)), 4]
].freeze
SIDE2_RAGS_DE = IN_GERMAN.(SIDE2_RAGS.map { |c, k| [c.gsub("When is the shop open?", "Wann ist der Laden offen?"), k] },
                           { shop_answer: "laden_antwort", question: "frage", texts: "texte", vectors: "vektoren", closest: "naechster", faq_vectors: "faq_vektoren", note: "notiz" })
                         .map { |c, k| [c.gsub("Answer from these notes", "Antworte mit Hilfe dieser Notizen"), k] }.freeze
FEEDBACK_WRONG["llm-rag"] = { "en" => SIDE2_RAGS, "de" => SIDE2_RAGS_DE }
