# The lesson's compute race at native size: 4 threads, fib(N) x ROUNDS each.
# Wall time for the whole run (warm-up included) and the last round alone
# (warmed up).  ruby [--yjit] tools/bench/compute_threads.rb ; N=30 ROUNDS=10
def fib(n) = n < 2 ? n : fib(n - 1) + fib(n - 2)
n = Integer(ENV.fetch("N", "30")); rounds = Integer(ENV.fetch("ROUNDS", "10"))
clock = -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }
start = clock.()
last = Array.new(4)
4.times.map { |i|
  Thread.new { rounds.times { t = clock.(); fib(n); last[i] = clock.() - t } }
}.each(&:join)
engine = RUBY_ENGINE == "ruby" ? "ruby#{" +YJIT" if defined?(RubyVM::YJIT) && RubyVM::YJIT.enabled?}" : RUBY_DESCRIPTION[/(Oracle )?GraalVM \w+/]
puts format("%-16s fib(%d) x %d x 4 threads: total %.2f s, last round %.0f ms", engine, n, rounds, clock.() - start, last.max * 1000)
