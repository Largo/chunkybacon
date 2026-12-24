# frozen_string_literal: true

# Wrong answers for the feedback of the timelog lessons tl-collections to
# tl-formats: [code, index of the entry that must answer it].

# tl-collections: no name (nothing assigned, or only in a comment); typed in;
# groups without a sum, hours not added; counted; the last entry wins
TL1_DATA = <<~RUBY
  entries = [{ project: "ProjectX", hours: 3.5 }, { project: "Intern", hours: 2.0 }, { project: "ProjectX", hours: 3.0 }]
RUBY
TL1_COLLECTIONS = [
  [%(entries.group_by { |e| e[:project] }.transform_values { |l| l.sum { |e| e[:hours] } }), 0],
  [%(# hours = ...\nentries.sum { |e| e[:hours] }), 0],
  [%(hours = { "ProjectX" => 6.5, "Intern" => 2.0 }), 1],
  [%(# from entries with group_by\nhours = { "ProjectX" => 6.5, "Intern" => 2.0 }), 1],
  [%(hours = entries.group_by { |e| e[:project] }), 2],
  [%(hours = entries.group_by { |e| e[:project] }.transform_values { |l| l.map { |e| e[:hours] } }), 2],
  [%(hours = entries.map { |e| e[:project] }.tally), 3],
  [%(hours = entries.group_by { |e| e[:project] }.transform_values(&:count)), 3],
  [%(hours = {}\nentries.each { |e| hours[e[:project]] = e[:hours] }), 4],
  [%(hours = entries.group_by { |e| e[:project] }.transform_values { |l| l.first[:hours] }), 4]
].map { |code, k| [TL1_DATA + code, k] }.freeze
FEEDBACK_WRONG["tl-collections"] = {
  "en" => TL1_COLLECTIONS,
  "de" => IN_GERMAN.(TL1_COLLECTIONS, { entries: "eintraege", project: "projekt", hours: "stunden" })
}

# tl-parsing: a missing space, no hash at the end, return on the wrong side;
# no test for nil; the MatchData itself, named_captures, the date too; a
# greedy project; numbered groups, split
TL1_PATTERN = '(?<date>\d{4}-\d{2}-\d{2}) (?<from>\d{2}:\d{2})-(?<to>\d{2}:\d{2}) (?<project>\S+)'
TL1_HASH = "{ project: hit[:project], from: hit[:from], to: hit[:to] }"
TL1_PARSE = ->(pattern, *body) { "def parse_line(line)\n  hit = line.match(/#{pattern}/)\n  #{body.join("\n  ")}\nend" }
TL1_PARSING = [
  [TL1_PARSE.(TL1_PATTERN.sub(") (", ")("), "return nil unless hit", TL1_HASH), 0],
  [TL1_PARSE.(TL1_PATTERN, "return nil unless hit", "puts #{TL1_HASH}"), 0],
  [TL1_PARSE.(TL1_PATTERN, "return nil if hit", TL1_HASH), 0],
  [TL1_PARSE.(TL1_PATTERN, TL1_HASH), 1],
  [TL1_PARSE.(TL1_PATTERN, "hit"), 2],
  [TL1_PARSE.(TL1_PATTERN, "hit&.named_captures"), 2],
  [TL1_PARSE.(TL1_PATTERN, "return nil unless hit", "{ date: hit[:date], project: hit[:project], from: hit[:from], to: hit[:to] }"), 2],
  [TL1_PARSE.(TL1_PATTERN.sub('\S+', ".+"), "return nil unless hit", TL1_HASH), 3],
  [TL1_PARSE.('\d{4}-\d{2}-\d{2} (\d{2}:\d{2})-(\d{2}:\d{2}) (\S+)', "return nil unless hit", "{ project: hit[3], from: hit[1], to: hit[2] }"), 4],
  [%(# pattern = /(?<date>...) (?<from>...)/\ndef parse_line(line)\n  _, times, project = line.split(" ")\n  return nil unless project\n  from, to = times.split("-")\n  { project: project, from: from, to: to }\nend), 4]
].freeze
FEEDBACK_WRONG["tl-parsing"] = {
  "en" => TL1_PARSING,
  "de" => IN_GERMAN.(TL1_PARSING, { parse_line: "parse_zeile", line: "zeile", hit: "treffer", project: "projekt", from: "von", to: "bis", date: "datum" })
}

# tl-methods: only the hours, or puts; hours missing or under a string; from
# minus to; the note fixed to nil or forgotten
TL1_ENTRY = ->(*body) { "def add_entry(project:, from:, to:, note: nil)\n  #{body.join("\n  ")}\nend" }
TL1_METHODS = [
  [TL1_ENTRY.("as_hours(to) - as_hours(from)"), 0],
  [TL1_ENTRY.("puts({ project: project, from: from, to: to, note: note, hours: as_hours(to) - as_hours(from) })"), 0],
  [TL1_ENTRY.("{ project: project, from: from, to: to, note: note }"), 1],
  [TL1_ENTRY.(%({ "project" => project, "from" => from, "to" => to, "note" => note, "hours" => as_hours(to) - as_hours(from) })), 1],
  [TL1_ENTRY.("{ project: project, from: from, to: to, note: note, hours: as_hours(from) - as_hours(to) }"), 2],
  [TL1_ENTRY.("{ project: project, from: from, to: to, note: nil, hours: as_hours(to) - as_hours(from) }"), 3],
  [TL1_ENTRY.("{ project: project, from: from, to: to, hours: as_hours(to) - as_hours(from) }"), 3]
].freeze
FEEDBACK_WRONG["tl-methods"] = {
  "en" => TL1_METHODS,
  "de" => IN_GERMAN.(TL1_METHODS, { project: "projekt", from: "von", to: "bis", note: "notiz", hours: "stunden", as_hours: "als_stunden" })
}

# tl-classes: only select, each at the end; puts; all projects; counted; the
# parameter's name in quotes or as a symbol
TL1_CLASSES = [
  ["@entries.select { |e| e.project == project }", 0],
  ["total = 0\n    @entries.each { |e| total += e.hours if e.project == project }", 0],
  ["puts @entries.select { |e| e.project == project }.sum(&:hours)", 1],
  ["@entries.sum(&:hours)", 2],
  ["@entries.count { |e| e.project == project }", 3], ["@entries.select { |e| e.project == project }.length", 3],
  [%(@entries.select { |e| e.project == "project" }.sum(&:hours)), 4], ["@entries.select { |e| e.project == :project }.sum(&:hours)", 4]
].map do |body, k|
  [<<~RUBY, k]
    class Timesheet
      def initialize
        @entries = []
      end

      def add(entry)
        @entries << entry
        self
      end

      def total_for(project)
        #{body}
      end
    end
  RUBY
end.freeze
FEEDBACK_WRONG["tl-classes"] = {
  "en" => TL1_CLASSES,
  "de" => IN_GERMAN.(TL1_CLASSES, { entries: "eintraege", project: "projekt", hours: "stunden" })
}

# tl-time: puts, the if as last line; seconds, minutes; no extra day, 24
# seconds, abs; a day always added; text arithmetic, Time only in a comment
TL1_TIME_HEAD = %(def duration_in_hours(date, from, to)\n  begins = Time.strptime("\#{date} \#{from}", "%Y-%m-%d %H:%M")\n  ) +
                %(ends = Time.strptime("\#{date} \#{to}", "%Y-%m-%d %H:%M")\n)
TL1_DAY = "  ends += 24 * 3600 if ends < begins\n"
TL1_TIME = [
  ["#{TL1_TIME_HEAD}#{TL1_DAY}  puts (ends - begins) / 3600\nend", 0], ["#{TL1_TIME_HEAD}#{TL1_DAY}end", 0],
  ["#{TL1_TIME_HEAD}#{TL1_DAY}  ends - begins\nend", 1], ["#{TL1_TIME_HEAD}#{TL1_DAY}  (ends - begins) / 60\nend", 1],
  ["#{TL1_TIME_HEAD}  (ends - begins) / 3600\nend", 2],
  ["#{TL1_TIME_HEAD}  ends += 24 if ends < begins\n  (ends - begins) / 3600\nend", 2],
  ["#{TL1_TIME_HEAD}  ((ends - begins) / 3600).abs\nend", 2],
  ["#{TL1_TIME_HEAD}  ends += 24 * 3600\n  (ends - begins) / 3600\nend", 3],
  [%(# begins = Time.strptime(...)\ndef duration_in_hours(date, from, to)\n  a, b = [from, to].map { |t| t.split(":").map(&:to_i) }) +
   %(.map { |h, m| h + m / 60.0 }\n  b += 24 if b < a\n  b - a\nend), 4]
].map { |code, k| [%(require "time"\n\n#{code}\n\nduration_in_hours("2026-09-15", "22:00", "01:30")), k] }.freeze
FEEDBACK_WRONG["tl-time"] = {
  "en" => TL1_TIME,
  "de" => IN_GERMAN.(TL1_TIME, { duration_in_hours: "dauer_in_stunden", date: "datum", from: "von", to: "bis", begins: "anfang", ends: "ende" })
}

# tl-objects: frozen? for freeze; the internal list frozen; frozen outside the
# method only; a copy that is not frozen
TL1_OBJECTS = [
  ["@entries.dup.frozen?", 0], ["@entries.freeze", 1], ["@entries.freeze.dup", 1],
  ["@entries", 2, "log.entries.dup.freeze"], ["@entries.dup", 3], ["@entries.map(&:dup)", 3]
].map do |body, k, last|
  [<<~RUBY, k]
    class Logbook
      def initialize
        @entries = []
      end

      def add(project, hours)
        @entries << { project: project, hours: hours }
        self
      end

      def entries
        #{body}
      end
    end

    log = Logbook.new.add("ProjectX", 3.5)
    #{last || "log.entries"}.frozen?
  RUBY
end.freeze
FEEDBACK_WRONG["tl-objects"] = {
  "en" => TL1_OBJECTS,
  "de" => IN_GERMAN.(TL1_OBJECTS, { Logbook: "Stundenblatt", entries: "eintraege", project: "projekt", hours: "stunden", log: "blatt" })
}

# tl-minitest: run_tests forgotten; assert for an invalid entry; a wrong call;
# one test, a name without test_; tests without an assertion. The class goes
# first: a reopened one keeps the tests of the answer before it, and Minitest
# registers a class only when it is made (run_tests empties the list)
TL1_MINI_GOOD = %(  def test_valid\n    assert Entry.new("X", 2.0).valid?\n  end\n)
TL1_MINITEST = [
  [TL1_MINI_GOOD, 0, ""], [TL1_MINI_GOOD, 0, "# run_tests"],
  [%(#{TL1_MINI_GOOD}  def test_negative\n    assert Entry.new("X", -1).valid?\n  end\n), 1],
  [%(#{TL1_MINI_GOOD}  def test_negative\n    refute Entry.new("X", 1).valid?\n  end\n), 1],
  [%(#{TL1_MINI_GOOD}  def test_negative\n    refute Entry.new(-1).valid?\n  end\n), 2],
  [%(#{TL1_MINI_GOOD}  def test_negative\n    refute Entry.valid?\n  end\n), 2],
  [TL1_MINI_GOOD, 3], [%(#{TL1_MINI_GOOD}  def negative_hours\n    refute Entry.new("X", -1).valid?\n  end\n), 3],
  [%(  def test_valid\n    Entry.new("X", 2.0).valid?\n  end\n\n  def test_negative\n    Entry.new("X", -1).valid?\n  end\n), 4]
].map do |tests, k, last|
  [<<~RUBY, k]
    Object.send(:remove_const, :TestEntry) if defined?(TestEntry)
    class Entry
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
    #{tests}end

    #{last || "run_tests"}
  RUBY
end.freeze
FEEDBACK_WRONG["tl-minitest"] = {
  "en" => TL1_MINITEST,
  "de" => IN_GERMAN.(TL1_MINITEST, { TestEntry: "TestEintrag", Entry: "Eintrag", project: "projekt", hours: "stunden", valid: "gueltig" })
}

# tl-rspec: run_specs forgotten; raise_error behind parentheses; a wrong
# expectation, a total from another example; one example, none; no expect
TL1_EMPTY = %(  it "starts empty" do\n    expect(log).to be_empty\n  end\n)
TL1_RSPEC = [
  [TL1_EMPTY, 0, "# run_specs"], [TL1_EMPTY, 0, ""],
  [%(#{TL1_EMPTY}  it "refuses zero hours" do\n    expect(log.add("Website", 0)).to raise_error(ArgumentError)\n  end\n), 1],
  [%(#{TL1_EMPTY}  it "adds up" do\n    expect(log.add("Website", 2.5).total).to eq(4.0)\n  end\n), 2],
  [%(  it "adds" do\n    log.add("Website", 2.5)\n    expect(log.total).to eq(2.5)\n  end\n  it "remembers" do\n    expect(log.total).to eq(2.5)\n  end\n), 2],
  [TL1_EMPTY, 3], ["", 3], [%(  it "adds" do\n    expect(log).to be_empty\n    log.add("Website", 1)\n    expect(log.total).to eq(1)\n  end\n), 3],
  [%(#{TL1_EMPTY}  it "adds up" do\n    log.add("Website", 2.5).total == 2.5\n  end\n), 4],
  [%(  it "starts empty" do\n    # expect(log).to be_empty\n  end\n  it "adds up" do\n    log.add("Website", 2.5)\n  end\n), 4]
].map { |examples, k, last| ["RSpec.describe DayLog do\n  let(:log) { DayLog.new }\n\n#{examples}end\n\n#{last || "run_specs"}", k] }.freeze
TL1_DAYLOG = <<~RUBY
  class DayLog
    def initialize = @hours = Hash.new(0)

    def add(project, hours)
      raise ArgumentError, "not positive" unless hours.positive?

      @hours[project] += hours
      self
    end

    def total = @hours.values.sum
    def projects = @hours.keys
    def empty? = @hours.none?
  end

RUBY
TL1_RSPEC_EN = TL1_RSPEC.map { |code, k| [TL1_DAYLOG + code, k] }.freeze
FEEDBACK_WRONG["tl-rspec"] = {
  "en" => TL1_RSPEC_EN,
  "de" => IN_GERMAN.(TL1_RSPEC_EN, { DayLog: "Tagesrapport", log: "rapport", add: "erfasse", hours: "stunden", project: "projekt", projects: "projekte",
                                     empty: "leer", be_empty: "be_leer" })
}

# tl-mixins: no include (none, or only as a comment); no each; the block not
# handed on, puts in each, an empty each
TL1_INCLUDE = "  include Enumerable\n"
TL1_EACH = "  def each(&block)\n    @entries.each(&block)\n  end\n"
TL1_MIXINS = [
  ["", TL1_EACH, 0], ["  # include Enumerable\n", TL1_EACH, 0], [TL1_INCLUDE, "", 1], [TL1_INCLUDE, "  # def each(&block)\n  # end\n", 1],
  [TL1_INCLUDE, "  def each(&block)\n    @entries.each\n  end\n", 2],
  [TL1_INCLUDE, "  def each\n    @entries.each { |e| puts e }\n  end\n", 2], [TL1_INCLUDE, "  def each(&block)\n    @entries\n  end\n", 2]
].map do |include_line, each_method, k|
  ["class Timesheet\n#{include_line}  def initialize(entries)\n    @entries = entries\n  end\n#{each_method}end\n\n" \
   "ts = Timesheet.new([{ project: \"A\", hours: 2.0 }, { project: \"B\", hours: 1.0 }])\n" \
   "#{"# " if k < 2}ts.sum { |e| e[:hours] }", k]
end.freeze
FEEDBACK_WRONG["tl-mixins"] = {
  "en" => TL1_MIXINS, "de" => IN_GERMAN.(TL1_MIXINS, { entries: "eintraege", project: "projekt", hours: "stunden" })
}

# tl-blocks: only grouped, puts in place of yield; once per entry; only the
# project, the number, swapped; block.call, with yield in a comment
TL1_BLOCKS = [
  ["(entries)", "entries.group_by { |e| e[:project] }", 0],
  ["(entries)", %(entries.group_by { |e| e[:project] }.each { |project, list| puts "\#{project}: \#{list.length}" }), 0],
  ["(entries)", "entries.each { |e| yield(e[:project], e) }", 1],
  ["(entries)", "entries.group_by { |e| e[:project] }.each { |project, list| yield(project) }", 2],
  ["(entries)", "entries.group_by { |e| e[:project] }.each { |project, list| yield(project, list.length) }", 2],
  ["(entries)", "entries.group_by { |e| e[:project] }.each { |project, list| yield(list, project) }", 2],
  ["(entries, &block)", "entries.group_by { |e| e[:project] }.each { |project, list| block.call(project, list) }", 3],
  ["(entries, &block)   # ... group_by ... yield ...", "entries.group_by { |e| e[:project] }.each(&block)", 3]
].map { |head, body, k| ["def each_project#{head}\n  #{body}\nend", k] }.freeze
FEEDBACK_WRONG["tl-blocks"] = {
  "en" => TL1_BLOCKS,
  "de" => IN_GERMAN.(TL1_BLOCKS, { each_project: "each_projekt", entries: "eintraege", project: "projekt", list: "liste" })
}

# tl-errors: retry without a limit, the counter never raised, set back in
# begin; <= for <; no retry; the last error swallowed; the result lost
TL1_SYNC = lambda do |before, work, rescued|
  "class TimelogError < StandardError; end\n\ndef sync_with_retry(service, max:)\n  #{before}\n  begin\n    " \
    "#{work.join("\n    ")}\n  rescue TimelogError\n    #{rescued.join("\n    ")}\n  end\nend"
end
TL1_CALL = ["attempts += 1", "service.call"].freeze
TL1_LIMIT = ["retry if attempts < max", "raise"].freeze
TL1_ERRORS = [
  [TL1_SYNC.("attempts = 0", TL1_CALL, ["retry"]), 0],
  [TL1_SYNC.("attempts = 0", ["service.call"], TL1_LIMIT), 0], [TL1_SYNC.("attempts = 0", TL1_CALL.reverse, TL1_LIMIT), 0],
  [TL1_SYNC.("", ["attempts = 0", *TL1_CALL], TL1_LIMIT), 0],
  [TL1_SYNC.("attempts = 0", TL1_CALL, ["retry if attempts <= max", "raise"]), 1],
  [TL1_SYNC.("attempts = 0", TL1_CALL, ["raise"]), 2], [TL1_SYNC.("attempts = 0", TL1_CALL, [%(puts "failed")]), 2],
  [TL1_SYNC.("attempts = 0", TL1_CALL, ["retry if attempts < max"]), 3],
  [TL1_SYNC.("attempts = 0", TL1_CALL, ["retry if attempts < max", %(puts "gave up")]), 3],
  [TL1_SYNC.("attempts = 0", ["attempts += 1", "puts service.call"], TL1_LIMIT), 4]
].freeze
FEEDBACK_WRONG["tl-errors"] = {
  "en" => TL1_ERRORS,
  "de" => IN_GERMAN.(TL1_ERRORS, { sync_with_retry: "sync_mit_retry", service: "dienst", attempts: "versuche" })
}

# tl-formats: nothing written; each or map at the end; no header, a semicolon;
# the CSV rows themselves, to_h with strings; hours as text, to_i
TL1_TO = %(CSV.generate do |csv|\n    csv << ["project", "hours"]\n    entries.each { |e| csv << [e[:project], e[:hours]] }\n  end)
TL1_ROWS = "CSV.parse(text, headers: true).map"
TL1_FROM = %(#{TL1_ROWS} { |r| { project: r["project"], hours: r["hours"].to_f } })
TL1_FORMATS = [
  [TL1_TO, TL1_FROM, 0, %(# File.write("entries.csv", to_csv(data)))],
  [%(entries.each { |e| puts "\#{e[:project]},\#{e[:hours]}" }), TL1_FROM, 1], [%(entries.map { |e| e.values.join(",") }), TL1_FROM, 1],
  [%(CSV.generate do |csv|\n    entries.each { |e| csv << [e[:project], e[:hours]] }\n  end), TL1_FROM, 2],
  [TL1_TO.sub("CSV.generate", %(CSV.generate(col_sep: ";"))), TL1_FROM, 2],
  [TL1_TO, "#{TL1_ROWS} { |r| r }", 3], [TL1_TO, "#{TL1_ROWS}(&:to_h)", 3],
  [TL1_TO, %(#{TL1_ROWS} { |r| { project: r["project"], hours: r["hours"] } }), 4],
  [TL1_TO, %(#{TL1_ROWS} { |r| { project: r["project"], hours: r["hours"].to_i } }), 4]
].map do |to, from, k, write|
  [%(require "csv"\n\ndata = [{ project: "A", hours: 1.5 }, { project: "B", hours: 2.0 }]\n\ndef to_csv(entries)\n  #{to}\nend\n\n) +
   %(def from_csv(text)\n  #{from}\nend\n\n#{write || %(File.write("entries.csv", to_csv(data))\nfrom_csv(File.read("entries.csv")))}), k]
end.freeze
FEEDBACK_WRONG["tl-formats"] = {
  "en" => TL1_FORMATS,
  "de" => IN_GERMAN.(TL1_FORMATS, { to_csv: "nach_csv", from_csv: "aus_csv", entries: "eintraege", project: "projekt", hours: "stunden", data: "daten" })
}
