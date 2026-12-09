# Fair comparison: warm up first, then measure steady state.
# Moved from /tmp/par/bench2.rb; numbers in docs/facts/truffleruby.md. Run with `ruby --yjit` too (fair-claims).
# The output line names the configuration (ruby / ruby +YJIT / GraalVM CE / Oracle GraalVM) and the settings.
# MODE=json|erb|both  THREADS=n  DOC_MB=size  SECS=measure time
require "json"
require "erb"
require "etc"
mode = ENV.fetch("MODE", "both"); threads = Integer(ENV.fetch("THREADS", "8")); secs = Float(ENV.fetch("SECS", "10"))
rows = Integer(ENV.fetch("DOC_MB", "2")) * 1_000_000 / 100
doc = JSON.generate(Array.new(rows) { |i| { "id" => i, "name" => "bacon #{i}", "price" => i * 1.5, "tags" => %w[chunky crispy] } })
page = ERB.new(<<~ERB)
  <table><% report.each do |r| %><tr><td><%= r[:id] %></td><td><%= r[:name] %></td><td><%= format("%.2f", r[:price]) %></td></tr><% end %></table>
ERB
report = Array.new(5000) { |i| { id: i, name: "row #{i}", price: i * 0.1 } }
json_job = -> { JSON.parse(doc) }
class Renderer; end
page.def_method(Renderer, "render(report)")
RENDERER = Renderer.new
erb_job = -> { RENDERER.render(report) }
jobs = case mode
       when "json" then [json_job] * threads
       when "erb" then [erb_job] * threads
       else [json_job] * (threads / 2) + [erb_job] * (threads - threads / 2)
       end
cpu = -> { Process.clock_gettime(Process::CLOCK_PROCESS_CPUTIME_ID) }
now = -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }
# warm-up: every job, on its own thread, for a while
jobs.map { |j| Thread.new { t = now.(); j.() while now.() - t < secs / 2 } }.each(&:join)
counts = Array.new(jobs.size, 0)
w0, c0 = now.(), cpu.()
jobs.each_with_index.map { |j, i| Thread.new { t = now.(); (j.(); counts[i] += 1) while now.() - t < secs } }.each(&:join)
wall = now.() - w0
json_ops = counts.each_with_index.sum { |c, i| jobs[i].equal?(json_job) ? c : 0 }
erb_ops = counts.sum - json_ops
engine = RUBY_ENGINE == "ruby" ? "ruby#{" +YJIT" if defined?(RubyVM::YJIT) && RubyVM::YJIT.enabled?}" : RUBY_DESCRIPTION[/(Oracle )?GraalVM \w+/]
puts format("%-16s %-4s %d thr, %g s warm-up, %g s measured: json %7.1f/s  erb %7.1f/s  cores busy %.1f",
            engine, mode, threads, secs / 2, secs, json_ops / wall, erb_ops / wall, (cpu.() - c0) / wall)
