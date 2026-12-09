# The TruffleRuby lesson's kernel (docs/HANDOVER.md §6z): one long-lived
# TruffleRuby process in the Linux guest that unkernel runs in the page's
# worker (truffleruby_worker.js). Every cell of the lesson runs here, in one
# binding, so a method the JIT compiled in one cell is still compiled in the
# next. The worker starts it on pipes:
#
#   truffleruby truffleruby_kernel.rb
#
# Requests on stdin, one after the other:
#
#   RUN <n_earlier> [lang]\n  then n_earlier + 2 blocks: the cells above that have
#                      not run here yet, the cell, the probe (may be empty)
#   FRESH\n            a new binding: the locals go, methods and constants stay
#
# a block being "<bytesize>\n<bytes>". Answers go to the stdout this process
# started with, as "<key> <bytesize>\n<bytes>" fields up to "END\n"; READY
# first, once. Everything else a cell writes - puts, warnings, a `system`'s
# child - goes to a file (fds 1 and 2 point there while it runs), and comes
# back as the field "output". Ctrl-C (SIGINT, ■ Stop) ends the cell with
# status "stopped"; the binding stays.
#
# A cell can also show a live display while it runs: show_live (below)
# sends a "live" field at once, ahead of the cell's answer; the page draws
# it below the cell (truffleruby_lab.js) and keeps the last one.
#
# test/check_harness.rb runs this file on a native TruffleRuby too.
require "stringio"

# show_live(title, rows: [{label:, value:, max:, text:, kind:}], stats: {name => text})
# - a card of bars and figures that the page updates in place, at most ten
# times a second (final: true always gets through). For the TruffleRuby
# lesson's speed displays.
def show_live(title, rows: [], stats: {}, final: false, slot: "main")
  TruffleKernel.live({ "slot" => slot.to_s, "title" => title.to_s, "stats" => stats.map { |k, v| [k.to_s, v.to_s] },
                       "rows" => rows.map do |r|
                         { "label" => r[:label].to_s, "value" => r[:value].to_f, "max" => (r[:max] || 1).to_f,
                           "text" => r[:text].to_s, "kind" => r[:kind].to_s }
                       end }, final, slot.to_s)
  nil
end

# The TruffleRuby lesson's two live displays, in the page's language.
LIVE_WORDS = {
  "de" => { faster_than: "%{a}: %{x}× schneller als %{b}", tie: "%{a} und %{b}: etwa gleich schnell", round: "Runde", now: "diese Runde", faster: "schneller", elapsed: "Zeit", busy: "Kerne beschäftigt",
            done: "fertig", of: "von", threads: "Threads",
            stopped: "nach %{s} s gestoppt", stopped_line: "%{name}: nach %{s} s gestoppt, %{p} %% fertig, Kerne beschäftigt %{c}", nothing: "%{b}: in der Zeit nichts fertig – kein Vergleich" },
  "en" => { faster_than: "%{a}: %{x}× faster than %{b}", tie: "%{a} and %{b}: about as fast", round: "round", now: "this round", faster: "faster", elapsed: "time", busy: "cores busy",
            done: "done", of: "of", threads: "threads",
            stopped: "stopped after %{s} s", stopped_line: "%{name}: stopped after %{s} s, %{p} %% done, cores busy %{c}", nothing: "%{b}: nothing done in the time – no comparison" },
  "ja" => { faster_than: "%{a}: %{b} の %{x} 倍の速さ", tie: "%{a} と %{b}: ほぼ同じ速さ", round: "ラウンド", now: "このラウンド", faster: "速さ", elapsed: "時間", busy: "働いているコア",
            done: "完了", of: "/", threads: "スレッド",
            stopped: "%{s} 秒で停止", stopped_line: "%{name}: %{s} 秒で停止、%{p} %% 完了、働いているコア %{c}", nothing: "%{b}: 時間内に何も完了せず – 比較できません" },
  "fr" => { faster_than: "%{a} : %{x}× plus rapide que %{b}", tie: "%{a} et %{b} : à peu près aussi rapides", round: "tour", now: "ce tour", faster: "plus rapide", elapsed: "temps", busy: "cœurs occupés",
            done: "fini", of: "sur", threads: "threads",
            stopped: "arrêté après %{s} s", stopped_line: "%{name} : arrêté après %{s} s, %{p} %% fini, cœurs occupés %{c}", nothing: "%{b} : rien de fini dans le temps imparti – pas de comparaison" },
  "it" => { faster_than: "%{a}: %{x}× più veloce di %{b}", tie: "%{a} e %{b}: circa ugualmente veloci", round: "giro", now: "questo giro", faster: "più veloce", elapsed: "tempo", busy: "core occupati",
            done: "fatto", of: "su", threads: "thread",
            stopped: "fermato dopo %{s} s", stopped_line: "%{name}: fermato dopo %{s} s, %{p} %% fatto, core occupati %{c}", nothing: "%{b}: niente di finito nel tempo – nessun confronto" }
}.freeze

def live_word(key) = (LIVE_WORDS[TruffleKernel.lang] || LIVE_WORDS["en"])[key]

# show_rounds("fib(20)", times): the last rounds' times (ms) as bars, the
# first round's as the full width; the speed-up against the first round
def show_rounds(title, times, final: false)
  return if times.empty?

  shown = times.last(8)
  first = shown.size == times.size ? 0 : times.size - shown.size
  show_live title, final: final,
            stats: { live_word(:round) => times.size, live_word(:now) => "#{times.last.round(1)} ms",
                     live_word(:faster) => "#{(times.first / [times.last, 0.001].max).round(1)}×" },
            rows: shown.each_with_index.map { |t, i|
              { label: "#{live_word(:round)} #{first + i + 1}", value: t, max: times.max, text: "#{t.round(1)} ms",
                kind: t < times.first / 5 ? "fast" : "" }
            }
end

# show_pair(title, rounds, labels: %w[each while]): two ways of doing the
# same, round after round - rounds is [[ms_a, ms_b], ...]; a bar for each
# of the last round's times (the slowest first round is the full width) and
# how they compare
def show_pair(title, rounds, labels: %w[each while], final: false)
  return if rounds.empty?

  a, b = rounds.last
  top = rounds.first.max
  show_live title, final: final,
            stats: { live_word(:round) => rounds.size,
                     "#{labels[0]} ÷ #{labels[1]}" => b.positive? ? "#{(a / b).round(1)}×" : "–" },
            rows: [[labels[0], a], [labels[1], b]].map { |label, t|
              { label: label, value: t, max: top, text: "#{t.round(1)} ms", kind: t < top / 20 ? "fast" : "" }
            }
end

# The Rubies in this Linux, for race: CRuby (the official arm64 build, at
# /usr/local) without and with its JIT compiler YJIT - a fair race gives
# CRuby its JIT too - and TruffleRuby. Each is a command (an Array: program
# and options). test/check_harness.rb points them at the native ones.
CRUBY_BIN = ENV.fetch("CHUNKY_CRUBY", "/usr/local/bin/ruby")
RUBIES = {
  "CRuby 4.0" => [CRUBY_BIN],
  "CRuby 4.0 + YJIT" => [CRUBY_BIN, "--yjit"],
  "TruffleRuby 40" => [ENV.fetch("CHUNKY_TRUFFLERUBY_BIN", "/tr/bin/truffleruby")]
}.freeze

# race(script, rubies: {name => command}, labels: [...], of: n): runs the
# Ruby file +script+ with each Ruby in turn - one after the other, so each
# gets every processor - and shows a live card per Ruby: the cores it uses
# (its own processor time, /proc/<pid>/stat), a bar per job, the time. The script reports its
# progress as lines "@ n1 n2 ..." (one count per job, out of +of+).
# Returns a summary, one line per Ruby and how they compare.
#
# budget: seconds per Ruby, so that the cell ends with a result on a slow
# device too (the page stops a cell after 60 s: 3 Rubies x 16 s, plus at most
# a second each to stop one, plus starting up). Time a Ruby leaves unused goes
# to the ones after it. A Ruby still running when its time is up is stopped
# (TERM, a second later KILL); its card and line say so and how far it got.
# The Rubies are compared by how much of the work each did per second
# (fraction done / seconds): for one that finished that is 1 / its time, so
# "x times faster" means what it always meant; one that was stopped has no
# time for the whole work, and its rate is what it really did (fair-claims:
# no time is made up for an unfinished run). Where a Ruby was stopped and the
# jobs are of different kinds (JSON.parse and ERB: a label's part before " #"),
# its jobs got different shares done, so the rates are compared per kind -
# the same work against the same work.
def race(script, rubies:, labels:, of:, budget: 16)
  clock = -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }
  results = {}
  spare = 0.0
  rubies.each do |name, command|
    allowed = budget + spare
    stopped = false
    progress = Array.new(labels.size, 0)
    stat, = cpu_load(nil)
    load = []
    pid = nil
    cpu_s = 0.0
    last = [clock.(), 0.0]
    now_busy = 0.0
    start = clock.()
    draw = lambda do |final|
      wall = clock.() - start
      # this Ruby's own processor time (all its threads) over the time
      shown = final ? cpu_s / [wall, 0.001].max : now_busy
      show_live name, slot: name, final: final,
                stats: { live_word(:elapsed) => final && stopped ? format(live_word(:stopped), s: wall.round) : "#{wall.round(1)} s",
                         live_word(:busy) => "#{shown.round(1)} #{live_word(:of)} #{[load.size, 1].max}",
                         live_word(:done) => "#{(100 * progress.sum / (of * labels.size)).round} %" },
                # one bar for the cores this Ruby uses (not all of Linux's:
                # this page's own TruffleRuby computes alongside), then the jobs
                rows: [{ label: live_word(:busy), value: shown, max: [load.size, 1].max,
                         text: "#{shown.round(1)} / #{[load.size, 1].max}", kind: "cpu" }] +
                  labels.each_with_index.map { |label, i|
                    { label: label, value: progress[i], max: of, text: "#{progress[i]}/#{of}",
                      kind: label.include?("JSON") ? "c" : "ruby" }
                  }
    end
    watchdog = nil
    IO.popen([*Array(command), script], err: %i[child out]) do |io|
      pid = io.pid
      watchdog = Thread.new do
        sleep allowed
        stopped = true
        %i[TERM KILL].each do |signal|
          Process.kill(signal, pid)
          sleep 1
        rescue SystemCallError
          break
        end
      end
      io.each_line do |line|
        if line.start_with?("@ ")
          progress = line.split.drop(1).map(&:to_i)
          stat, fresh = cpu_load(stat)
          load = fresh if fresh
          cpu_s = process_cpu(pid) || cpu_s
          t = clock.()
          now_busy = (cpu_s - last[1]) / [t - last[0], 0.001].max if t - last[0] > 0.2
          last = [t, cpu_s] if t - last[0] > 0.2
          draw.(false)
        else
          print line
        end
      end
    end
    watchdog&.kill
    wall = clock.() - start
    done = progress.sum.fdiv(of * labels.size)
    stopped &&= done < 1
    spare = [allowed - wall, 0].max
    results[name] = { wall: wall, cores: cpu_s / [wall, 0.001].max, done: done, stopped: stopped, progress: progress }
    draw.(true)
  end
  lines = results.map do |name, r|
    if r[:stopped]
      format(live_word(:stopped_line), name: name, s: r[:wall].round, p: (100 * r[:done]).floor, c: r[:cores].round(1))
    else
      "#{name}: #{r[:wall].round(1)} s, #{live_word(:busy)} #{r[:cores].round(1)}"
    end
  end
  kinds = labels.each_index.group_by { |i| labels[i].split(" #").first }
  kinds = { nil => labels.each_index.to_a } if kinds.size == 1 || results.none? { |_, r| r[:stopped] }
  kinds.each do |kind, jobs|
    # the share of these jobs' work done per second; a finished Ruby: 1 / its time
    rates = results.to_h { |name, r| [name, jobs.sum { r[:progress][_1].to_i }.fdiv(of * jobs.size) / [r[:wall], 0.001].max] }
    # the fastest against each of the others, by name; under 10 % is a tie
    (fast, best), *others = rates.sort_by { |_, rate| -rate }
    fast = "#{fast} (#{kind})" if kind
    others.each do |other, rate|
      lines << if rate.zero?
                 format(live_word(:nothing), b: kind ? "#{other} (#{kind})" : other)
               elsif best / rate < 1.1
                 format(live_word(:tie), a: fast, b: other)
               else
                 format(live_word(:faster_than), a: fast, x: (best / rate).round(1), b: other)
               end
    end
  end
  lines.join("\n")
end

# a process's processor time so far in seconds (all its threads, user +
# system: /proc/<pid>/stat fields 14 and 15, in clock ticks of 1/100 s)
def process_cpu(pid)
  fields = File.read("/proc/#{pid}/stat").split(") ", 2).last.split
  (fields[11].to_i + fields[12].to_i) / 100.0
rescue SystemCallError
  nil
end

# the processors' busy share since the last call, from Linux's /proc/stat
# (one entry per CPU: the time programs computed - user + nice - over all;
# the kernel's own time, e.g. threads waiting for CRuby's GVL, not counted)
def cpu_load(last)
  now = File.readlines("/proc/stat").grep(/\Acpu\d/).map { |l| l.split.drop(1).map(&:to_i) }
  load = last && now.zip(last).map { |n, o| (n[0..1].sum - o[0..1].sum).fdiv([n.sum - o.sum, 1].max) }
  [now, load]
rescue SystemCallError
  [nil, nil]
end

# watch(title, labels, progress, of: 20) { work }: runs the block in a
# thread of its own and, until it is done, shows a bar per job (how many of
# its +of+ runs: progress[label], or progress[i] for an Array) and one per processor (how busy, from
# /proc/stat); returns the block's time in seconds
def watch(title, labels, progress, of:)
  clock = -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }
  start = clock.()
  worker = Thread.new { yield }
  stat, = cpu_load(nil)
  load = []
  draw = lambda do |final|
    stat, fresh = cpu_load(stat)
    load = fresh if fresh
    busy = load.sum
    show_live title, final: final,
              stats: { live_word(:elapsed) => "#{(clock.() - start).round(1)} s",
                       live_word(:busy) => "#{busy.round(1)} #{live_word(:of)} #{[load.size, 1].max}" },
              rows: labels.map { |label|
                # progress: a Hash by label, or an Array by position
                done = progress.is_a?(Array) ? progress[labels.index(label)] : progress[label]
                { label: label, value: done, max: of, text: "#{done}/#{of}",
                  kind: label.include?("JSON") ? "c" : "ruby" }
              } + load.each_with_index.map { |share, i|
                { label: "CPU #{i + 1}", value: share, max: 1, text: "#{(100 * share).round} %", kind: "cpu" }
              }
  end
  while worker.alive?
    sleep 0.5
    draw.(false)
  end
  worker.join
  seconds = (clock.() - start).round(2)
  draw.(true)
  seconds
end

module TruffleKernel
  OUT_FILE = ENV.fetch("CHUNKY_TRUFFLE_OUT", "/tmp/chunky-cell.out")
  FILE = "(cell)"
  PROTO = $stdout.dup
  PROTO.binmode
  PROTO.sync = true
  INPUT = $stdin.binmode

  module_function

  def new_binding = TOPLEVEL_BINDING.eval("binding")

  # the page's language for the live displays (RUN's third word)
  class << self
    attr_accessor :lang
  end

  def block
    size = INPUT.gets or exit(0)
    INPUT.read(Integer(size)).to_s.force_encoding(Encoding::UTF_8)
  end

  LIVE_LOCK = Mutex.new

  def live(data, final, slot = "main")
    LIVE_LOCK.synchronize do
      now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      @live_at ||= {}
      return if !final && @live_at[slot] && now - @live_at[slot] < 0.1

      @live_at[slot] = now
      bytes = json(data).b
      PROTO.write("live #{bytes.bytesize}\n", bytes)
    end
  end

  # enough JSON for live displays (the json gem takes seconds to load here)
  def json(value)
    case value
    when Hash then "{#{value.map { |k, v| "#{json(k.to_s)}:#{json(v)}" }.join(",")}}"
    when Array then "[#{value.map { |v| json(v) }.join(",")}]"
    when String then "\"#{value.gsub(/[\\"\u0000-\u001f]/) { |c| format("\\u%04x", c.ord) }}\""
    when Float then value.finite? ? value.round(4).to_s : "0"
    when Integer then value.to_s
    when true, false then value.to_s
    else "null"
    end
  end

  def reply(fields)
    LIVE_LOCK.synchronize do
      @live_at = nil
      fields.each do |key, value|
        bytes = value.to_s.b
        PROTO.write("#{key} #{bytes.bytesize}\n", bytes)
      end
      PROTO.write("END\n")
    end
  end

  # fds 1 and 2 to the output file while a cell runs
  def capture
    out = File.open(OUT_FILE, "w")
    saved = [$stdout.dup, $stderr.dup]
    $stdout.reopen(out)
    $stderr.reopen(out)
    $stdout.sync = $stderr.sync = true
    yield
  ensure
    $stdout.flush
    $stderr.flush
    $stdout.reopen(saved[0])
    $stderr.reopen(saved[1])
    saved.each(&:close)
    out&.close
  end

  def line_of(error)
    source = error.is_a?(SyntaxError) ? error.message.to_s : (error.backtrace || []).join("\n")
    source[/#{Regexp.escape(FILE)}:(\d+)/, 1].to_i
  end

  def run(binding, earlier, code, probe)
    failed = []
    @begun = false
    result = nil
    error = nil
    probe_inspect = nil
    started = nil
    capture do
      # the cells above, quietly: their output is not this cell's
      earlier.each_with_index do |source, i|
        binding.eval(source, FILE, 1)
      rescue Exception => e
        raise if e.is_a?(Interrupt)
        failed << i
      end
      File.truncate(OUT_FILE, 0)
      $stdout.rewind
      # the cell itself starts now: the page's time limit counts from here
      @begun = true
      LIVE_LOCK.synchronize { PROTO.write("begin 0\n") }
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      begin
        result = binding.eval(code, FILE, 1)
      rescue Exception => e
        error = e
      end
      elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
      @cell_ms = (elapsed * 1000).round(1)
      if error.nil? && !probe.empty?
        begin
          probe_inspect = binding.eval(probe, "(probe)", 1).inspect
        rescue Exception => e
          probe_inspect = "#<#{e.class}: #{e.message}>"
        end
      end
    end
    output = File.binread(OUT_FILE).force_encoding(Encoding::UTF_8).scrub
    fields = { "output" => output, "cellMs" => @cell_ms, "earlierFailed" => failed.join(",") }
    fields["probe"] = probe_inspect if probe_inspect
    if error.is_a?(Interrupt)
      fields.merge("status" => "stopped")
    elsif error
      fields.merge("status" => "error", "errorClass" => error.class.name, "message" => error.message.to_s,
                   "line" => line_of(error))
    else
      inspected = begin
        result.inspect
      rescue Exception => e
        "#<#{result.class} (inspect failed: #{e.class})>"
      end
      fields.merge("status" => "ok", "inspect" => inspected)
    end
  rescue Interrupt
    # stopped while the cells above ran (before "begin"): say so
    { "status" => "stopped", "output" => File.exist?(OUT_FILE) ? File.binread(OUT_FILE).scrub : "",
      "earlierFailed" => failed.join(","), "phase" => @begun ? "cell" : "earlier" }
  end

  def serve
    binding = new_binding
    reply("ready" => RUBY_DESCRIPTION)
    loop do
      line = INPUT.gets or break
      case line.chomp
      when "FRESH"
        binding = new_binding
        reply("status" => "fresh")
      when /\ARUN (\d+)(?: ([a-z]{2}))?\z/
        TruffleKernel.lang = $2 || "en"
        earlier = Array.new(Integer($1)) { block }
        code = block
        probe = block
        reply(run(binding, earlier, code, probe))
      else
        reply("status" => "failed", "message" => "unknown request #{line.inspect}")
      end
    rescue Interrupt
      # a Ctrl-C between two cells: nothing to stop
      next
    end
  end
end

TruffleKernel.serve
