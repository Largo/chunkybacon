# frozen_string_literal: true

# Wrong answers for the feedback of the bonus exercises from iteratoren to
# bloecke: [code, index of the entry that must answer it].

# iteratoren: no join (with map, and with first); the length for the word; sort
# and sort_by without the length; all typed in, and one value only
B2_WORDS = %(words = ["bacon", "egg", "coffee", "milk", "pancakes"]\n)
B2_INITIALS = %(initials = words.map { |word| word[0] }.join\n)
B2_LONGEST = %(longest = words.max_by { |word| word.length }\n)
B2_BY_LENGTH = %(by_length = words.sort_by { |word| word.length }\n)
B2_ITERATOREN = [
  [%(initials = words.map { |word| word[0] }\n) + B2_LONGEST + B2_BY_LENGTH, 0],
  [%(initials = words.map(&:chr)\n) + B2_LONGEST + B2_BY_LENGTH, 0],
  [B2_INITIALS + %(longest = words.map { |word| word.length }.max\n) + B2_BY_LENGTH, 1],
  [B2_INITIALS + B2_LONGEST + %(by_length = words.sort), 2],
  [B2_INITIALS + B2_LONGEST + %(by_length = words.sort_by { |word| word }), 2],
  [%(initials = "becmp"\nlongest = "pancakes"\nby_length = ["egg", "milk", "bacon", "coffee", "pancakes"]), 3],
  [B2_INITIALS + %(longest = "pancakes"   # max_by\n) + B2_BY_LENGTH, 3],
  [B2_INITIALS + B2_LONGEST + %(by_length = %w[egg milk bacon coffee pancakes]), 3]
].map { |code, k| [B2_WORDS + code, k] }.freeze
FEEDBACK_WRONG["iteratoren#bonus"] = {
  "en" => B2_ITERATOREN,
  "de" => IN_GERMAN.(B2_ITERATOREN, { words: "woerter", word: "wort", initials: "initialen", longest: "laengstes", by_length: "nach_laenge", becmp: "SEKBH",
                                      bacon: "Speck", egg: "Ei", coffee: "Kaffee", milk: "Brot", pancakes: "Honigbrot" })
}

# reduce: = for +=, and merge!; 1 added instead of the amount; recipes walked
# through instead of the week; typed in, also with the method in a comment
B2_RECIPES = <<~RUBY
  recipes = {
    "pancakes" => { "egg" => 2, "milk" => 3, "flour" => 2 },
    "omelette" => { "egg" => 3, "cheese" => 1 }
  }
  week = ["pancakes", "omelette", "pancakes"]
RUBY
B2_REDUCE = [
  [%(shopping = week.each_with_object({}) do |dish, list|\n  recipes[dish].each { |item, amount| list[item] = amount }\nend), 0],
  [%(shopping = week.each_with_object({}) { |dish, list| list.merge!(recipes[dish]) }), 0],
  [%(shopping = week.each_with_object(Hash.new(0)) do |dish, list|\n  recipes[dish].each { |item, amount| list[item] += 1 }\nend), 1],
  [%(shopping = recipes.each_with_object(Hash.new(0)) do |(dish, needs), list|\n  needs.each { |item, amount| list[item] += amount }\nend), 2],
  [%(shopping = Hash.new(0)\nrecipes.each_value { |needs| needs.each { |item, amount| shopping[item] += amount } }), 2],
  [%(shopping = { "egg" => 7, "milk" => 6, "flour" => 4, "cheese" => 1 }), 3],
  [%(# week.each_with_object\nshopping = { "egg" => 7, "milk" => 6, "flour" => 4, "cheese" => 1 }), 3]
].map { |code, k| [B2_RECIPES + code, k] }.freeze
FEEDBACK_WRONG["reduce#bonus"] = {
  "en" => B2_REDUCE,
  "de" => IN_GERMAN.(B2_REDUCE, { recipes: "rezepte", week: "woche", shopping: "einkauf", dish: "gericht", list: "liste", item: "zutat", amount: "menge", needs: "braucht",
                                  pancakes: "Pfannkuchen", omelette: "Omelett", egg: "Ei", milk: "Milch", flour: "Mehl", cheese: "Käse" })
}

# listen: no join in either half; letter before count; the count forgotten;
# typed in, both and one
B2_PACKED = %(packed = sizzle.chars.chunk_while { |a, b| a == b }.map { |run| "\#{run.size}\#{run.first}" }.join\n)
B2_UNPACKED = %(unpacked = secret.chars.each_slice(2).map { |count, letter| letter * count.to_i }.join\n)
B2_LISTEN = [
  [%(packed = sizzle.chars.chunk_while { |a, b| a == b }.map { |run| "\#{run.size}\#{run.first}" }\n) + B2_UNPACKED, 0],
  [B2_PACKED + %(unpacked = secret.chars.each_slice(2).map { |count, letter| letter * count.to_i }), 0],
  [B2_PACKED + %(unpacked = secret.chars.each_slice(2).to_a), 0],
  [%(packed = sizzle.chars.chunk_while { |a, b| a == b }.map { |run| "\#{run.first}\#{run.size}" }.join\n) + B2_UNPACKED, 1],
  [B2_PACKED + %(unpacked = secret.chars.each_slice(2).map { |count, letter| letter }.join), 2],
  [%(packed = "4s1i4z1l1e"\nunpacked = "chuuunky"), 3], [B2_PACKED + %(unpacked = "chuuunky"   # each_slice), 3]
].map { |code, k| [%(sizzle = "ssssizzzzle"\nsecret = "1c1h3u1n1k1y"\n) + code, k] }.freeze
FEEDBACK_WRONG["listen#bonus"] = {
  "en" => B2_LISTEN,
  "de" => IN_GERMAN.(B2_LISTEN, { sizzle: "zischen", secret: "geheim", packed: "gepackt", unpacked: "entpackt", run: "folge", count: "anzahl", letter: "zeichen",
                                  ssssizzzzle: "zzzzischhhh", "4s1i4z1l1e": "4z1i1s1c4h" })
}

# symbole: = for ||= (with the word, and with an empty array); ||= [word]
# alone; ||= [word] and << after it; typed in: at once, with %w, key by key
B2_EACH = ->(body) { %(words = %w[bacon egg banana eel apple]\ngroups = {}\nwords.each do |word|\n#{body.gsub(/^/, "  ")}\nend) }
B2_TYPED = ->(body) { %(words = %w[bacon egg banana eel apple]\n#{body}) }
B2_SYMBOLE = [
  [B2_EACH.(%(groups[word[0]] = [word])), 0], [B2_EACH.(%(groups[word[0]] = []\ngroups[word[0]] << word)), 0],
  [B2_EACH.(%(groups[word[0]] ||= [word])), 1], [B2_EACH.(%(groups[word[0]] ||= [] << word)), 1],
  [B2_EACH.(%(groups[word[0]] ||= [word]\ngroups[word[0]] << word)), 2],
  [B2_TYPED.(%(groups = { "b" => ["bacon", "banana"], "e" => ["egg", "eel"], "a" => ["apple"] })), 3],
  [B2_TYPED.(%(groups = { "b" => %w[bacon banana], "e" => %w[egg eel], "a" => %w[apple] })), 3],
  [B2_TYPED.(%(groups = {}\ngroups["b"] = ["bacon", "banana"]\ngroups["e"] = ["egg", "eel"]\ngroups["a"] = ["apple"])), 3],
  [B2_TYPED.(%(groups = {}\ngroups["b"] ||= []\ngroups["b"] << "bacon" << "banana"\ngroups["e"] = %w[egg eel]\ngroups["a"] = %w[apple])), 3]
].freeze
FEEDBACK_WRONG["symbole#bonus"] = {
  "en" => B2_SYMBOLE,
  "de" => IN_GERMAN.(B2_SYMBOLE, { words: "woerter", word: "wort", groups: "gruppen", bacon: "Speck", banana: "Senf", egg: "Ei", eel: "Essig", apple: "Apfel",
                                   '"b"': '"S"', '"e"': '"E"', '"a"': '"A"' })
}

# sortieren: the alphabet alone, also as the first key; the longest first, by
# minus and by reverse; bsearch asks == and <; find, and typed in
B2_MENU = %(menu = %w[bacon egg toast jam coffee tea]\nprices = [1, 3, 4, 7, 12, 18, 25, 40]\n)
B2_SORTED = %(sorted_words = menu.sort_by { |w| [w.length, w] }\n)
B2_BIG = %(first_big = prices.bsearch { |price| price >= 10 }\n)
B2_SORTIEREN = [
  [%(sorted_words = menu.sort\n) + B2_BIG, 0], [%(sorted_words = menu.sort_by { |w| [w, w.length] }\n) + B2_BIG, 0],
  [%(sorted_words = menu.sort_by { |w| [-w.length, w] }\n) + B2_BIG, 1], [%(sorted_words = menu.sort_by { |w| [w.length, w] }.reverse\n) + B2_BIG, 1],
  [B2_SORTED + %(first_big = prices.bsearch { |price| price == 10 }), 2], [B2_SORTED + %(first_big = prices.bsearch { |price| price < 10 }), 2],
  [B2_SORTED + %(first_big = prices.find { |price| price >= 10 }), 3], [B2_SORTED + %(first_big = prices.find { |price| price >= 10 }   # bsearch), 3],
  [%(sorted_words = ["egg", "jam", "tea", "bacon", "toast", "coffee"]\n) + B2_BIG, 3],
  [B2_SORTED + %(prices.bsearch { |price| price >= 10 }\nfirst_big = 12), 3]
].map { |code, k| [B2_MENU + code, k] }.freeze
FEEDBACK_WRONG["sortieren#bonus"] = {
  "en" => B2_SORTIEREN,
  "de" => IN_GERMAN.(B2_SORTIEREN, { menu: "karte", prices: "preise", price: "preis", sorted_words: "nach_laenge", first_big: "erste_grosse" })
          .map { |code, k| [code.sub("bacon egg toast jam coffee tea", "Speck Ei Toast Brot Kaffee Tee").sub('"egg", "jam", "tea", "bacon", "toast", "coffee"', '"Ei", "Tee", "Brot", "Speck", "Toast", "Kaffee"'), k] }.freeze
}

# regex: no groups; \d, \w and both without +; total: strings glued, numbers
# in an array; typed in: all, and the numbers alone
B2_REPORT = %(report = "Chunky: 3 strips, Kaz: 12 strips, Isi: 7 strips"\n)
B2_PAIRS = %(pairs = report.scan(/(\\w+): (\\d+)/)\n)
B2_SUM = "total = pairs.sum { |name, number| number.to_i }"
B2_REGEX = [
  [%(pairs = report.scan(/\\w+: \\d+/)\ntotal = pairs.sum { |pair| pair[/\\d+/].to_i }), 0], [%(pairs = report.scan(/\\w+: \\d+/)\ntotal = 22), 0],
  [%(pairs = report.scan(/(\\w+): (\\d)/)\n) + B2_SUM, 1], [%(pairs = report.scan(/(\\w): (\\d+)/)\n) + B2_SUM, 1], [%(pairs = report.scan(/(\\w): (\\d)/)\n) + B2_SUM, 1],
  [B2_PAIRS + %(total = pairs.sum("") { |name, number| number }), 2], [B2_PAIRS + %(total = pairs.map { |name, number| number.to_i }), 2],
  [%(pairs = [["Chunky", "3"], ["Kaz", "12"], ["Isi", "7"]]\n) + B2_SUM, 3], [B2_PAIRS + %(total = 22   # sum), 3], [B2_PAIRS + %(total = 3 + 12 + 7), 3]
].map { |code, k| [B2_REPORT + code, k] }.freeze
FEEDBACK_WRONG["regex#bonus"] = {
  "en" => B2_REGEX, "de" => IN_GERMAN.(B2_REGEX, { report: "bericht", strips: "Streifen", pairs: "paare", pair: "paar", total: "gesamt", number: "zahl" })
}

# formatieren: an array of lines; no break after the header and the dashes, and
# '\n' in single quotes; the header with a space in between, and padded to 10;
# a break after every line; the item lines typed in
B2_LINES = %(shopping = { "Bacon" => 4.5, "Bread" => 2, "Honey" => 6.8 }\nlines = shopping.map { |item, price| item.ljust(12) + format("%6.2f", price) }\n)
B2_HEAD = %("Item".ljust(12) + "Price".rjust(6))
B2_FORMATIEREN = [
  [B2_LINES + %(table = [#{B2_HEAD}, "-" * 18, *lines]), 0],
  [B2_LINES + %(table = #{B2_HEAD} + "-" * 18 + lines.join("\\n")), 0],
  [B2_LINES + %(table = #{B2_HEAD} + '\\n' + "-" * 18 + '\\n' + lines.join('\\n')), 0],
  [B2_LINES + %(table = "Item".ljust(12) + " " + "Price".rjust(6) + "\\n" + "-" * 18 + "\\n" + lines.join("\\n")), 1],
  [B2_LINES + %(table = "Item".ljust(10) + "Price".rjust(6) + "\\n" + "-" * 18 + "\\n" + lines.join("\\n")), 1],
  [B2_LINES + %(table = #{B2_HEAD} + "\\n" + "-" * 18 + "\\n"\nlines.each { |line| table += line + "\\n" }), 2],
  [B2_LINES + %(table = [#{B2_HEAD}, "-" * 18, "Bacon         4.50", "Bread         2.00", "Honey         6.80"].join("\\n")), 3]
].freeze
FEEDBACK_WRONG["formatieren#bonus"] = {
  "en" => B2_FORMATIEREN,
  "de" => IN_GERMAN.(B2_FORMATIEREN, { shopping: "einkauf", lines: "zeilen", line: "zeile", item: "artikel", price: "preis", table: "tabelle", Item: "Artikel", Price: "Preis",
                                       Bacon: "Speck", "Bread  ": "Brot   ", Bread: "Brot", Honey: "Honig" })
}

# unicode: :nfd without the gsub, and after it; the gsub without :nfd, and no
# gsub for accents at all; no downcase; sub for gsub; typed in
B2_DISHES = %(dishes = ["Crème brûlée", "Café au lait", "Éclair",\n          "Crêpe with bacon", "Jalapeño pizza"]\n)
B2_SLUGS = ->(steps) { B2_DISHES + %(slugs = dishes.map { |dish| dish#{steps} }) }
B2_UNICODE = [
  [B2_SLUGS.(%(.unicode_normalize(:nfd).downcase.gsub(" ", "-"))), 0],
  [B2_SLUGS.(%(.gsub(/\\p{Mn}/, "").unicode_normalize(:nfd).downcase.gsub(" ", "-"))), 0],
  [B2_SLUGS.(%(.gsub(/\\p{Mn}/, "").downcase.gsub(" ", "-"))), 1], [B2_SLUGS.(%(.downcase.gsub(" ", "-"))), 1],
  [B2_SLUGS.(%(.unicode_normalize(:nfd).gsub(/\\p{Mn}/, "").gsub(" ", "-"))), 2],
  [B2_SLUGS.(%(.unicode_normalize(:nfd).gsub(/\\p{Mn}/, "").downcase.sub(" ", "-"))), 2],
  [B2_DISHES + %(slugs = ["creme-brulee", "cafe-au-lait", "eclair", "crepe-with-bacon", "jalapeno-pizza"]), 3]
].freeze
FEEDBACK_WRONG["unicode#bonus"] = {
  "en" => B2_UNICODE,
  "de" => IN_GERMAN.(B2_UNICODE, { dishes: "gerichte", dish: "gericht", "with bacon": "mit Speck", "with-bacon": "mit-speck", "Jalapeño pizza": "Jalapeño-Pizza" })
}

# zeit: the dates kept; map for select; count and find; typed in
B2_ZEIT = [
  [%(unlucky = (1..12).map { |month| Date.new(2026, month, 13) }.select { |day| day.friday? }), 0],
  [%(unlucky = (Date.new(2026, 1, 1)..Date.new(2026, 12, 31)).select { |day| day.day == 13 && day.friday? }), 0],
  [%(unlucky = (1..12).map { |month| Date.new(2026, month, 13).friday? }), 1],
  [%(unlucky = (1..12).count { |month| Date.new(2026, month, 13).friday? }), 2], [%(unlucky = (1..12).find { |month| Date.new(2026, month, 13).friday? }), 2],
  [%(unlucky = [2, 3, 11]), 3], [%(unlucky = [2, 3, 11]   # select friday?), 3]
].map { |code, k| [%(require "date"\n) + code, k] }.freeze
FEEDBACK_WRONG["zeit#bonus"] = { "en" => B2_ZEIT, "de" => IN_GERMAN.(B2_ZEIT, { unlucky: "pechmonate", month: "monat" }) }

# methoden: puts in the branches, separate ifs, and no else; the name without
# #{}, in single quotes, and a fixed one; the branches in the wrong order,
# both ways; <= for <
B2_GREETING = ->(body) { %(def greeting_for(name, hour = 12)\n#{body.gsub(/^/, "  ")}\nend\n\ngreeting_for("Kaz", 9)) }
B2_IF = lambda do |first, second, texts = ["Good morning, \#{name}!", "Good afternoon, \#{name}!", "Good evening, \#{name}!"]|
  B2_GREETING.(%(if #{first}\n  "#{texts[0]}"\nelsif #{second}\n  "#{texts[1]}"\nelse\n  "#{texts[2]}"\nend))
end
B2_METHODEN = [
  [B2_IF.("hour < 12", "hour < 18").gsub(/^(\s+)"/, '\1puts "'), 0],
  [B2_GREETING.(%(if hour < 12\n  "Good morning, \#{name}!"\nend\nif hour >= 12 && hour < 18\n  "Good afternoon, \#{name}!"\nend\nif hour >= 18\n  "Good evening, \#{name}!"\nend)), 0],
  [B2_GREETING.(%(if hour < 12\n  "Good morning, \#{name}!"\nelsif hour < 18\n  "Good afternoon, \#{name}!"\nend)), 0],
  [B2_IF.("hour < 12", "hour < 18", ["Good morning, name!", "Good afternoon, name!", "Good evening, name!"]), 1],
  [B2_IF.("hour < 12", "hour < 18").gsub(/^(\s+)"(.*)"$/, "\\1'\\2'"), 1],
  [B2_IF.("hour < 12", "hour < 18", ["Good morning, Kaz!", "Good afternoon, Kaz!", "Good evening, Kaz!"]), 1],
  [B2_IF.("hour < 18", "hour < 12", ["Good afternoon, \#{name}!", "Good morning, \#{name}!", "Good evening, \#{name}!"]), 2],
  [B2_IF.("hour >= 12", "hour >= 18", ["Good afternoon, \#{name}!", "Good evening, \#{name}!", "Good morning, \#{name}!"]), 2],
  [B2_IF.("hour < 12", "hour <= 18"), 3], [B2_IF.("hour <= 12", "hour <= 18"), 3], [B2_IF.("hour <= 12", "hour < 18"), 3]
].freeze
FEEDBACK_WRONG["methoden#bonus"] = {
  "en" => B2_METHODEN,
  "de" => IN_GERMAN.(B2_METHODEN, { greeting_for: "tagesgruss", hour: "stunde", "Good morning": "Guten Morgen", "Good afternoon": "Guten Tag", "Good evening": "Guten Abend" })
}

# bloecke: select and filter_map; map with the answers, and with nil; each as
# the last line; no block_given?, and an empty array without a block
B2_SIFT = ->(body) { %(def sift(list)\n#{body.gsub(/^/, "  ")}\nend\n\nsift([3, 8, 12, 5]) { |n| n.even? }) }
B2_GIVEN = "return list unless block_given?\n"
B2_BLOECKE = [
  [B2_SIFT.(B2_GIVEN + "list.select { |x| yield(x) }"), 0], [B2_SIFT.(B2_GIVEN + "list.filter_map { |x| x if yield(x) }"), 0],
  [B2_SIFT.(B2_GIVEN + "list.map { |x| yield(x) }"), 1], [B2_SIFT.(B2_GIVEN + "list.map { |x| x if yield(x) }"), 1],
  [B2_SIFT.(B2_GIVEN + "kept = []\nlist.each { |x| kept << x if yield(x) }"), 2], [B2_SIFT.("list.each { |x| yield(x) }"), 2],
  [B2_SIFT.("kept = []\nlist.each { |x| kept << x if yield(x) }\nkept"), 3],
  [B2_SIFT.("return [] unless block_given?\nkept = []\nlist.each { |x| kept << x if yield(x) }\nkept"), 3]
].freeze
FEEDBACK_WRONG["bloecke#bonus"] = { "en" => B2_BLOECKE, "de" => IN_GERMAN.(B2_BLOECKE, { sift: "aussieben", list: "liste", kept: "behalten" }) }
