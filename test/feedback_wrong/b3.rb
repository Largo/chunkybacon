# Wrong answers for the bonus exercises of geheimschrift, gitter,
# zahlensysteme, brueche, fehler, ausnahmen, rekursion, knobeln,
# enumeratoren, turtle and sortierverfahren. The German samples are the
# English ones with the lesson's German names put in (IN_GERMAN).
B3_DEF = ->(head, body, call) { "def #{head}\n#{body.gsub(/^(?=.)/, "  ")}\nend\n\n#{call}" }

# geheimschrift: key typed in, and the message; join forgotten in the search;
# searched forwards; decoded with the key itself, without join, not at all
B3_FIND = %(intercepted = "esp qzi pled mlnzy"\nkey = (1..25).find { |k| intercepted.chars.map { |c| shift_letter(c, -k) }.join.include?("bacon") }\n)
B3_GEHEIM = [
  [%(intercepted = "esp qzi pled mlnzy"\nkey = 11\nplain = intercepted.chars.map { |c| shift_letter(c, -key) }.join), 0],
  [%(#{B3_FIND}plain = "the fox eats bacon"), 0],
  [%(#{B3_FIND.sub(".join", "")}key), 1],
  [B3_FIND.sub("-k)", "k)") + "plain = intercepted.chars.map { |c| shift_letter(c, key) }.join", 2],
  [B3_FIND + "plain = intercepted.chars.map { |c| shift_letter(c, key) }.join", 3],
  [B3_FIND + "plain = intercepted.chars.map { |c| shift_letter(c, -key) }", 3],
  [B3_FIND + "key", 3]
].freeze
FEEDBACK_WRONG["geheimschrift#bonus"] = {
  "en" => B3_GEHEIM,
  "de" => IN_GERMAN.(B3_GEHEIM, { "the fox eats bacon": "der fuchs isst speck", "esp qzi pled mlnzy": "opc qfnsd tdde dapnv", bacon: "speck",
                                  intercepted: "abgefangen", shift_letter: "verschieben", key: "schluessel", plain: "klartext" })
}

# gitter: each for map, in both loops and outside only; mines counted too;
# a dot left for 0, and nothing; row and column swapped
B3_MINES = <<~RUBY
  def mine_counts(field)
    field.map.with_index do |line, r|
      line.map.with_index do |cell, c|
        cell == "*" ? "*" : around(field, r, c).count("*")
      end
    end
  end

  puts mine_counts(["*...", "..*.", "...."].map(&:chars)).map(&:join)
RUBY
B3_GITTER = [
  [B3_MINES.gsub("map.with_index", "each_with_index"), 0], [B3_MINES.sub("map.with_index", "each_with_index"), 0],
  [B3_MINES.sub('cell == "*" ? "*" : ', ""), 1],
  [B3_MINES.sub('cell == "*" ? "*" : around(field, r, c).count("*")', %(n = around(field, r, c).count("*")\n      cell == "*" || n == 0 ? cell : n)), 2],
  [B3_MINES.sub('cell == "*" ? "*" : around(field, r, c).count("*")', %("*" if cell == "*")), 2],
  [B3_MINES.sub("around(field, r, c)", "around(field, c, r)"), 3]
].freeze
FEEDBACK_WRONG["gitter#bonus"] = { "en" => B3_GITTER, "de" => IN_GERMAN.(B3_GITTER, { mine_counts: "minen_zaehlen", field: "feld", line: "reihe", cell: "zelle", around: "ringsum" }) }

# zahlensysteme: 0 taken for false; no join; zeros at the front missing, in
# binary and in octal; counted up, the letters mirrored, and both
B3_MODE = ->(body) { B3_DEF.("permissions(mode)", body, "permissions(0o754)") }
B3_ZAHLEN = [
  [B3_MODE.(%(8.downto(0).map { |i| mode[i] ? "rwx"[(8 - i) % 3] : "-" }.join)), 0],
  [B3_MODE.(%(8.downto(0).map { |i| mode[i] == 1 ? "rwx"[(8 - i) % 3] : "-" })), 1],
  [B3_MODE.(%(mode.to_s(2).chars.map.with_index { |b, i| b == "1" ? "rwx"[i % 3] : "-" }.join)), 2],
  [B3_MODE.(%(mode.to_s(8).chars.map { |d| %w[--- --x -w- -wx r-- r-x rw- rwx][d.to_i] }.join)), 2],
  [B3_MODE.(%(0.upto(8).map { |i| mode[i] == 1 ? "rwx"[i % 3] : "-" }.join)), 3],
  [B3_MODE.(%(8.downto(0).map { |i| mode[i] == 1 ? "rwx"[i % 3] : "-" }.join)), 3],
  [B3_MODE.(%((0..8).map { |i| mode[i] == 1 ? "rwx"[(8 - i) % 3] : "-" }.join)), 3]
].freeze
FEEDBACK_WRONG["zahlensysteme#bonus"] = { "en" => B3_ZAHLEN, "de" => IN_GERMAN.(B3_ZAHLEN, { permissions: "rechte", mode: "modus" }) }

# brueche: one case for all; the whole part 0 minded only; no return in front
# of the whole number; the number itself for 4/2, and for 3/4
B3_Q = ->(body) { B3_DEF.("mixed_number(q)", "whole, rest = q.numerator.divmod(q.denominator)\n#{body}", "mixed_number(9/8r)") }
B3_LAST = '"#{whole} #{rest}/#{q.denominator}"'
B3_SMALL = %(return "\#{rest}/\#{q.denominator}" if whole == 0\n)
B3_BRUECHE = [
  [B3_Q.(B3_LAST), 0], [B3_Q.("return whole.to_s if rest == 0\n#{B3_LAST}"), 0],
  [B3_Q.(B3_SMALL + B3_LAST), 1], [B3_Q.("whole.to_s if rest == 0\n" + B3_SMALL + B3_LAST), 1],
  [B3_Q.("return whole if rest == 0\n" + B3_SMALL + B3_LAST), 2], [B3_Q.("return whole.to_s if rest == 0\nreturn q if whole == 0\n#{B3_LAST}"), 2]
].freeze
FEEDBACK_WRONG["brueche#bonus"] = { "en" => B3_BRUECHE, "de" => IN_GERMAN.(B3_BRUECHE, { mixed_number: "gemischte_zahl", whole: "ganz" }) }

# fehler: the average typed in, the sum too, the numbers added by hand; the
# loop mended only, and to_f too late; the division mended only, `=+`, and
# only the p that shows the values
B3_BUG = "strips = [3, 5, 2, 7]\ntotal = 0\nstrips.each do |s|\n  total = s\nend\naverage = total / strips.length"
B3_FEHLER = [
  [B3_BUG.sub("total / strips.length", "4.25"), 0], [B3_BUG.sub("total / strips.length", "(3 + 5 + 2 + 7) / 4.0   # total += s"), 0],
  ["strips = [3, 5, 2, 7]\ntotal = 17\naverage = total / 4.0", 0],
  [B3_BUG.sub("total = s", "total += s"), 1], [B3_BUG.sub("total = s", "total += s").sub(/total \/.*/, "(total / strips.length).to_f"), 1],
  [B3_BUG + ".to_f", 2], [B3_BUG.sub("total = s", "total =+ s") + ".to_f", 2], [B3_BUG.sub("total = s", "total = s\n  p total"), 2]
].freeze
FEEDBACK_WRONG["fehler#bonus"] = { "en" => B3_FEHLER, "de" => IN_GERMAN.(B3_FEHLER, { strips: "streifen", total: "summe", average: "schnitt" }) }

# ausnahmen: caught where it is raised, and the message returned; raise with
# a text only, StandardError; rescue around the whole map; the message printed
B3_ORDERS = <<~'RUBY'
  def read_strips(text)
    count = Integer(text)
    raise ArgumentError, "too much bacon: #{count}" if count > 10

    count
  end

  def take_orders(texts)
    texts.map do |text|
      read_strips(text)
    rescue ArgumentError => e
      e.message
    end
  end

  p take_orders(["3", "50", "bacon"])
RUBY
B3_AUSNAHMEN = [
  [B3_ORDERS.sub("  count\nend", "  count\nrescue ArgumentError => e\n  e.message\nend"), 0],
  [B3_ORDERS.sub("raise ArgumentError,", "return"), 0],
  [B3_ORDERS.sub("raise ArgumentError,", "raise").sub("rescue ArgumentError", "rescue"), 1],
  [B3_ORDERS.sub("raise ArgumentError", "raise StandardError").sub("rescue ArgumentError", "rescue"), 1],
  [B3_ORDERS.sub("    read_strips(text)\n  rescue ArgumentError => e\n    e.message\n  end\n", "    read_strips(text)\n  end\nrescue ArgumentError => e\n  e.message\n"), 2],
  [B3_ORDERS.sub("    e.message", "    puts e.message"), 3]
].freeze
FEEDBACK_WRONG["ausnahmen#bonus"] = { "en" => B3_AUSNAHMEN, "de" => IN_GERMAN.(B3_AUSNAHMEN, { read_strips: "streifen_lesen", take_orders: "bestellungen", count: "anzahl", texts: "texte",
                                                                                          "too much bacon": "zu viel Speck", bacon: "Speck" }) }

# rekursion: flatten; one layer only; map for flat_map, << for +, each; the
# single thing not in a list
B3_UNBOX = ->(many, one = "[thing]") { B3_DEF.("unbox(thing)", "if thing.is_a?(Array)\n  #{many}\nelse\n  #{one}\nend", "unbox([1, [2, [3, [4]]], 5])") }
B3_REKURSION = [
  ["def unbox(thing)\n  [thing].flatten\nend\n\nunbox([1, [2, [3, [4]]], 5])", 0],
  [B3_UNBOX.("thing.flat_map { |inner| inner }"), 1],
  [B3_UNBOX.("thing.map { |inner| unbox(inner) }"), 2], [B3_UNBOX.("result = []\n  thing.each { |inner| result << unbox(inner) }\n  result"), 2],
  [B3_UNBOX.("thing.each { |inner| unbox(inner) }"), 2],
  [B3_UNBOX.("thing.flat_map { |inner| unbox(inner) }", "thing"), 3]
].freeze
FEEDBACK_WRONG["rekursion#bonus"] = { "en" => B3_REKURSION, "de" => IN_GERMAN.(B3_REKURSION, { unbox: "auspacken", thing: "ding", inner: "inneres" }) }

# knobeln: the loop's own value, for each and upto; the smaller prime alone;
# only one of the two tested; the half left out, and begun at 3
B3_GOLD = ->(body) { B3_DEF.("goldbach(n)", body, "p goldbach(28)") }
B3_KNOBELN = [
  [B3_GOLD.("(2..n / 2).each do |a|\n  [a, n - a] if prime?(a) && prime?(n - a)\nend"), 0],
  [B3_GOLD.("2.upto(n / 2) do |a|\n  p [a, n - a] if prime?(a) && prime?(n - a)\nend"), 0],
  [B3_GOLD.("(2..n / 2).find { |a| prime?(a) && prime?(n - a) }"), 1],
  [B3_GOLD.("a = (2..n / 2).find { |x| prime?(x) }\n[a, n - a]"), 2],
  [B3_GOLD.("a = (2...n / 2).find { |x| prime?(x) && prime?(n - x) }\n[a, n - a]"), 3],
  [B3_GOLD.("3.step(n, 2) { |a| return [a, n - a] if prime?(a) && prime?(n - a) }"), 3]
].freeze
FEEDBACK_WRONG["knobeln#bonus"] = { "en" => B3_KNOBELN, "de" => IN_GERMAN.(B3_KNOBELN, { prime: "primzahl" }) }

# enumeratoren: printed in the method; take for first, and neither; >= for >,
# and counted from 1; an upper limit in place of lazy, the word in a comment
B3_JOURNEY = <<~RUBY
  def journey_length(n)
    steps = 0
    while n != 1
      n = n.even? ? n / 2 : 3 * n + 1
      steps += 1
    end
    steps
  end

  def long_journeys(count, steps)
    (1..).lazy.select { |n| journey_length(n) > steps }.first(count)
  end

  long_journeys(3, 100)
RUBY
B3_ENUM = [
  [B3_JOURNEY.sub("(1..)", "puts (1..)"), 0],
  [B3_JOURNEY.sub("first(count)", "take(count)"), 1], [B3_JOURNEY.sub(".first(count)", ""), 1],
  [B3_JOURNEY.sub("> steps", ">= steps"), 2], [B3_JOURNEY.sub("steps = 0", "steps = 1"), 2],
  [B3_JOURNEY.sub("(1..).lazy", "(1..1000)"), 3], [B3_JOURNEY.sub("(1..).lazy", "# (1..).lazy ... the first count start numbers\n  (1..1000)"), 3]
].freeze
FEEDBACK_WRONG["enumeratoren#bonus"] = { "en" => B3_ENUM, "de" => IN_GERMAN.(B3_ENUM, { journey_length: "reise_laenge", long_journeys: "lange_reisen", count: "anzahl", steps: "schritte" }) }

# turtle: 1080 / 7 in whole numbers; the five-pointed star copied, and with
# seven edges; once around, and twice; the turn outside the block, not divided
B3_STAR = ->(turn, times = 7) { "turtle do\n  color \"#d4a017\"\n  #{times}.times do\n    forward 150\n    right #{turn}\n  end\nend" }
B3_TURTLE = [
  [B3_STAR.("3 * 360 / 7"), 0], [B3_STAR.("144"), 1], [B3_STAR.("144", 5), 1],
  [B3_STAR.("360 / 7.0"), 2], [B3_STAR.("2 * 360 / 7.0"), 2],
  ["turtle do\n  7.times { forward 150 }\n  right 3 * 360 / 7.0\nend", 3], [B3_STAR.("3 * 360"), 3], [B3_STAR.("3 * 360 / 7.0", 6), 3]
].freeze
FEEDBACK_WRONG["turtle#bonus"] = { "en" => B3_TURTLE, "de" => B3_TURTLE }

# sortierverfahren: sort on the piles, and sort(&:…) in disguise; the piles
# left as they are; the pivot forgotten, equal cards lost; big before small
B3_QUICK = <<~RUBY
  def quicksort(list)
    return list if list.size <= 1
    pivot = list.first
    small, big = list.drop(1).partition { |c| c < pivot }
    quicksort(small) + [pivot] + quicksort(big)
  end

  quicksort([5, 2, 8, 1, 9, 3, 7, 4])
RUBY
B3_SORT = [
  [B3_QUICK.gsub(/quicksort\((small|big)\)/, '\1.sort'), 0], ["def quicksort(list)\n  [list].flat_map(&:sort)\nend\n\nquicksort([3, 1, 2])", 0],
  [B3_QUICK.gsub(/quicksort\((small|big)\)/, '\1'), 1],
  [B3_QUICK.sub(" + [pivot]", ""), 2], [B3_QUICK.sub(/  small, big.*\n/, "  small = list.select { |c| c < pivot }\n  big = list.select { |c| c > pivot }\n"), 2],
  [B3_QUICK.sub("c < pivot", "c > pivot"), 3], [B3_QUICK.sub("quicksort(small) + [pivot] + quicksort(big)", "quicksort(big) + [pivot] + quicksort(small)"), 3]
].freeze
FEEDBACK_WRONG["sortierverfahren#bonus"] = { "en" => B3_SORT, "de" => IN_GERMAN.(B3_SORT, { list: "liste", small: "kleine", big: "grosse" }) }
