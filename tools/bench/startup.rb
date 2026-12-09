# Startup time + peak RSS of short scripts, CRuby (YJIT off and on) vs TruffleRuby:
#   ruby tools/bench/startup.rb <path/to/truffleruby> [more truffleruby paths]
# CRUBY=path overrides the CRuby binary (default: `ruby` from PATH).
# Wall time: median of 7 runs. Peak RSS: ru_maxrss of the child (wait4), max of the runs.
# A run that does not exit 0 aborts the benchmark instead of becoming a sample.
require "fiddle"

WAIT4 = Fiddle::Function.new(Fiddle::Handle::DEFAULT["wait4"],
                             [Fiddle::TYPE_INT, Fiddle::TYPE_VOIDP, Fiddle::TYPE_INT, Fiddle::TYPE_VOIDP], Fiddle::TYPE_INT)
RUSAGE_SIZE = 144  # struct rusage on x86_64 / aarch64 Linux
MAXRSS_OFFSET = 32 # after ru_utime and ru_stime (two struct timeval)

# One run: [wall seconds, peak RSS in KB]. Arguments go to the process as an array, no shell.
def run(cmd)
  status = Fiddle::Pointer.malloc(Fiddle::SIZEOF_INT, Fiddle::RUBY_FREE)
  rusage = Fiddle::Pointer.malloc(RUSAGE_SIZE, Fiddle::RUBY_FREE)
  t = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  pid = Process.spawn(CLEAN, *cmd, out: File::NULL)
  WAIT4.call(pid, status, 0, rusage) == pid or abort "wait4 failed for #{cmd.inspect}"
  wall = Process.clock_gettime(Process::CLOCK_MONOTONIC) - t
  st = status[0, Fiddle::SIZEOF_INT].unpack1("i")
  abort "failed (wait status #{st}): #{cmd.inspect}" unless (st & 0x7f).zero? && ((st >> 8) & 0xff).zero?
  [wall, rusage[MAXRSS_OFFSET, 8].unpack1("q")]
end

cruby = ENV.fetch("CRUBY", "ruby")
# [label, command] pairs: two binaries of the same edition stay two entries
# every row in the same clean environment: no inherited options (RUBYOPT=-rjson
# would preload, RUBY_YJIT_ENABLE would turn YJIT on); YJIT only where --yjit
# says so (`ruby -v` below shows "+YJIT" when it is on)
CLEAN = { "RUBYOPT" => nil, "RUBY_YJIT_ENABLE" => nil, "TRUFFLERUBYOPT" => nil }.freeze
rubies = [["CRuby", [cruby]], ["CRuby +YJIT", [cruby, "--yjit"]]]
ARGV.each { |tr| rubies << ["TruffleRuby #{IO.popen(CLEAN, [tr, "-e", 'print RUBY_DESCRIPTION[/(Oracle )?GraalVM \\w+/]'], &:read)} (#{tr})", [tr]] }
# the two CRuby rows must really be YJIT off / on (a CRuby built without YJIT
# only warns about --yjit and runs on): abort instead of mislabelling a row
{ "CRuby" => false, "CRuby +YJIT" => true }.each do |label, want|
  cmd = rubies.assoc(label).last
  on = system(CLEAN, *cmd, "-e", "exit(defined?(RubyVM::YJIT) && RubyVM::YJIT.enabled? ? 0 : 1)", err: File::NULL)
  abort "#{label}: YJIT is #{on ? "on" : "off"} (#{cmd.inspect})" unless on == want
end
rubies.each { |_, cmd| puts IO.popen(CLEAN, [*cmd, "-v"], &:read) }
{ "hello" => 'puts 1', "json" => 'require "json"; JSON.parse(JSON.generate((1..1000).to_a)); puts 1' }.each do |name, code|
  rubies.each do |rb, cmd|
    runs = Array.new(7) { run([*cmd, "-e", code]) }
    ts = runs.map(&:first).sort
    puts format("%-6s %-40s median %4d ms  peak RSS %4d MB", name, rb, ts[3] * 1000, runs.map(&:last).max / 1024)
  end
end
