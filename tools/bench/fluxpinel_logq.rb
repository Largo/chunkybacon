# logq (HASUMI Hitoshi's example of Fluxpinel, fluxpinel/examples/logq in
# matz/spinel) on this machine: the binary Spinel + Fluxpinel build of it
# against the same app.rb, dsl.rb and queries on CRuby, CRuby + YJIT and
# CRuby + ZJIT (the README's "Run under CRuby": kernel/fluxpinel_cruby.rb).
# The lesson `fluxpinel` quotes these numbers (docs/facts/fluxpinel.md).
#
#   ruby tools/bench/fluxpinel_logq.rb WORKDIR [LINES] [RUNS]
#
# WORKDIR gets a git checkout of the Spinel commit tools/spinel.json pins,
# Fluxpinel built there as its README says (`make deps`, then `make host`
# for logq: needs git, a C compiler, make, libffi and the network), and a
# log of LINES lines (default 1,000,000) from logq's own gen.rb. Each case
# runs RUNS times (default 7), pinned to one CPU core (taskset -c 2), wall
# time of the whole process; the median is printed. Every run's output is
# compared with CRuby's first one: a different output stops the script.
# A build is reused only for the commit it was made from (WORKDIR/spinel/
# .built-commit): a new pin in tools/spinel.json checks out and builds again.
require "json"
require "fileutils"
require "open3"

work = File.expand_path(ARGV[0] || abort("usage: ruby tools/bench/fluxpinel_logq.rb WORKDIR [LINES] [RUNS]"))
lines = Integer(ARGV[1] || 1_000_000)
runs = Integer(ARGV[2] || 7)
pins = JSON.parse(File.read(File.expand_path("../spinel.json", __dir__)))
commit = pins["spinel"]["commit"]

def sh(dir, *cmd)
  puts "$ #{cmd.join(" ")}"
  system(*cmd, chdir: dir) or abort("failed: #{cmd.join(" ")}")
end

src = File.join(work, "spinel")
stamp = File.join(src, ".built-commit")
built = File.exist?(File.join(src, "fluxpinel", "build", "logq", "logq")) && File.exist?(stamp) && File.read(stamp).strip == commit
unless built
  FileUtils.rm_rf(src)
  FileUtils.mkdir_p(src)
  sh(src, "git", "init", "-q")
  sh(src, "git", "fetch", "-q", "--depth", "1", "https://github.com/#{pins["spinel"]["repo"]}", commit)
  sh(src, "git", "checkout", "-q", "FETCH_HEAD")
  flux = File.join(src, "fluxpinel")
  sh(flux, "make", "deps")
  sh(flux, "make", "-j#{[`nproc`.to_i, 1].max}", "host", "HOST=build/logq", "HOST_NAME=logq", "KERNEL=examples/logq/app.rb",
     "KERNEL_MAIN=Logq.main",
     "KERNEL_ENTRIES=Logq.main,Logq.all,Logq.where,Logq.slower,Logq.where_block,Logq.top,Logq.count_by")
  File.write(stamp, "#{commit}\n")
end
flux = File.join(src, "fluxpinel")
# the log from this commit's gen.rb
log = File.join(work, "access-#{commit[0, 9]}-#{lines}.log")
unless File.exist?(log)
  out, status = Open3.capture2("ruby", "examples/logq/gen.rb", lines.to_s, chdir: flux)
  abort "gen.rb failed" unless status.success?
  File.write(log, out)
end
File.write(File.join(work, "run.rb"), "Logq.main(ARGV)\n")

cruby = ->(*flags) { ["ruby", *flags, "-r", "./kernel/fluxpinel_cruby.rb", "-r", "./examples/logq/app.rb", File.join(work, "run.rb")] }
engines = {
  "CRuby" => cruby.call,
  "CRuby + YJIT" => cruby.call("--yjit"),
  "CRuby + ZJIT" => cruby.call("--zjit"),
  "Spinel + Fluxpinel" => ["build/logq/logq"]
}
queries = %w[errors.rb per_row_block.rb]

puts
puts `ruby -v`.strip
puts "Spinel/Fluxpinel #{commit[0, 9]}, Fluxpinel #{File.read(File.join(flux, "VERSION")).strip}"
puts File.read("/proc/cpuinfo")[/model name\s*:\s*(.*)/, 1].to_s + ", #{`nproc`.strip} cores, #{`uname -sr`.strip}"
puts "#{lines} lines, median of #{runs} runs, taskset -c 2, wall time of the whole process"
puts
puts format("%-18s %s", "", queries.map { |q| q.ljust(18) }.join)
expected = {}
engines.each do |name, cmd|
  cells = queries.map do |query|
    args = ["taskset", "-c", "2", *cmd, log, "examples/logq/queries/#{query}"]
    times = Array.new(runs) do
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      out, status = Open3.capture2(*args, chdir: flux)
      elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
      abort "#{name} #{query}: exit #{status.exitstatus}" unless status.success?
      expected[query] ||= out
      abort "#{name} #{query}: output differs from CRuby's" unless out == expected[query]
      elapsed
    end
    format("%.2f s", times.sort[runs / 2]).ljust(18)
  end
  puts format("%-18s %s", name, cells.join)
end
