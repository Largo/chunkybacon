# Wrong answers for the lessons three, pptx, jpeg, rumale, daru, statistik,
# networkx, scarpe, ocran and tty. The German samples are the English ones
# with the lesson's German names put in (IN_GERMAN).

# three: the cubes in a scene of another name; no cube, and cubes built but
# not added; one cube added three times, and two; all at one height, and two
# of three; shown nowhere, and the demo's scene shown
SIDE1_CUBE = "Three::Mesh.new(Three::BoxGeometry.new(1, 1, 1), Three::MeshStandardMaterial.new(color: 0xe8722a))"
SIDE1_TOWER = "tower = Three::Scene.new\ntower.add(Three::AmbientLight.new(0xffffff, 0.4))\n"
SIDE1_STACK = "3.times do |i|\n  block = #{SIDE1_CUBE}\n  block.position.y = i - 1.0\n  tower.add(block)\nend\n"
SIDE1_SHOW = "show_three tower, camera do\n  tower.rotation.y += 0.01\nend"
SIDE1_THREE = [
  [(SIDE1_TOWER + SIDE1_STACK + SIDE1_SHOW).gsub("tower", "stack"), 0],
  [SIDE1_TOWER + SIDE1_SHOW, 1],
  [SIDE1_TOWER + SIDE1_STACK.sub("  tower.add(block)\n", "") + SIDE1_SHOW, 1],
  [SIDE1_TOWER + "block = #{SIDE1_CUBE}\n3.times do |i|\n  block.position.y = i\n  tower.add(block)\nend\n" + SIDE1_SHOW, 2],
  [SIDE1_TOWER + SIDE1_STACK.sub("3.times", "2.times") + SIDE1_SHOW, 2],
  [SIDE1_TOWER + SIDE1_STACK.sub("  block.position.y = i - 1.0\n", "") + SIDE1_SHOW, 3],
  [SIDE1_TOWER + SIDE1_STACK.sub("i - 1.0", "i / 2") + SIDE1_SHOW, 3],
  [SIDE1_TOWER + SIDE1_STACK, 4], [SIDE1_TOWER + SIDE1_STACK + "show_three scene, camera", 4],
  ["tower = Three::Scene.new\n" + SIDE1_STACK + SIDE1_SHOW, 5]
].freeze
FEEDBACK_WRONG["three"] = { "en" => SIDE1_THREE, "de" => IN_GERMAN.(SIDE1_THREE, { tower: "turm", camera: "kamera", scene: "szene", block: "klotz" }) }

# pptx: not saved, and under the demo's name; the title slide alone, and saved
# before the others came (other words on it: the same bytes again within two
# seconds would not count as a new file); a blank slide; titles forgotten, on all and on one
SIDE1_MENU = %(menu = Pptx::Presentation.new_default\ncover = menu.slides.add(menu.slide_layouts["Title Slide"])\ncover.shapes.title.text = "Menu"\n)
SIDE1_COURSES = %(%w[Starters Mains].each do |course|\n  slide = menu.slides.add(menu.slide_layouts["Title and Content"])\n  slide.shapes.title.text = course\nend\n)
SIDE1_SAVE = %(menu.save("menu.pptx"))
SIDE1_PPTX = [
  [SIDE1_MENU + SIDE1_COURSES, 0], [SIDE1_MENU + SIDE1_COURSES + %(menu.save("chunky.pptx")), 0],
  [SIDE1_MENU + SIDE1_SAVE, 1], [SIDE1_MENU.sub('"Menu"', '"Our food"') + SIDE1_SAVE + "\n" + SIDE1_COURSES, 1],
  [SIDE1_MENU + SIDE1_COURSES + %(menu.slides.add(menu.slide_layouts["Blank"])\n) + SIDE1_SAVE, 2],
  [SIDE1_MENU + SIDE1_COURSES.sub("  slide.shapes.title.text = course\n", "  slide.placeholders[1].text_frame.text = course\n") + SIDE1_SAVE, 3],
  [SIDE1_MENU.sub(/^cover\.shapes.*\n/, "") + SIDE1_COURSES + SIDE1_SAVE, 3]
].freeze
FEEDBACK_WRONG["pptx"] = { "en" => SIDE1_PPTX, "de" => IN_GERMAN.(SIDE1_PPTX, { menu: "karte" }) }

# jpeg: shown but not written, and under another name; width and height
# swapped, and the demo's size; left and right for top and bottom; upside
# down; one colour, and the colours of the demo
SIDE1_CARD = lambda do |colour, size = "80, 60", ending = %(PureJPEG.encode(card).write("postcard.jpg"))|
  %(card = PureJPEG::Source::RawSource.new(#{size}) do |x, y|\n  #{colour}\nend\n#{ending})
end
SIDE1_HALVES = "y < 30 ? [100, 160, 230] : [60, 160, 60]"
SIDE1_JPEG = [
  [SIDE1_CARD.(SIDE1_HALVES, "80, 60", "show_image PureJPEG.encode(card)"), 0],
  [SIDE1_CARD.(SIDE1_HALVES, "80, 60", %(PureJPEG.encode(card).write("card.jpg"))), 0],
  [SIDE1_CARD.(SIDE1_HALVES, "60, 80"), 1], [SIDE1_CARD.(SIDE1_HALVES, "96, 64"), 1],
  [SIDE1_CARD.("x < 40 ? [100, 160, 230] : [60, 160, 60]"), 2], [SIDE1_CARD.("x < 30 ? [100, 160, 230] : [60, 160, 60]"), 2],
  [SIDE1_CARD.("y > 30 ? [100, 160, 230] : [60, 160, 60]"), 3],
  [SIDE1_CARD.("[100, 160, 230]"), 4], [SIDE1_CARD.("y < 60 ? [100, 160, 230] : [60, 160, 60]"), 4],
  [SIDE1_CARD.("y < 30 ? [255, 210, 60] : [60, 160, 60]"), 4]
].freeze
FEEDBACK_WRONG["jpeg"] = { "en" => SIDE1_JPEG, "de" => IN_GERMAN.(SIDE1_JPEG, { card: "karte", postcard: "postkarte" }) }

# rumale: the list predict gives, with and without to_a; joined as in the
# demo, and to_s; the 7 typed in, alone and with predict only in a comment;
# 1 for 16, 0 and 16 swapped, and the first picture of the file
SIDE1_SEVEN = %(#{RUMALE_SEVEN.sub("PIC", "seven")}pixels = seven.delete("\\n").chars.map { |c| c == "#" ? 16 : 0 }\n)
SIDE1_RUMALE = [
  [SIDE1_SEVEN + "digit = learner.predict(Numo::DFloat[pixels])", 0], [SIDE1_SEVEN + "digit = learner.predict(Numo::DFloat[pixels]).to_a", 0],
  [SIDE1_SEVEN + "digit = learner.predict(Numo::DFloat[pixels]).to_a.join", 1], [SIDE1_SEVEN + "digit = learner.predict(Numo::DFloat[pixels])[0].to_s", 1],
  [SIDE1_SEVEN + "digit = 7", 2], [SIDE1_SEVEN + "digit = 7   # learner.predict", 2], [SIDE1_SEVEN + "# learner.predict(Numo::DFloat[pixels])[0]\ndigit = 7", 2],
  [SIDE1_SEVEN.sub("? 16 : 0", "? 1 : 0") + "digit = learner.predict(Numo::DFloat[pixels])[0]", 3],
  [SIDE1_SEVEN.sub("? 16 : 0", "? 0 : 16") + "digit = learner.predict(Numo::DFloat[pixels])[0]", 3],
  [SIDE1_SEVEN + "digit = learner.predict(pictures)[0]", 3]
].freeze
FEEDBACK_WRONG["rumale"] = { "en" => SIDE1_RUMALE, "de" => IN_GERMAN.(SIDE1_RUMALE, { seven: "sieben", pixels: "pixel", digit: "ziffer", learner: "lerner", pictures: "bilder" }) }

# daru: no to_h; the whole table, also as a hash; the groups alone; rows
# counted, and the average; the result typed in, alone and with group_by only
# in a comment
SIDE1_SNACKS = lambda do |day, days, grams, names|
  %(snacks = Daru::DataFrame.new({ #{day}: #{days.inspect}, snack: #{names.inspect}, #{grams}: [120, 80, 150, 60, 90, 40] })\n)
end
SIDE1_DARU = lambda do |start, name, grams, bacon, berries, egg|
  typed = %(#{name} = { "#{bacon}" => 360, "#{berries}" => 120, "#{egg}" => 60 })
  [["group_by(:snack).sum[:#{grams}]", 0], ["group_by(:snack).size", 0],
   ["group_by(:snack).sum", 1], ["group_by(:snack).sum.to_h", 1], ["group_by(:snack)", 2],
   ["group_by(:snack).count[:#{grams}].to_h", 3], ["group_by(:snack).mean[:#{grams}].to_h", 3]]
    .map { |call, k| [%(#{start}#{name} = snacks.#{call}), k] } +
    [[start + typed, 4], [start + typed + "   # snacks.group_by(:snack)", 4]]
end
FEEDBACK_WRONG["daru"] = {
  "en" => SIDE1_DARU.(SIDE1_SNACKS.("day", %w[Mon Mon Tue Wed Wed Wed], "grams", %w[bacon berries bacon egg bacon berries]), "per_snack", "grams", "bacon", "berries", "egg"),
  "de" => SIDE1_DARU.(SIDE1_SNACKS.("tag", %w[Mo Mo Di Mi Mi Mi], "gramm", %w[Speck Beeren Speck Ei Speck Beeren]), "pro_snack", "gramm", "Speck", "Beeren", "Ei")
}

# statistik: 1 / 6 in whole numbers (cdf, pdf, and to_f too late); exactly 5;
# "at most" 4 and 5 without the 1 -; "at most 5" taken away; typed in, with
# the word in a comment, and an estimate by throwing. The names are the same
# in all languages.
SIDE1_STATISTIK = [
  ["1 - Distribution::Binomial.cdf(4, 20, 1 / 6)", 0], ["Distribution::Binomial.pdf(5, 20, 1/6)", 0],
  ["1 - Distribution::Binomial.cdf(4, 20, (1 / 6).to_f)", 0],
  ["Distribution::Binomial.pdf(5, 20, 1 / 6.0)", 1],
  ["Distribution::Binomial.cdf(4, 20, 1 / 6.0)", 2], ["Distribution::Binomial.cdf(5, 20, 1 / 6.0)", 2],
  ["1 - Distribution::Binomial.cdf(5, 20, 1 / 6.0)", 3],
  ["0.2313", 4], ["0.2313   # Binomial", 4],
  ["(srand(1); 10_000.times.count { 20.times.count { rand(1..6) == 6 } >= 5 } / 10_000.0)", 4]
].map { |sum, k| [%(require "distribution"\nchance = #{sum}), k] }.freeze
FEEDBACK_WRONG["statistik"] = { "en" => SIDE1_STATISTIK, "de" => SIDE1_STATISTIK }

# networkx: no path, and only the way that looks shortest; no weight, and the
# minutes under another name; only the way worked out; the stops counted; both
# typed in, with the word only in a comment
SIDE1_PATHS = ->(more) { %(wood = NetworkX::Graph.new\n[["den", "stream", 4], ["den", "clearing", 7], ["stream", "clearing", 2], ["stream", "henhouse", 9], ["clearing", "henhouse", 5]].each { |a, b, m| wood.add_edge(a, b#{more}) }\n) }
SIDE1_WAY = %(path = NetworkX.dijkstra_path(wood, "den", "henhouse")\n)
SIDE1_LENGTH = %(minutes = NetworkX.dijkstra_path_length(wood, "den", "henhouse"))
SIDE1_BY_HAND = %(path = ["den", "stream", "clearing", "henhouse"]\nminutes = 11)
SIDE1_NETWORKX = [
  ["wood = NetworkX::Graph.new\n" + SIDE1_BY_HAND, 0],
  [%(wood = NetworkX::Graph.new\nwood.add_edge("den", "stream", weight: 4)\nwood.add_edge("stream", "henhouse", weight: 9)\n) + SIDE1_WAY + SIDE1_LENGTH, 0],
  [SIDE1_PATHS.("") + SIDE1_WAY + SIDE1_LENGTH, 1], [SIDE1_PATHS.(", time: m") + SIDE1_WAY + SIDE1_LENGTH, 1],
  [SIDE1_PATHS.(", weight: m"), 2], [SIDE1_PATHS.(", weight: m") + SIDE1_WAY, 2],
  [SIDE1_PATHS.(", weight: m") + SIDE1_WAY + "minutes = path.size", 3],
  [SIDE1_PATHS.(", weight: m") + SIDE1_BY_HAND, 4], [SIDE1_PATHS.(", weight: m") + SIDE1_BY_HAND + "   # dijkstra", 4]
].freeze
FEEDBACK_WRONG["networkx"] = { "en" => SIDE1_NETWORKX,
                               "de" => IN_GERMAN.(SIDE1_NETWORKX, { wood: "wald", path: "weg", minutes: "minuten", den: "Fuchsbau", stream: "Bach", clearing: "Lichtung", henhouse: "Hühnerstall" }) }

# scarpe: no button, and no field; no title, and a para made only on the
# click; a button without a block; the field's name in quotes without #{}, and
# in single quotes; a greeting without the name, and a block left empty
SIDE1_APP = lambda do |click, title = %(title "Greeter"), field = %(@field = edit_line ""), para = %(@greeting = para "What's your name?")|
  lines = [title, field, para, click].compact.join("\n").gsub(/^/, "    ")
  %(show_shoes do\n  stack do\n#{lines}\n  end\nend)
end
SIDE1_CLICK = ->(line) { %(button "Greet me" do\n  #{line}\nend) }
SIDE1_GREET = SIDE1_CLICK.(%(@greeting.replace("Hello, \#{@field.text}!")))
SIDE1_SCARPE = [
  [SIDE1_APP.(nil), 0], [SIDE1_APP.(SIDE1_CLICK.(%(@greeting.replace("Hello!"))), %(title "Greeter"), nil), 0],
  [SIDE1_APP.(SIDE1_GREET, nil), 1], [SIDE1_APP.(SIDE1_CLICK.(%(para "Hello, \#{@field.text}!")), %(title "Greeter"), %(@field = edit_line ""), nil), 1],
  [SIDE1_APP.(%(button "Greet me")), 2], [SIDE1_APP.(%(button "Greet me"\n@greeting.replace("Hello, \#{@field.text}!"))), 2],
  [SIDE1_APP.(SIDE1_CLICK.(%(@greeting.replace("Hello, @field.text!")))), 3], [SIDE1_APP.(SIDE1_CLICK.(%(@greeting.replace('Hello, \#{@field.text}!')))), 3],
  [SIDE1_APP.(SIDE1_CLICK.(%(@greeting.replace("Hello, Chunky!")))), 4], [SIDE1_APP.(SIDE1_CLICK.(%(@greeting.text = "Hello!   \#{@field}"))), 4],
  [SIDE1_APP.(SIDE1_CLICK.("# @greeting.replace(@field.text)")), 4]
].freeze
FEEDBACK_WRONG["scarpe"] = { "en" => SIDE1_SCARPE, "de" => IN_GERMAN.(SIDE1_SCARPE, { field: "feld", greeting: "gruss" }) }

# ocran: puts, and nothing at all but a comment; only the .exe's case; next to
# the script always, and a bare file name; the .exe as a folder; no slash, and
# the folder alone
SIDE1_OCRAN = [
  [%(puts File.join(app_folder, "receipt.txt")), 0], [%(path = nil), 0],
  [%(File.join(File.dirname(ENV["OCRAN_EXECUTABLE"]), "receipt.txt")), 1],
  [%(File.join(File.dirname(ENV["OCRAN_EXECUTABLE"]), "receipt.txt") if ENV["OCRAN_EXECUTABLE"]), 1],
  [%(File.join(__dir__, "receipt.txt")), 2], [%("receipt.txt"), 2],
  [%(File.join(ENV["OCRAN_EXECUTABLE"] || __dir__, "receipt.txt")), 3],
  [%(app_folder + "receipt.txt"), 4], [%(app_folder), 4]
].map { |body, k| [%(def receipt_path\n  #{body}\nend), k] }.freeze
FEEDBACK_WRONG["ocran"] = { "en" => SIDE1_OCRAN, "de" => IN_GERMAN.(SIDE1_OCRAN, { receipt_path: "rechnungspfad", app_folder: "programmordner", receipt: "rechnung" }) }

# tty: the table itself, render without a style, and :ascii; items and numbers
# as rows; no header, and one of its own; the table drawn by hand, also with
# the class only in a comment
SIDE1_ROWS = %(rows: [["Bacon", 3], ["Pretzel", 2]])
SIDE1_BOX = "┌───────┬───┐\n│Item   │Qty│\n├───────┼───┤\n│Bacon  │3  │\n│Pretzel│2  │\n└───────┴───┘"
SIDE1_TTY = [
  [%(puts TTY::Table.new(header: ["Item", "Qty"], #{SIDE1_ROWS})), 0], [%(TTY::Table.new(header: ["Item", "Qty"], #{SIDE1_ROWS})), 0],
  [%(puts TTY::Table.new(header: ["Item", "Qty"], #{SIDE1_ROWS}).render(:ascii)), 0],
  [%(puts TTY::Table.new(header: ["Item", "Qty"], rows: [["Bacon", "Pretzel"], [3, 2]]).render(:unicode)), 1],
  [%(puts TTY::Table.new(#{SIDE1_ROWS}).render(:unicode)), 2], [%(puts TTY::Table.new(header: ["Snack", "Stock"], #{SIDE1_ROWS}).render(:unicode)), 2],
  [%(puts "#{SIDE1_BOX}"), 3], [%(# TTY::Table\nputs "#{SIDE1_BOX}"), 3]
].freeze
FEEDBACK_WRONG["tty"] = { "en" => SIDE1_TTY, "de" => IN_GERMAN.(SIDE1_TTY, { Item: "Artikel", Qty: "Menge", Bacon: "Speck", Pretzel: "Brezel" }) }
