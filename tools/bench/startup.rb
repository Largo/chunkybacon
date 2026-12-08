# Startup time + peak RSS, CRuby vs TruffleRuby: ruby tools/bench/startup.rb <path/to/truffleruby>
TR = ARGV[0]
def run(cmd)
  t = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  pid = spawn(*cmd, out: File::NULL)
  _, st = Process.wait2(pid)
  [Process.clock_gettime(Process::CLOCK_MONOTONIC) - t]
end
def peak(cmd) = `bash -c 'cmd=( "$@" ); "${cmd[@]}" >/dev/null & p=$!; m=0; while kill -0 $p 2>/dev/null; do r=$(awk "/VmHWM/{print \\$2}" /proc/$p/status 2>/dev/null); [ -n "$r" ] && m=$r; sleep 0.005; done; echo $m' _ #{cmd.map { "'#{_1}'" }.join(" ")}`.to_i
{ "hello" => 'puts 1', "json" => 'require "json"; JSON.parse(JSON.generate((1..1000).to_a)); puts 1' }.each do |name, code|
  { "CRuby" => "ruby", "TruffleRuby" => TR }.each do |rb, bin|
    ts = Array.new(7) { run([bin, "-e", code]).first }.sort
    puts format("%-6s %-12s median %4d ms  peak RSS ~%d MB", name, rb, ts[3] * 1000, peak([bin, "-e", code]) / 1024)
  end
end
