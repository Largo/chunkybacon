# Wrong answers for the bonus exercises of the first lessons: rechnen,
# variablen, strings, wenn, schleifen, muster, arrays, bereiche, zufall,
# hashes and mengen. The German samples are the English ones with the
# lesson's German names put in (IN_GERMAN).

# rechnen: whole-number division, rounded or not; no parentheses around the
# minus; 37.8 typed in, alone and with the division only in a comment; not
# rounded, rounded to a whole number, and round on the 9 alone
B1_RECHNEN = [
  ["((100 - 32) * 5 / 9).round(1)", 0], ["puts (100 - 32) * 5 / 9", 0], ["(100 - 32) * 5 / 9.round(1)", 0],
  ["(100 - 32 * 5 / 9.0).round(1)", 1], ["100 - 32 * 5 / 9", 1], ["puts 100 - 32 * 5 / 9.0", 1],
  ["37.8", 2], ["puts 37.8   # (100 - 32) * 5 / 9.0", 2], [%(puts "37.8 / C"), 2],
  ["(100 - 32) * 5 / 9.0", 3], ["((100 - 32) * 5 / 9.0).round", 3], ["(100 - 32) * 5 / 9.0.round(1)", 3], ["(100 - 32) * 5 / 9.0.round", 3]
].freeze
FEEDBACK_WRONG["rechnen#bonus"] = { "en" => B1_RECHNEN, "de" => B1_RECHNEN }

# variablen: one value overwritten, in both directions and with a helper that
# comes too late; nothing swapped; no total, or a total that is no sum; the
# values typed in, all of them and only one
B1_SWAP = "a = 1\nb = 2\n"
B1_VARIABLEN = [
  [B1_SWAP + "a = b\nb = a\ntotal = a + b", 0], [B1_SWAP + "b = a\na = b\ntotal = a + b", 0], [B1_SWAP + "a = b\nhelper = a\nb = helper\ntotal = a + b", 0],
  [B1_SWAP + "total = a + b", 1], [B1_SWAP + "helper = a\ntotal = a + b", 1],
  [B1_SWAP + "helper = a\na = b\nb = helper\ntotal = a - b", 2], [B1_SWAP + "helper = a\na = b\nb = helper\ntotal = [a, b]", 2],
  ["a = 2\nb = 1\n# swap a and b - with a helper variable\ntotal = 3   # a plus b", 3], [B1_SWAP + "a = 2\nb = 1\ntotal = a + b", 3],
  [B1_SWAP + "helper = a\na = b\nb = 1\ntotal = a + b", 3], [B1_SWAP + "helper = a\na = b\nb = helper\ntotal = 3", 3]
].freeze
FEEDBACK_WRONG["variablen#bonus"] = { "en" => B1_VARIABLEN, "de" => IN_GERMAN.(B1_VARIABLEN, { helper: "merker", total: "summe" }) }

# strings: backwards in small letters; the capital not ignored, on both sides
# and on one; palindrome holds the reversed word, or is not there yet; typed in
B1_STRINGS = lambda do |word, text, back, pal, len|
  start = %(#{word} = "#{text}"\n)
  reversed = "#{back} = #{word}.reverse\n"
  length = "#{len} = #{word}.length"
  [[start + "#{back} = #{word}.downcase.reverse\n#{pal} = #{back} == #{word}.downcase\n#{length}", 0],
   [start + "#{reversed}#{pal} = #{word} == #{back}\n#{length}", 1], [start + "#{reversed}#{pal} = #{word}.downcase == #{word}.reverse\n#{length}", 1],
   [start + "#{reversed}#{pal} = #{word}.downcase.reverse\n#{length}", 2], [start + "#{reversed}#{pal} = nil", 2],
   [start + %(#{back} = "#{text.reverse}"\n#{pal} = true\n#{len} = #{text.length}), 3],
   [start + "#{reversed}#{pal} = true\n#{length}", 3], [start + "#{reversed}#{pal} = #{word}.downcase == #{back}.downcase\n#{len} = #{text.length}", 3]].freeze
end
FEEDBACK_WRONG["strings#bonus"] = { "en" => B1_STRINGS.("word", "Racecar", "backwards", "palindrome", "length"),
                                    "de" => B1_STRINGS.("wort", "Lagerregal", "rueckwaerts", "palindrom", "laenge") }

# wenn: the answer not stored, shown or printed; puts after then; no when that
# fits (a comparison, quotes, a minus for the dots, an array around the
# range); the grade by if, typed in, and by case without ranges
B1_CASE = ->(head, whens, last = %("D")) { "points = 83\n#{head}case points\n#{whens.map { |w| "when #{w}\n" }.join}else #{last}\nend" }
B1_GRADES = ['90..100 then "A"', '80..89 then "B"', '70..79 then "C"'].freeze
B1_WENN = [
  [B1_CASE.("", B1_GRADES), 0], [B1_CASE.("", B1_GRADES.map { |w| w.sub("then", "then puts") }, %(puts "D")), 0],
  [B1_CASE.("grade = ", B1_GRADES.map { |w| w.sub("then", "then puts") }, %(puts "D")), 1],
  [B1_CASE.("grade = ", ['points >= 90 then "A"', 'points >= 80 then "B"', 'points >= 70 then "C"']), 2],
  [B1_CASE.("grade = ", ['"90..100" then "A"', '"80..89" then "B"', '"70..79" then "C"']), 2],
  [B1_CASE.("grade = ", ['90-100 then "A"', '80-89 then "B"', '70-79 then "C"']), 2],
  [B1_CASE.("grade = ", ['[90..100] then "A"', '[80..89] then "B"', '[70..79] then "C"']), 2],
  [%(points = 83\nif points >= 90\n  grade = "A"\nelsif points >= 80\n  grade = "B"\nelsif points >= 70\n  grade = "C"\nelse\n  grade = "D"\nend), 3],
  [%(points = 83\ngrade = "B"   # case points when 80..89), 3],
  [%(points = 83\ngrade = case\n        when points >= 90 then "A"\n        when points >= 80 then "B"\n        else "D"\n        end   # 80..89), 3]
].freeze
FEEDBACK_WRONG["wenn#bonus"] = { "en" => B1_WENN, "de" => IN_GERMAN.(B1_WENN, { points: "punkte", grade: "note" }) }

# schleifen: 15 lines by hand; "both" asked last, and the 5 first; separate
# ifs, and the number printed every time; from 0 with times and with a range
B1_ROUND = ->(loop, *tests) { "#{loop} do |i|\n#{tests.each_with_index.map { |(n, word), at| "  #{at.zero? ? "if" : "elsif"} i % #{n} == 0\n    puts \"#{word}\"\n" }.join}  else\n    puts i\n  end\nend" }
B1_BOTH, B1_THREE, B1_FIVE = [15, "bacon-egg"], [3, "bacon"], [5, "egg"]
B1_SCHLEIFEN = [
  [%w[1 2 bacon 4 egg bacon 7 8 bacon egg 11 bacon 13 14 bacon-egg].map { |line| %(puts "#{line}") }.join("\n"), 0],
  [B1_ROUND.("(1..15).each", B1_THREE, B1_FIVE, B1_BOTH), 1], [B1_ROUND.("1.upto(15)", B1_FIVE, B1_THREE), 1],
  [%((1..15).each do |i|\n  puts "bacon" if i % 3 == 0\n  puts "egg" if i % 5 == 0\n  puts "bacon-egg" if i % 15 == 0\n  puts i\nend), 2],
  [%((1..15).each do |i|\n  if i % 3 == 0\n    puts "bacon"\n  end\n  if i % 5 == 0\n    puts "egg"\n  else\n    puts i\n  end\nend), 2],
  [B1_ROUND.("15.times", B1_BOTH, B1_THREE, B1_FIVE), 3], [B1_ROUND.("(0..15).each", B1_BOTH, B1_THREE, B1_FIVE), 3]
].freeze
FEEDBACK_WRONG["schleifen#bonus"] = { "en" => B1_SCHLEIFEN, "de" => IN_GERMAN.(B1_SCHLEIFEN, { bacon: "Speck", egg: "Ei" }) }

# muster: seven rows by hand; the widest row twice; not centred, center's
# answer thrown away, and the wrong width; as many stars as the row's number
B1_DIAMOND = lambda do |from, stars, show|
  body = "do |row|\n  stars = \"*\" * #{stars}\n  #{show}\nend"
  "1.upto(4) #{body}\n#{from}.downto(1) #{body}"
end
B1_MUSTER = [
  [["   *", "  ***", " *****", "*******", " *****", "  ***", "   *"].map { |line| %(puts "#{line}") }.join("\n"), 0],
  [B1_DIAMOND.(4, "(2 * row - 1)", "puts stars.center(7)"), 1],
  [B1_DIAMOND.(3, "(2 * row - 1)", "puts stars"), 2], [B1_DIAMOND.(3, "(2 * row - 1)", "stars.center(7)\n  puts stars"), 2],
  [B1_DIAMOND.(3, "(2 * row - 1)", "puts stars.center(9)"), 2],
  [B1_DIAMOND.(3, "row", "puts stars.center(7)"), 3], [B1_DIAMOND.(3, "2 * row", "puts stars.center(7)"), 3]
].freeze
FEEDBACK_WRONG["muster#bonus"] = { "en" => B1_MUSTER, "de" => IN_GERMAN.(B1_MUSTER, { row: "zeile", stars: "sterne" }) }

# arrays: count without the word; uniq without sort, and sort's result thrown
# away; both ends glued to one string, and taken from the sorted list; typed
# in, all three, only one, and behind a comment that names uniq
B1_LIST = %(shopping = ["bacon", "egg", "toast", "bacon", "coffee", "egg", "bacon"]\n)
B1_UNIQ = "no_duplicates = shopping.uniq.sort\n"
B1_COUNT = %(bacon_count = shopping.count("bacon")\n)
B1_ENDS = "first_last = [shopping.first, shopping.last]"
B1_ARRAYS = [
  [B1_LIST + B1_UNIQ + "bacon_count = shopping.count\n" + B1_ENDS, 0],
  [B1_LIST + "no_duplicates = shopping.uniq\n" + B1_COUNT + B1_ENDS, 1], [B1_LIST + "no_duplicates = shopping.uniq\nno_duplicates.sort\n" + B1_COUNT + B1_ENDS, 1],
  [B1_LIST + B1_UNIQ + B1_COUNT + "first_last = shopping.first + shopping.last", 2],
  [B1_LIST + B1_UNIQ + B1_COUNT + "first_last = [no_duplicates.first, no_duplicates.last]", 2],
  [B1_LIST + %(no_duplicates = ["bacon", "coffee", "egg", "toast"].sort   # uniq\n) + B1_COUNT + B1_ENDS, 3],
  [B1_LIST + B1_UNIQ + "bacon_count = 3\n" + B1_ENDS, 3], [B1_LIST + B1_UNIQ + B1_COUNT + %(first_last = ["bacon", "bacon"]), 3]
].freeze
B1_ARRAYS_DE = IN_GERMAN.(B1_ARRAYS, { shopping: "einkauf", no_duplicates: "ohne_doppelte", bacon_count: "anzahl_speck", first_last: "erster_letzter",
                                       bacon: "Speck", egg: "Ei", toast: "Toast", coffee: "Kaffee" })
                       .map { |code, k| [code.sub('["Speck", "Kaffee", "Ei", "Toast"]', '["Ei", "Kaffee", "Speck", "Toast"]'), k] }.freeze
FEEDBACK_WRONG["arrays#bonus"] = { "en" => B1_ARRAYS, "de" => B1_ARRAYS_DE }

# bereiche: the variable made inside the block; the day stored after the
# break; the day compared with 100; 14 typed in, under the starter's comment
B1_SAVE = ->(test, body, head = "first_day = nil\n") { "#{head}(1..).each do |day|\n#{test}#{body}end" }
B1_BEREICHE = [
  [B1_SAVE.("  if (1..day).sum >= 100\n", "    first_day = day\n    break\n  end\n", ""), 0],
  [B1_SAVE.("  break if (1..day).sum >= 100\n", "  first_day = day\n"), 1],
  [B1_SAVE.("  if day >= 100\n", "    first_day = day\n    break\n  end\n"), 2],
  ["first_day = 14   # the first day with 100 francs or more\n# walk through (1..) and stop with break", 3], [%(first_day = 14\nputs "(1..) break"), 3]
].freeze
FEEDBACK_WRONG["bereiche#bonus"] = { "en" => B1_BEREICHE, "de" => IN_GERMAN.(B1_BEREICHE, { first_day: "erster_tag", day: "tag" }) }

# zufall: two flips from sample(10), times without map, a single flip; a
# number twice (seeded); not sorted (seeded); typed in: both, only the
# numbers, only the coins
B1_DRAW = "numbers = (1..10).to_a.sample(3).sort\n"
B1_FLIP = %(coins = 10.times.map { ["heads", "tails"].sample })
B1_ZUFALL = [
  [B1_DRAW + %(coins = ["heads", "tails"].sample(10)), 0], [B1_DRAW + %(coins = 10.times { ["heads", "tails"].sample }), 0], [B1_DRAW + %(coins = ["heads", "tails"].sample), 0],
  ["srand(8)\nnumbers = 3.times.map { rand(1..2) }.sort\n" + B1_FLIP, 1], ["srand(3)\nnumbers = 3.times.map { rand(1..2) }\n" + B1_FLIP, 1],
  ["srand(42)\nnumbers = (1..10).to_a.sample(3)\n" + B1_FLIP, 2],
  [%(numbers = [2, 5, 9]   # sample(3)\ncoins = ["heads"] * 10), 3], ["numbers = [2, 5, 9]\n" + B1_FLIP, 3],
  [B1_DRAW + %(coins = ["heads", "tails", "heads", "tails", "heads", "tails", "heads", "tails", "heads", "tails"]), 3]
].freeze
FEEDBACK_WRONG["zufall#bonus"] = { "en" => B1_ZUFALL, "de" => IN_GERMAN.(B1_ZUFALL, { numbers: "zahlen", coins: "muenzen", heads: "Kopf", tails: "Zahl" }) }

# hashes: = 1 in place of += 1; the count in place of the word; max over the
# words, and over the pairs; typed in: both, only the word, only the hash
B1_WORDS = "words = %w[bacon egg bacon toast egg bacon]\n"
B1_TALLY = "tally = Hash.new(0)\nwords.each { |word| tally[word] += 1 }\n"
B1_HASHES = [
  [B1_WORDS + "tally = {}\nwords.each { |word| tally[word] = 1 }\nmost_common = tally.key(tally.values.max)", 0],
  [B1_WORDS + B1_TALLY + "most_common = tally.values.max", 1],
  [B1_WORDS + B1_TALLY + "most_common = tally.keys.max", 2], [B1_WORDS + B1_TALLY + "most_common = words.max", 2], [B1_WORDS + B1_TALLY + "most_common = tally.max", 2],
  [B1_WORDS + %(tally = { "bacon" => 3, "egg" => 2, "toast" => 1 }   # words.each\nmost_common = "bacon"), 3],
  [B1_WORDS + B1_TALLY + %(most_common = "bacon"), 3],
  [B1_WORDS + %(tally = { "bacon" => 3, "egg" => 2, "toast" => 1 }\nmost_common = tally.key(tally.values.max)), 3]
].freeze
FEEDBACK_WRONG["hashes#bonus"] = { "en" => B1_HASHES, "de" => IN_GERMAN.(B1_HASHES, { words: "woerter", word: "wort", tally: "zaehlung", most_common: "haeufigstes",
                                                                                     bacon: "speck", egg: "ei" }) }

# mengen: the capitals not turned into small letters; the missing letters
# still a set, and an array; subset? the wrong way round, and ==; typed in:
# both, and one of the two
B1_MENGEN = lambda do |start, sentence, other, pangram, missing, letters|
  start += %(alphabet = ("a".."z").to_set\n)
  is = "#{pangram} = alphabet.subset?(#{sentence}.downcase.chars.to_set)\n"
  rest = "(alphabet - #{other}.downcase.chars.to_set)"
  [[start + is + "#{missing} = (alphabet - #{other}.chars.to_set).sort.join", 0],
   [start + is + "#{missing} = #{rest}", 1], [start + is + "#{missing} = #{rest}.sort", 1],
   [start + "#{pangram} = #{sentence}.downcase.chars.to_set.subset?(alphabet)\n#{missing} = #{rest}.sort.join", 2],
   [start + "#{pangram} = alphabet == #{sentence}.downcase.chars.to_set\n#{missing} = #{rest}.sort.join", 2],
   [start + %(#{pangram} = true\n#{missing} = "#{letters}"), 3], [start + is + %(#{missing} = "#{letters}"   # #{rest}), 3],
   [start + "#{pangram} = true\n#{missing} = #{rest}.sort.join", 3]].freeze
end
FEEDBACK_WRONG["mengen#bonus"] = {
  "en" => B1_MENGEN.(%(sentence = "The quick brown fox jumps over the lazy dog"\nother = "Chunky the fox jumps over the lazy dog"\n\n), "sentence", "other", "pangram", "missing", "biqw"),
  "de" => B1_MENGEN.(%(satz = "Franz jagt im komplett verwahrlosten Taxi quer durch Bayern"\nanderer = "Der Fuchs Chunky jagt im Taxi quer durch Bayern"\n\n), "satz", "anderer", "pangramm", "fehlen", "lopvwz")
}
