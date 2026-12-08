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
def show_live(title, rows: [], stats: {}, final: false)
  TruffleKernel.live({ "title" => title.to_s, "stats" => stats.map { |k, v| [k.to_s, v.to_s] },
                       "rows" => rows.map do |r|
                         { "label" => r[:label].to_s, "value" => r[:value].to_f, "max" => (r[:max] || 1).to_f,
                           "text" => r[:text].to_s, "kind" => r[:kind].to_s }
                       end }, final)
  nil
end

# The TruffleRuby lesson's two live displays, in the page's language.
LIVE_WORDS = {
  "de" => { round: "Runde", now: "diese Runde", faster: "schneller", elapsed: "Zeit", busy: "Kerne beschäftigt",
            done: "fertig", of: "von", threads: "Threads" },
  "en" => { round: "round", now: "this round", faster: "faster", elapsed: "time", busy: "cores busy",
            done: "done", of: "of", threads: "threads" },
  "ja" => { round: "ラウンド", now: "このラウンド", faster: "速さ", elapsed: "時間", busy: "働いているコア",
            done: "完了", of: "/", threads: "スレッド" },
  "fr" => { round: "tour", now: "ce tour", faster: "plus rapide", elapsed: "temps", busy: "cœurs occupés",
            done: "fini", of: "sur", threads: "threads" },
  "it" => { round: "giro", now: "questo giro", faster: "più veloce", elapsed: "tempo", busy: "core occupati",
            done: "fatto", of: "su", threads: "thread" }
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

# the processors' busy share since the last call, from Linux's /proc/stat
# (one entry per CPU: user + nice + system over all)
def cpu_load(last)
  now = File.readlines("/proc/stat").grep(/\Acpu\d/).map { |l| l.split.drop(1).map(&:to_i) }
  load = last && now.zip(last).map { |n, o| (n[0..2].sum - o[0..2].sum).fdiv([n.sum - o.sum, 1].max) }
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

  def live(data, final)
    LIVE_LOCK.synchronize do
      now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      return if !final && @live_at && now - @live_at < 0.1

      @live_at = now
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
