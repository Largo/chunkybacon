# frozen_string_literal: true

# Wrong answers for the feedback of the bonus exercises of kombinatorik to
# operatoren: [code, index of the entry that must answer it]; a sample
# without an index only has to fail the check.
B4_FRESH = ->(names, code) { names.map { |n| "Object.send(:remove_const, :#{n}) if defined?(#{n})\n" }.join + code }

# kombinatorik: one team only; all pairs, or the best two; always three
# players; the difference without abs, and the largest one
B4_TEAMS = lambda do |last, size = "names.size / 2"|
  <<~RUBY
    strengths = { "Chunky" => 7, "Kaz" => 3, "Isi" => 5, "Bo" => 8, "Mo" => 2, "Lu" => 4 }
    def fair_teams(strengths)
      names = strengths.keys
      pairs = names.combination(#{size}).map { |team| [team, names - team] }
      gap = ->(one, two) { one.sum { |n| strengths[n] } - two.sum { |n| strengths[n] } }
      #{last}
    end
    fair_teams(strengths)
  RUBY
end
B4_KOMBINATORIK = [
  [B4_TEAMS.("pairs.min_by { |one, two| gap.(one, two).abs }.first"), 0],
  [B4_TEAMS.("names.combination(names.size / 2).min_by { |team| gap.(team, names - team).abs }"), 0],
  [B4_TEAMS.("pairs"), 1],
  [B4_TEAMS.("pairs.min_by(2) { |one, two| gap.(one, two).abs }"), 1],
  [B4_TEAMS.("pairs.min_by { |one, two| gap.(one, two).abs }", "3"), 2],
  [B4_TEAMS.("pairs.min_by { |one, two| gap.(one, two) }"), 3],
  [B4_TEAMS.("pairs.sort_by { |one, two| gap.(one, two) }.first"), 3]
].freeze
FEEDBACK_WRONG["kombinatorik#bonus"] = {
  "en" => B4_KOMBINATORIK,
  "de" => IN_GERMAN.(B4_KOMBINATORIK, { fair_teams: "faire_teams", strengths: "staerken", names: "namen", pairs: "paare" })
}

# backtracking: no nil after the loop; true for a solved grid; the number not
# taken back; 1 to 3 only, the solution not handed on; puts
B4_SUDOKU = lambda do |solved: "return grid unless r", numbers: "(1..4)", on: "return grid if solve_sudoku(grid)", back: "grid[r][c] = 0", last: "nil"|
  <<~RUBY
    puzzle = [[0, 0, 0, 3], [0, 4, 0, 0], [0, 0, 3, 0], [2, 0, 0, 0]]
    def allowed?(grid, r, c, n)
      return false if grid[r].include?(n)
      return false if grid.any? { |row| row[c] == n }
      r0 = r / 2 * 2
      c0 = c / 2 * 2
      ![grid[r0][c0], grid[r0][c0 + 1], grid[r0 + 1][c0], grid[r0 + 1][c0 + 1]].include?(n)
    end
    def solve_sudoku(grid)
      r = grid.index { |row| row.include?(0) }
      #{solved}
      c = grid[r].index(0)
      #{numbers}.each do |n|
        next unless allowed?(grid, r, c, n)
        grid[r][c] = n
        #{on}
        #{back}
      end
      #{last}
    end
    solve_sudoku(puzzle)
  RUBY
end
B4_BACKTRACKING = [
  [B4_SUDOKU.(last: ""), 0],
  [B4_SUDOKU.(back: "", last: ""), 0],
  [B4_SUDOKU.(solved: "return true unless r", on: "return true if solve_sudoku(grid)"), 1],
  [B4_SUDOKU.(back: ""), 2],
  [B4_SUDOKU.(numbers: "(1...4)"), 3],
  [B4_SUDOKU.(on: "solve_sudoku(grid)"), 3],
  [B4_SUDOKU.(solved: "return puts(grid.inspect) unless r"), 3]
].freeze
FEEDBACK_WRONG["backtracking#bonus"] = {
  "en" => B4_BACKTRACKING,
  "de" => IN_GERMAN.(B4_BACKTRACKING, { solve_sudoku: "sudoku_loesen", "allowed": "erlaubt", grid: "gitter", puzzle: "raetsel" })
}

# stapel: shift; right and left swapped; only + and *, with - as nil or as a
# number
B4_RPN = lambda do |right, left, operators = "+ - * /", minus = 'when "-" then left - right', slash = "else left / right"|
  <<~RUBY
    def rpn(text)
      stack = []
      text.split.each do |part|
        if %w[#{operators}].include?(part)
          #{right} = stack.#{left == "shift" ? "shift" : "pop"}
          #{right == "left" ? "right" : "left"} = stack.#{left == "shift" ? "shift" : "pop"}
          stack.push(case part
                     when "+" then left + right
                     when "*" then left * right
                     #{minus}
                     #{slash}
                     end)
        else
          stack.push(part.to_i)
        end
      end
      stack.last
    end
    rpn("3 4 + 2 *")
  RUBY
end
B4_STAPEL = [
  [B4_RPN.("right", "shift"), 0],
  [B4_RPN.("left", "shift"), 0],
  [B4_RPN.("left", "pop"), 1],
  [B4_RPN.("right", "pop", "+ - * /", "", ""), 2],
  [B4_RPN.("right", "pop", "+ * -", 'when "-" then left - right', ""), 2],
  [B4_RPN.("right", "pop", "+ *"), 2]
].freeze
FEEDBACK_WRONG["stapel#bonus"] = {
  "en" => B4_STAPEL,
  "de" => IN_GERMAN.(B4_STAPEL, { rpn: "upn", stack: "stapel", part: "teil", right: "rechts", left: "links" })
}

# labyrinth: the loop last, puts last; the maze itself painted, a flat copy;
# S or both ends painted over; no nil without a way
B4_TRAIL = lambda do |picture: "maze.map(&:dup)", start: 'cell = locate(maze, "G")', guard: "return nil unless dist[cell]", paint: 'picture[r][c] = "*" if picture[r][c] == "."', last: "picture"|
  <<~RUBY
    def bacon_trail(maze)
      start = locate(maze, "S")
      dist = { start => 0 }
      queue = [start]
      until queue.empty?
        cell = queue.shift
        open_neighbours(maze, cell).each do |n|
          next if dist.key?(n)
          dist[n] = dist[cell] + 1
          queue.push(n)
        end
      end
      #{start}
      picture = #{picture}
      #{guard}
      while dist[cell] > 0
        cell = open_neighbours(maze, cell).find { |n| dist[n] == dist[cell] - 1 }
        r, c = cell
        #{paint}
      end
      #{last}
    end
    puts bacon_trail(maze)
  RUBY
end
B4_LABYRINTH = [
  [B4_TRAIL.(last: ""), 0],
  [B4_TRAIL.(last: "puts picture"), 0],
  [B4_TRAIL.(picture: "maze.dup"), 1],
  [B4_TRAIL.(picture: "maze"), 1],
  [B4_TRAIL.(paint: 'picture[r][c] = "*"'), 2],
  [B4_TRAIL.(guard: ""), 3],
  [B4_TRAIL.(guard: "return picture unless dist[cell]"), 3]
].freeze
FEEDBACK_WRONG["labyrinth#bonus"] = {
  "en" => B4_LABYRINTH,
  "de" => IN_GERMAN.(B4_LABYRINTH, { bacon_trail: "speckspur", maze: "labyrinth", locate: "finde", open_neighbours: "freie_nachbarn", picture: "bild", G: "Z" })
}

# aehnlich: the loop last; the last row, the whole table; one letter of the
# two compared; plain Levenshtein, and the swap built on the wrong cell
B4_TYPO = lambda do |swap: "a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]", from: "table[i - 2][j - 2]", last: "table.last.last"|
  <<~RUBY
    def typo_distance(a, b)
      table = [(0..b.length).to_a]
      1.upto(a.length) do |i|
        row = [i]
        1.upto(b.length) do |j|
          cost = a[i - 1] == b[j - 1] ? 0 : 1
          best = [table[i - 1][j] + 1, row[j - 1] + 1, table[i - 1][j - 1] + cost].min
          best = [best, #{from} + 1].min if i > 1 && j > 1 && #{swap}
          row << best
        end
        table << row
      end
      #{last}
    end
    typo_distance("bcaon", "bacon")
  RUBY
end
B4_AEHNLICH = [
  [B4_TYPO.(last: ""), 0],
  [B4_TYPO.(last: "table.last"), 1],
  [B4_TYPO.(last: "table"), 1],
  [B4_TYPO.(swap: "a[i - 1] == b[j - 2]"), 2],
  [B4_TYPO.(swap: "a[i - 2] == b[j - 1]"), 2],
  [B4_TYPO.(swap: "false"), 3],
  [B4_TYPO.(from: "table[i - 1][j - 1]"), 3]
].freeze
FEEDBACK_WRONG["aehnlich#bonus"] = {
  "en" => B4_AEHNLICH,
  "de" => IN_GERMAN.(B4_AEHNLICH, { typo_distance: "tippfehler_abstand", table: "tabelle", row: "zeile", best: "bestes", cost: "kosten", bcaon: "Sepck", bacon: "Speck" })
}

# lebensspiel: the cell counted too; live_neighbours as in the task, a count
# that stops at the edge; 5 written in, rows and columns mixed up
B4_WRAPPED = lambda do |count, offsets = "[-1, 0, 1].product([-1, 0, 1]) - [[0, 0]]"|
  <<~RUBY
    def next_generation_wrapped(grid)
      rows = grid.length
      cols = grid[0].length
      offsets = #{offsets}
      rows.times.map do |r|
        cols.times.map do |c|
          n = #{count}
          n == 3 || (grid[r][c] == "#" && n == 2) ? "#" : "."
        end.join
      end
    end
    puts next_generation_wrapped(%w[....# ....# ....# ..... .....])
  RUBY
end
B4_LEBENSSPIEL = [
  [B4_WRAPPED.('offsets.count { |dr, dc| grid[(r + dr) % rows][(c + dc) % cols] == "#" }', "[-1, 0, 1].product([-1, 0, 1])"), 0],
  [B4_WRAPPED.("live_neighbours(grid, r, c)"), 1],
  [B4_WRAPPED.('offsets.count { |dr, dc| (0...rows).cover?(r + dr) && (0...cols).cover?(c + dc) && grid[r + dr][c + dc] == "#" }'), 1],
  [B4_WRAPPED.('offsets.count { |dr, dc| grid[(r + dr) % 5][(c + dc) % 5] == "#" }'), 2],
  [B4_WRAPPED.('offsets.count { |dr, dc| grid[(r + dr) % cols][(c + dc) % rows] == "#" }'), 2]
].freeze
FEEDBACK_WRONG["lebensspiel#bonus"] = {
  "en" => B4_LEBENSSPIEL,
  "de" => IN_GERMAN.(B4_LEBENSSPIEL, { next_generation_wrapped: "naechste_generation_rund", live_neighbours: "lebende_nachbarn", grid: "gitter", rows: "zeilen", cols: "spalten", offsets: "versatz" })
}

# markov: the array; n words after the first; sample without the generator,
# rand; no way out at an empty list, or at a word the table does not have
B4_BABBLE = lambda do |loop: "while words.length < n", followers: "table.fetch(words.last, [])", stop: "break if followers.empty?", draw: "followers.sample(random: random)", last: 'words.join(" ")'|
  <<~RUBY
    def babble(table, start, n, random)
      words = [start]
      #{loop}#{" do" if loop.end_with?("times")}
        followers = #{followers}
        #{stop}
        words << #{draw}
      end
      #{last}
    end
    babble(table, "the", 12, Random.new(24))
  RUBY
end
B4_MARKOV = [
  [B4_BABBLE.(last: "words"), 0],
  [B4_BABBLE.(loop: "n.times"), 1],
  [B4_BABBLE.(loop: "while words.length <= n"), 1],
  [B4_BABBLE.(draw: "followers.sample"), 2],
  [B4_BABBLE.(draw: "followers[rand(followers.size)]"), 2],
  [B4_BABBLE.(stop: ""), 3],
  [B4_BABBLE.(followers: "table[words.last]"), 3]
].freeze
FEEDBACK_WRONG["markov#bonus"] = {
  "en" => B4_MARKOV,
  "de" => IN_GERMAN.(B4_MARKOV, { babble: "plappern", table: "tabelle", words: "woerter", followers: "nachfolger", the: "der" })
}

# struct: a Struct; whole numbers divided; a bare number; by alone; the
# example's values typed in
B4_TEMPERATURE = lambda do |fahrenheit, warmer, base = "Data.define"|
  B4_FRESH.(["Temperature"], "Temperature = #{base}(:degrees) do\n  def fahrenheit\n    #{fahrenheit}\n  end\n\n  def warmer(by)\n    #{warmer}\n  end\nend\n\nTemperature.new(20).warmer(5)")
end
B4_STRUCT = [
  [B4_TEMPERATURE.("degrees * 9 / 5.0 + 32", "Temperature.new(degrees + by)", "Struct.new"), 0],
  [B4_TEMPERATURE.("degrees * 9 / 5 + 32", "with(degrees: degrees + by)"), 1],
  [B4_TEMPERATURE.("(degrees * 9 / 5 + 32).to_f", "with(degrees: degrees + by)"), 1],
  [B4_TEMPERATURE.("degrees * 9 / 5.0 + 32", "degrees + by"), 2],
  [B4_TEMPERATURE.("degrees * 9 / 5.0 + 32", "with(degrees: by)"), 3],
  B4_TEMPERATURE.("68.0", "with(degrees: 25)"),
  B4_TEMPERATURE.("degrees * 9 / 5.0 + 32", "with(degrees: 25)")
].freeze
B4_WORDS = lambda do |samples, words|
  samples.map { |s| s.is_a?(Array) ? IN_GERMAN.([s], words).first : IN_GERMAN.([[s, nil]], words).first.first }.freeze
end
FEEDBACK_WRONG["struct#bonus"] = {
  "en" => B4_STRUCT,
  "de" => B4_WORDS.(B4_STRUCT, { Temperature: "Temperatur", degrees: "grad", warmer: "waermer", by: "um" })
}

# klassen: puts in total; no starting value, or one without @; = in place of
# +=, and =+; one variable for all piggy banks
B4_BANK = lambda do |start, add, total|
  B4_FRESH.(["PiggyBank"], "class PiggyBank\n  def initialize\n    #{start}\n  end\n\n  def add(cents)\n    #{add}\n  end\n\n  def total\n    #{total}\n  end\nend\n\nbank = PiggyBank.new\nbank.add(50)\nbank.add(20)\nbank.total")
end
B4_KLASSEN = [
  [B4_BANK.("@cents = 0", "@cents += cents", "puts @cents"), 0],
  [B4_BANK.("", "@cents = (@cents || 0) + cents", "@cents"), 1],
  [B4_BANK.("cents = 0", "@cents = @cents.to_i + cents", "@cents"), 1],
  [B4_BANK.("@cents = 0", "@cents = cents", "@cents"), 2],
  [B4_BANK.("@cents = 0", "@cents =+ cents", "@cents"), 2],
  [B4_BANK.("@@cents = 0", "@@cents += cents", "@@cents"), 3],
  [B4_BANK.("$cents = 0", "$cents += cents", "$cents"), 3]
].freeze
FEEDBACK_WRONG["klassen#bonus"] = {
  "en" => B4_KLASSEN,
  "de" => IN_GERMAN.(B4_KLASSEN, { PiggyBank: "Sparschwein", bank: "schwein", add: "einwerfen", total: "stand", cents: "rappen" })
}

# vererbung: the value of super lost; no sound, or under another name; a
# space missing; the parent's sentence written out, super only in a comment
B4_HEN = lambda do |names, methods|
  farm, hen, sound, introduce, sentence = names
  B4_FRESH.([hen, farm], <<~RUBY)
    class #{farm}
      attr_reader :name

      def initialize(name)
        @name = name
      end

      def #{sound}
        "..."
      end

      def #{introduce}
        "#{sentence}"
      end
    end

    class #{hen} < #{farm}
    #{methods}
    end

    #{hen}.new("Berta").#{introduce}
  RUBY
end
B4_VERERBUNG = lambda do |names, cluck, extra|
  _, _, sound, introduce, sentence = names
  own = %(  def #{sound} = "#{cluck}"\n)
  said = ->(line) { "  def #{introduce}\n    #{line}\n  end" }
  [
    [B4_HEN.(names, own + said.(%(super\n    "#{extra}"))), 0],
    [B4_HEN.(names, own + said.(%("#{extra}"))), 0],
    [B4_HEN.(names, said.(%(super + "#{extra}"))), 1],
    [B4_HEN.(names, %(  def speak = "#{cluck}"\n) + said.(%(super + "#{extra}"))), 1],
    [B4_HEN.(names, own + said.(%(super + "#{extra.lstrip}"))), 2],
    [B4_HEN.(names, own + said.(%(super + "#{extra.sub("–", "-").sub(/ - (and)/, " \\1")}"))), 2],
    [B4_HEN.(names, own + said.(%("#{sentence}#{extra}"))), 3],
    [B4_HEN.(names, own + said.(%("#{sentence}#{extra}"   # super))), 3]
  ].freeze
end
FEEDBACK_WRONG["vererbung#bonus"] = {
  "en" => B4_VERERBUNG.(["FarmAnimal", "Hen", "sound", "introduce", 'I am #{name} and I say #{sound}'], "Cluck!", " - and I lay eggs"),
  "de" => B4_VERERBUNG.(["Nutztier", "Huhn", "laut", "vorstellen", 'Ich bin #{name} und sage #{laut}'], "Gack!", " – und ich lege Eier")
}

# module: no Comparable, though min works, or min_by does without <=> too;
# the comparison the wrong way round
B4_PACK = lambda do |mixin, compare, last = "min.weight"|
  B4_FRESH.(["Backpack"], "class Backpack\n  #{mixin}\n  attr_reader :weight\n\n  def initialize(weight)\n    @weight = weight\n  end\n\n  #{compare}\nend\n\n[Backpack.new(7), Backpack.new(3), Backpack.new(5)].#{last}")
end
B4_MODULE = [
  [B4_PACK.("", "def <=>(other) = weight <=> other.weight"), 0],
  [B4_PACK.("# include Comparable", "", "min_by(&:weight).weight"), 0],
  [B4_PACK.("include Comparable", "def <=>(other) = other.weight <=> weight"), 1]
].freeze
FEEDBACK_WRONG["module#bonus"] = {
  "en" => B4_MODULE,
  "de" => IN_GERMAN.(B4_MODULE, { Backpack: "Rucksack", weight: "gewicht", other: "anderer" })
}

# operatoren: the wrong way round; one number made of all parts; compared as
# text, the parts as strings, to_f; no to_s
B4_VERSION = lambda do |parts, compare = "parts <=> other.parts", to_s = "def to_s = @text"|
  B4_FRESH.(["VersionNumber"], "class VersionNumber\n  include Comparable\n\n  def initialize(text)\n    @text = text\n  end\n\n  #{to_s}\n\n  def parts\n    #{parts}\n  end\n\n  def <=>(other)\n    #{compare}\n  end\nend\n\nVersionNumber.new(\"1.10.0\") > VersionNumber.new(\"1.9.2\")")
end
B4_OPERATOREN = [
  [B4_VERSION.('@text.split(".").map(&:to_i)', "other.parts <=> parts"), 0],
  [B4_VERSION.('@text.delete(".").to_i'), 1],
  [B4_VERSION.('@text.split(".").sum(&:to_i)'), 1],
  [B4_VERSION.("@text"), 2],
  [B4_VERSION.('@text.split(".")'), 2],
  [B4_VERSION.("@text.to_f"), 2],
  [B4_VERSION.('@text.split(".").map(&:to_i)', "parts <=> other.parts", ""), 3],
  [B4_VERSION.('@text.split(".").map(&:to_i)', "parts <=> other.parts", "def to_s = parts.join"), 3]
].freeze
FEEDBACK_WRONG["operatoren#bonus"] = {
  "en" => B4_OPERATOREN,
  "de" => IN_GERMAN.(B4_OPERATOREN, { VersionNumber: "Versionsnummer", parts: "teile" })
}
