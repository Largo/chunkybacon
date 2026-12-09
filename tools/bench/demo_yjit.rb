# Where the time of the lesson's small Helvetic Ruby demo goes (truffleruby cell 15),
# natively, CRuby with and without YJIT:  ruby tools/bench/demo_yjit.rb
# Takes the demo from html/lessons.js, runs it as the lesson does (a script of
# its own), and also with only the 4 JSON.parse jobs or only the 4 ERB jobs.
# "start" = ruby -e 'require "json"; require "erb"' (start + loading, no work).
# The demo's progress loop is cut (it sleeps in 0.25 s steps); threads are joined.
# Median wall time of 7 runs. CRUBY=path overrides `ruby`.
require "json"

src = File.read(File.expand_path("../../html/lessons.js", __dir__))
lessons = JSON.parse(src[/window\.LESSONS_JSON = JSON\.stringify\((.*)\);\s*\z/m, 1])
cell = lessons["lessons"].find { _1["id"] == "truffleruby" }["en"]["cells"].find { _1["code"].to_s.include?("demo = <<~'RUBY'") }
demo = cell["code"][/demo = <<~'RUBY'\n(.*?)\nRUBY/m, 1].gsub(/^  /, "")
jobs = "JOBS = [-> { JSON.parse(doc) }] * 4 + [-> { Report.new.render(rows) }] * 4"
loop_re = /^until threads\.none\?\(&:alive\?\).*?^end\n/m
(demo.include?(jobs) && demo.match?(loop_re)) or abort "the demo in html/lessons.js changed; update this script"
demo = demo.sub(loop_re, "")
variants = {
  "start" => 'require "json"; require "erb"',
  "demo (4 JSON + 4 ERB)" => demo,
  "4 JSON only" => demo.sub(jobs, jobs.sub("[-> { Report.new.render(rows) }] * 4", "[-> { Report.new.render(rows) }] * 0")),
  "4 ERB only" => demo.sub(jobs, jobs.sub("[-> { JSON.parse(doc) }] * 4", "[-> { JSON.parse(doc) }] * 0"))
}

def median_ms(cmd)
  ts = Array.new(7) do
    t = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    system(*cmd, out: File::NULL, exception: true)
    Process.clock_gettime(Process::CLOCK_MONOTONIC) - t
  end
  (ts.sort[3] * 1000).round
end

cruby = ENV.fetch("CRUBY", "ruby")
[[cruby], [cruby, "--yjit"]].each do |cmd|
  puts IO.popen([*cmd, "-v"], &:read)
  variants.each { |name, code| puts format("  %-22s median %4d ms", name, median_ms([*cmd, "-e", code])) }
end
