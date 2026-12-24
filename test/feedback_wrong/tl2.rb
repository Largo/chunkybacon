# frozen_string_literal: true

# Lessons tl-cli to tl-capstone: wrong answers, written [code, k], k being the
# entry of the exercise's "feedback" that must answer them. The page's classes
# and methods outlive an attempt, and so do these: a sample defines anew what
# it is about.

# tl-cli: the demo's [options, rest], the options alone; the command left in
# its array; --format as a switch; no defaults; an on without a block
TL2_CLI = lambda do |defaults, week, format, result|
  <<~RUBY
    require "optparse"

    def parse_argv(argv)
      options = #{defaults}
      parser = OptionParser.new do |p|
        p.on("--week")#{week}
        p.on("#{format}") { |f| options[:format] = f }
      end
      rest = parser.parse(argv)
      #{result}
    end
  RUBY
end
TL2_CLI_START = %({ week: false, format: "text" })
TL2_CLI_WEEK = " { options[:week] = true }"
TL2_CLI_HASH = "{ command: rest.first, week: options[:week], format: options[:format] }"
TL2_CLI_SAMPLES = [
  [TL2_CLI.(TL2_CLI_START, TL2_CLI_WEEK, "--format FORMAT", "[options, rest]"), 0],
  [TL2_CLI.(TL2_CLI_START, TL2_CLI_WEEK, "--format FORMAT", "options"), 0],
  [TL2_CLI.(TL2_CLI_START, TL2_CLI_WEEK, "--format FORMAT", "puts rest.first"), 0],
  [TL2_CLI.(TL2_CLI_START, TL2_CLI_WEEK, "--format FORMAT", "{ command: rest, week: options[:week], format: options[:format] }"), 1],
  [TL2_CLI.(TL2_CLI_START, TL2_CLI_WEEK, "--format", TL2_CLI_HASH), 2],
  [TL2_CLI.("{}", TL2_CLI_WEEK, "--format FORMAT", TL2_CLI_HASH), 3],
  [TL2_CLI.(TL2_CLI_START, "", "--format FORMAT", TL2_CLI_HASH), 4],
  [TL2_CLI.(TL2_CLI_START, TL2_CLI_WEEK, "--format FORMAT", %({ command: rest.first, week: options[:week], format: "text" })), 4],
  [TL2_CLI.(TL2_CLI_START, TL2_CLI_WEEK, "--format FORMAT", "{ command: argv.first, week: options[:week], format: options[:format] }"), 5]
].freeze
FEEDBACK_WRONG["tl-cli"] = { "en" => TL2_CLI_SAMPLES, "de" => IN_GERMAN.(TL2_CLI_SAMPLES, { command: "befehl", options: "optionen" })
  .map { |c, k| [c.gsub("week:", "woche:").gsub(":week", ":woche"), k] } }

# tl-pattern: no else; puts; "report" without its brackets; single quotes,
# a space too many; case/when, and with the pattern only in a comment
TL2_PATTERN = lambda do |add: %(    "Entry: \#{project} (\#{hours}h)"), report: %(in ["report"]\n    "Report"), other: %(  else\n    "Unknown command"\n)|
  %(def dispatch(command)\n  case command\n  in ["add", project, hours]\n#{add}\n  #{report}\n  in ["export", format]\n    "Export as \#{format}"\n#{other}  end\nend)
end
TL2_WHEN = <<~'RUBY'
  def dispatch(command)
    case command.first
    when "add" then "Entry: #{command[1]} (#{command[2]}h)"
    when "report" then "Report"
    when "export" then "Export as #{command[1]}"
    else "Unknown command"
    end
  end
RUBY
TL2_PATTERN_SAMPLES = [
  [TL2_PATTERN.(other: ""), 0],
  [TL2_PATTERN.().gsub(/^    "/, '    puts "'), 1],
  [TL2_PATTERN.(report: %(in "report"\n    "Report")), 2],
  [TL2_PATTERN.(add: %(    'Entry: \#{project} (\#{hours}h)')), 3], [TL2_PATTERN.(add: %(    "Entry: \#{project} (\#{hours} h)")), 3],
  [TL2_PATTERN.(add: %(    "Entry: <project> (<hours>h)")), 3],
  [TL2_WHEN, 4], [%(# in ["add", project, hours]\n) + TL2_WHEN, 4]
].freeze
TL2_PATTERN_DE = IN_GERMAN.(TL2_PATTERN_SAMPLES, { command: "befehl", project: "projekt", hours: "stunden", Entry: "Eintrag", Report: "Bericht" })
                          .map { |c, k| [c.gsub("Unknown befehl", "Unbekanntes Kommando").gsub("Export as", "Export als"), k] }
FEEDBACK_WRONG["tl-pattern"] = { "en" => TL2_PATTERN_SAMPLES, "de" => TL2_PATTERN_DE }

# tl-meta: valid? by hand under the starter's comments; the macro not called;
# the question turned round, a field too many; empty? on nil; only one of nil
# and "", and the field's name asked instead of its value
TL2_META = lambda do |block, fields = ":project"|
  %(class BaseModel\n  def self.validates_presence_of(*fields)\n    define_method(:valid?) do\n      #{block}\n    end\n  end\nend\n\n) +
    %(class Booking < BaseModel\n  attr_accessor :project, :hours\n  #{fields ? "validates_presence_of #{fields}" : "# validates_presence_of :project"}\nend)
end
TL2_META_GOOD = %(fields.all? { |f| value = send(f); !value.nil? && value != "" })
TL2_META_SAMPLES = [
  [%(class BaseModel\n  # def self.validates_presence_of(*fields)\n  #   define_method(:valid?) do\n  #   end\n  # end\nend\n\n) +
   %(class Booking < BaseModel\n  attr_accessor :project, :hours\n  def valid? = !project.nil? && project != ""\nend), 0],
  [TL2_META.(TL2_META_GOOD, nil), 1],
  [TL2_META.(%(fields.all? { |f| send(f).nil? || send(f) == "" })), 2], [TL2_META.(TL2_META_GOOD, ":project, :hours"), 2],
  [TL2_META.("fields.all? { |f| !send(f).empty? }"), 3],
  [TL2_META.("fields.all? { |f| send(f) }"), 4], [TL2_META.(%(fields.all? { |f| send(f) != "" })), 4],
  [TL2_META.(%(fields.all? { |f| !f.nil? && f != "" })), 4]
].freeze
FEEDBACK_WRONG["tl-meta"] = { "en" => TL2_META_SAMPLES,
                              "de" => IN_GERMAN.(TL2_META_SAMPLES, { BaseModel: "Modell", Booking: "Buchung", fields: "felder", project: "projekt", hours: "stunden", value: "wert" }) }

# tl-refinements: using forgotten, or inside the class; to_i before the 60,
# mins turned into seconds; minutes public, and private; >= and <; last the
# monkey patch, because it stays on every number from then on
TL2_REFINE = lambda do |hrs: "(self * 60).round", mins: "self", using: "using TimeUnits\n", inside: "", reader: "protected", compare: "minutes > other.minutes"|
  <<~RUBY
    module TimeUnits
      refine Numeric do
        def hrs = #{hrs}
        def mins = #{mins}
      end
    end

    #{using}
    class Stint
    #{inside}  attr_reader :task

      def initialize(task, minutes)
        @task = task
        @minutes = minutes
      end

      def longer_than?(other)
        #{compare}
      end

      #{reader}

      attr_reader :minutes
    end
  RUBY
end
TL2_REFINE_SAMPLES = [
  [TL2_REFINE.(using: "# using TimeUnits\n"), 1], [TL2_REFINE.(using: "", inside: "  using TimeUnits\n"), 1],
  [TL2_REFINE.(hrs: "to_i * 60"), 2], [TL2_REFINE.(mins: "self * 60"), 2],
  [TL2_REFINE.(reader: "public"), 3], [TL2_REFINE.(reader: "private"), 3],
  [TL2_REFINE.(compare: "minutes >= other.minutes"), 4], [TL2_REFINE.(compare: "minutes < other.minutes"), 4],
  [%(class Numeric\n  def hrs = (self * 60).round\n  def mins = self\nend\n\n) + TL2_REFINE.(), 0]
].freeze
FEEDBACK_WRONG["tl-refinements"] = { "en" => TL2_REFINE_SAMPLES,
                                     "de" => IN_GERMAN.(TL2_REFINE_SAMPLES, { TimeUnits: "Zeiteinheiten", Stint: "Einsatz", hrs: "stunden", mins: "minuten", minutes: "dauer",
                                                                              task: "aufgabe", other: "anderer", "longer_than": "laenger_als" }) }

# tl-dsl: instance_exec, with instance_eval in a comment; a new configuration
# on every question; the rate in a hash, nothing written, the block wrapped in
# a block; grid without its @
TL2_DSL = lambda do |project: "@projects[name] = rate", grid: "@grid = minutes", run: "@config.instance_eval(&block)", config: "@config"|
  <<~RUBY
    module Timelog
      class Configuration
        attr_reader :projects, :grid

        def initialize
          @projects = {}
          @grid = 60
        end

        def project(name, rate:)
          #{project}
        end

        def round_to(minutes)
          #{grid}
        end
      end

      def self.configure(&block)
        @config = Configuration.new
        #{run}
        @config
      end

      def self.config
        #{config}
      end
    end
  RUBY
end
TL2_DSL_SAMPLES = [
  [TL2_DSL.(run: "@config.instance_exec(&block)   # like instance_eval"), 0], [TL2_DSL.(run: "block.call"), 0],
  [TL2_DSL.(config: "Configuration.new"), 1], [TL2_DSL.(config: "puts @config"), 1],
  [TL2_DSL.(project: "@projects[name] = { rate: rate }"), 2], [TL2_DSL.(project: "{ name => rate }"), 2],
  [TL2_DSL.(run: "@config.instance_eval { block }"), 2],
  [TL2_DSL.(grid: "grid = minutes"), 3],
  [TL2_DSL.(run: "@config.instance_eval(&block)").sub("@config = ", "@config ||= "), 4]
].freeze
FEEDBACK_WRONG["tl-dsl"] = { "en" => TL2_DSL_SAMPLES,
                             "de" => IN_GERMAN.(TL2_DSL_SAMPLES, { Configuration: "Konfiguration", projects: "projekte", grid: "raster", project: "projekt", rate: "satz",
                                                                   round_to: "runde_auf", minutes: "minuten" }) }

# tl-quality: round or to_f after the whole division, to_i on the decimal;
# ceil, and one step added; no rounding; the steps without the grid; puts
TL2_QUALITY = [
  ["(minutes / grid).round * grid", 0], ["(minutes / grid).to_f.round * grid", 0], ["(minutes.to_f / grid).to_i * grid", 0],
  ["(minutes.to_f / grid).ceil * grid", 1], ["(minutes / grid + 1) * grid", 1],
  ["minutes.to_f / grid * grid", 2], ["(minutes.to_f / grid * grid).round", 2],
  ["(minutes.to_f / grid).round", 3], ["puts (minutes.to_f / grid).round * grid", 4]
].map { |line, k| [%(def round_to(minutes, grid)\n  #{line}\nend\n\nround_to(38, 15)), k] }.freeze
FEEDBACK_WRONG["tl-quality"] = { "en" => TL2_QUALITY, "de" => IN_GERMAN.(TL2_QUALITY, { round_to: "runde", minutes: "minuten", grid: "raster" }) }

# tl-rbs: no union, and its spaces left on; T? that takes anything, or nil
# only; all? for any?, and a union that is always true; type_ok? asked for
# the parts, const_get for what stands before the ?
TL2_RBS = lambda do |union, optional|
  <<~RUBY
    def conforms?(value, type)
      #{union}
      #{optional}

      case type
      when "untyped" then true
      when "bool" then value == true || value == false
      when "nil" then value.nil?
      else Object.const_get(type) === value
      end
    end

    conforms?(nil, "String?")
  RUBY
end
TL2_RBS_UNION = %(parts = type.split("|").map(&:strip)\n  return parts.any? { |part| conforms?(value, part) } if parts.size > 1)
TL2_RBS_OPTIONAL = %[return value.nil? || conforms?(value, type.chomp("?")) if type.end_with?("?")]
TL2_RBS_SAMPLES = [
  [TL2_RBS.("", TL2_RBS_OPTIONAL), 0], [TL2_RBS.(TL2_RBS_UNION.sub(".map(&:strip)", ""), TL2_RBS_OPTIONAL), 0],
  [TL2_RBS.(TL2_RBS_UNION, %(return true if type.end_with?("?"))), 1], [TL2_RBS.(TL2_RBS_UNION, %(return value.nil? if type.end_with?("?"))), 1],
  [TL2_RBS.(TL2_RBS_UNION.sub("any?", "all?"), TL2_RBS_OPTIONAL), 2], [TL2_RBS.(%(return true if type.include?("|")), TL2_RBS_OPTIONAL), 2],
  [TL2_RBS.(TL2_RBS_UNION.sub("conforms?", "type_ok?"), TL2_RBS_OPTIONAL), 3],
  [TL2_RBS.(TL2_RBS_UNION, %[return value.nil? || Object.const_get(type.chomp("?")) === value if type.end_with?("?")]), 3]
].freeze
FEEDBACK_WRONG["tl-rbs"] = { "en" => TL2_RBS_SAMPLES,
                             "de" => IN_GERMAN.(TL2_RBS_SAMPLES, { conforms: "passt", type_ok: "typ_ok", value: "wert", type: "typ", parts: "teile", part: "teil" }) }

# tl-performance: pairs instead of a hash, puts; the groups themselves; the
# entries counted (right only for hours of 1.0); slow_report again, group_by
# in a comment, a hash filled by hand
TL2_PERF_START = <<~'RUBY'
  entries = 500.times.map { |i| { project: "P#{i % 5}", hours: 1.0 } }

  def slow_report(entries)
    entries.map { |e| e[:project] }.uniq.to_h do |p|
      [p, entries.select { |e| e[:project] == p }.sum { |e| e[:hours] }]
    end
  end

RUBY
TL2_PERF = [
  ["entries.group_by { |e| e[:project] }.map { |p, l| [p, l.sum { |e| e[:hours] }] }", 0],
  ["puts entries.group_by { |e| e[:project] }.transform_values { |l| l.sum { |e| e[:hours] } }", 0],
  ["entries.group_by { |e| e[:project] }", 1],
  ["entries.group_by { |e| e[:project] }.transform_values(&:size)", 2],
  ["slow_report(entries)", 3], ["slow_report(entries)   # group_by", 3],
  ["entries.each_with_object(Hash.new(0)) { |e, sums| sums[e[:project]] += e[:hours] }", 3]
].map { |line, k| [TL2_PERF_START + %(def fast_report(entries)\n  #{line}\nend), k] }.freeze
FEEDBACK_WRONG["tl-performance"] = { "en" => TL2_PERF,
                                     "de" => IN_GERMAN.(TL2_PERF, { entries: "eintraege", slow_report: "langsamer_bericht", fast_report: "schneller_bericht", project: "projekt", hours: "stunden" }) }

# tl-threads: the Mutex made and never used; no sleep and no lock, with
# synchronize in a comment; the lock around the calls, not in book; a new
# Mutex on every call; the total read before the lock
# (sleep: the harness lets it pass in no time, without a thread switch; a
# race needs a real wait, as in the browser, where sleep hands over)
TL2_THREADS = lambda do |book, call: "ledger.book(2)", before: ""|
  <<~RUBY
    class TimeLedger
      attr_reader :total

      def initialize
        @total = 0
        @lock = Mutex.new
      end

      private def sleep(seconds) = IO.select(nil, nil, nil, seconds)

      def book(hours)
        #{book}
      end
    end

    #{before}ledger = TimeLedger.new
    4.times.map { Thread.new { 5.times { #{call} } } }.each(&:join)
    ledger.total
  RUBY
end
TL2_THREADS_BODY = "before = @total\n    sleep 0.01\n    @total = before + hours"
TL2_THREADS_SAMPLES = [
  [TL2_THREADS.(TL2_THREADS_BODY), 0], [TL2_THREADS.("@total += hours   # synchronize"), 0],
  [TL2_THREADS.(TL2_THREADS_BODY, call: "lock.synchronize { ledger.book(2) }", before: "lock = Mutex.new\n"), 1],
  [TL2_THREADS.("Mutex.new.synchronize do\n    #{TL2_THREADS_BODY}\n    end"), 2], [TL2_THREADS.("lock = Mutex.new\n    lock.synchronize do\n    #{TL2_THREADS_BODY}\n    end"), 2],
  [TL2_THREADS.("before = @total\n    sleep 0.01\n    @lock.synchronize { @total = before + hours }"), 3]
].freeze
FEEDBACK_WRONG["tl-threads"] = { "en" => TL2_THREADS_SAMPLES,
                                 "de" => IN_GERMAN.(TL2_THREADS_SAMPLES, { TimeLedger: "Stundenbuch", total: "summe", lock: "schloss", book: "buchen", ledger: "buch", before: "vorher", hours: "stunden" }) }

# tl-fibers: no list on the last line; one round only; every fiber to its end
# before the next; no question before resume; all? for any?
TL2_FIBERS = [
  ["results = []\n  while fibers.any?(&:alive?)\n    fibers.each { |f| results << f.resume if f.alive? }\n  end", 0],
  ["results = []\n  fibers.each { |f| results << f.resume }", 0],
  ["fibers.map(&:resume)", 1], ["results = []\n  fibers.each { |f| results << f.resume if f.alive? }\n  results", 1],
  ["results = []\n  fibers.each do |f|\n    results << f.resume while f.alive?\n  end\n  results", 2],
  ["results = []\n  while fibers.any?(&:alive?)\n    fibers.each { |f| results << f.resume }\n  end\n  results", 3],
  ["results = []\n  while fibers.all?(&:alive?)\n    fibers.each { |f| results << f.resume }\n  end\n  results", 4]
].map { |body, k| [%(def take_turns(*fibers)\n  #{body}\nend), k] }.freeze
FEEDBACK_WRONG["tl-fibers"] = { "en" => TL2_FIBERS, "de" => IN_GERMAN.(TL2_FIBERS, { take_turns: "abwechselnd", results: "ergebnisse" }) }

# tl-capstone: another path, puts at the end; single quotes; every entry, the
# page typed in; find, and the sum; no heading, and one heading for all
TL2_WEB = lambda do |body, path = %("project", String)|
  <<~RUBY
    install_gem "roda"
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

        r.get #{path} do |name|
          #{body}
        end
      end
    end

    show_browser TimelogWeb, "/"
  RUBY
end
TL2_WEB_PICK = "matching = ENTRIES.select { |e| e[:project] == name }\n      "
TL2_WEB_HOURS = %(matching.map { |e| "\#{e[:hours]}h" }.join(", "))
TL2_WEB_SAMPLES = [
  [TL2_WEB.(TL2_WEB_PICK + %("<h2>\#{name}</h2>" + ) + TL2_WEB_HOURS, "String"), 0], [TL2_WEB.(TL2_WEB_PICK + %(puts "<h2>\#{name}</h2>" + ) + TL2_WEB_HOURS), 0],
  [TL2_WEB.(TL2_WEB_PICK + %('<h2>\#{name}</h2>' + ) + TL2_WEB_HOURS), 1],
  [TL2_WEB.(%("<h2>\#{name}</h2>" + ENTRIES.map { |e| e[:hours] }.join(", "))), 2], [TL2_WEB.(%("<h2>ProjectX</h2>3.5h, 3.0h")), 2],
  [TL2_WEB.(%(entry = ENTRIES.find { |e| e[:project] == name }\n      "<h2>\#{name}</h2>\#{entry[:hours]}h")), 3],
  [TL2_WEB.(TL2_WEB_PICK + %("<h2>\#{name}</h2>\#{matching.sum { |e| e[:hours] }}h")), 3],
  [TL2_WEB.(TL2_WEB_PICK + TL2_WEB_HOURS), 4], [TL2_WEB.(TL2_WEB_PICK + %("<h2>ProjectX</h2>" + ) + TL2_WEB_HOURS), 4]
].freeze
FEEDBACK_WRONG["tl-capstone"] = { "en" => TL2_WEB_SAMPLES,
                                  "de" => IN_GERMAN.(TL2_WEB_SAMPLES, { ENTRIES: "EINTRAEGE", project: "projekt", hours: "stunden", matching: "passende", entry: "eintrag" }) }
