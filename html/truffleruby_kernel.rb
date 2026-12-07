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
#   RUN <n_earlier>\n  then n_earlier + 2 blocks: the cells above that have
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
# test/check_harness.rb runs this file on a native TruffleRuby too.
require "stringio"

module TruffleKernel
  OUT_FILE = ENV.fetch("CHUNKY_TRUFFLE_OUT", "/tmp/chunky-cell.out")
  FILE = "(cell)"
  PROTO = $stdout.dup
  PROTO.binmode
  PROTO.sync = true
  INPUT = $stdin.binmode

  module_function

  def new_binding = TOPLEVEL_BINDING.eval("binding")

  def block
    size = INPUT.gets or exit(0)
    INPUT.read(Integer(size)).to_s.force_encoding(Encoding::UTF_8)
  end

  def reply(fields)
    fields.each do |key, value|
      bytes = value.to_s.b
      PROTO.write("#{key} #{bytes.bytesize}\n", bytes)
    end
    PROTO.write("END\n")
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
    { "status" => "stopped", "output" => File.exist?(OUT_FILE) ? File.binread(OUT_FILE).scrub : "",
      "earlierFailed" => failed.join(",") }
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
      when /\ARUN (\d+)\z/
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
