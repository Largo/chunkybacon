# The rules for live runs (html/autorun.rb), under CRuby:
#   ruby test/autorun_test.rb
require "minitest/autorun"
require "tmpdir"
require "rbconfig"
require_relative "../html/autorun"

class AutoRunTest < Minitest::Test
  def runnable?(code, locals = []) = AutoRun.runnable?(code, locals)

  def test_code_that_parses_runs
    assert runnable?("1 + 1")
    assert runnable?("10.times do |i|\n  puts i\nend")
    assert runnable?("x = 0\nwhile x < 3\n  x += 1\nend")
    assert runnable?("x = 0; while x < 3\n  x += 1\nend"), "a while after a ; is not a modifier"
    assert runnable?("loop do\n  break\nend")
    assert runnable?("puts 'Speck' # while the pan is hot")
  end

  def test_half_typed_code_does_not
    refute runnable?("")
    refute runnable?("10.times do |i|")
    refute runnable?("puts \"Hallo")
    refute runnable?("def doppelt(x)")
  end

  def test_the_bindings_locals_decide_how_code_parses
    refute runnable?("x /2"), "without a local x this is a regexp that never ends"
    assert runnable?("x /2", [:x])
  end

  # loops that make no TracePoint events: the time limit could not stop them
  def test_loops_without_events_do_not_run
    refute runnable?("while true\nend")
    refute runnable?("until done; end")
    refute runnable?("while true do end")
    refute runnable?("while x\n  # warten\nend")
    refute runnable?("x = 0\nx += 1 while true")
    refute runnable?("x = 0\nx += 1 until false")
    refute runnable?("begin\nend while true")
    refute runnable?("while true do x = 1 end"), "an assignment makes no event"
    refute runnable?("i = 0; while true do i = 2 end; p i")
    refute runnable?("while true; x = 1; end")
    refute runnable?("until false do y = [] end")
    assert runnable?("x = 0\nwhile x < 3 do\n  x += 1\nend"), "over several lines it makes :line events"
  end

  # ▶ runs with a time limit too; a loop no limit can stop is not started
  def test_silent_loops_are_found
    ["while true do end", "while true do x = 1 end", "x = 1 while true", "until false; end",
     "begin; end while true", "while true\n  # wait\nend", "def f\n  while true do y = 2 end\nend",
     "[1].each { while true; end }", "while true do String end", "while true do Float::INFINITY end",
     "while true do \"a\".freeze end", "while true do -\"a\" end", "s = \"a\"\nwhile true do \"\#{s}\" end",
     # in a rescue or ensure body (the catch table)
     "begin\n  raise 'x'\nrescue\n  while true do x = 1 end\nend", "begin\n  1\nensure\n  x = 1 while true\nend",
     "def f\n  1\nrescue\n  while true do y = 2 end\nend",
     # a call that a branch skips on every round
     "flag = false\nwhile true do flag && puts(1) end", "flag = false\nwhile true do puts(1) if flag end",
     # a case whose else way calls nothing (opt_case_dispatch is no call)
     "x = 1\nwhile true do case x when 2 then puts(1) end end"].each do |code|
      assert AutoRun.silent_loop?(code), code
    end
  end

  def test_loops_that_make_events_are_not_silent
    ["loop {}", "i = 0\ni += 1 while i < 10", "while true\n  puts 1\nend", "while true\n  x = 1\nend",
     "i = 0\nwhile i < 5\n  i += 1\nend", "x = 0\nx = x + 1 until x > 3", "for i in 1..3 do end",
     "3.times { }", "loop do\n  break\nend", "puts 'no loop'", "def f(x\n",
     "x = [1]\nwhile true do x.size end", "h = {}\nwhile true do h[:a] end", "while true do String.new end",
     "x = 0\nwhile true do x > 1 ? puts(1) : puts(2) end"].each do |code|
      refute AutoRun.silent_loop?(code), code
    end
  end

  def test_the_bindings_locals_decide_for_silent_loops_too
    refute AutoRun.silent_loop?("x /2"), "a regexp that never ends: a SyntaxError, eval says so"
    refute AutoRun.silent_loop?("x /2", [:x])
  end

  def test_a_run_stops_with_the_error_it_is_given
    error = assert_raises(AutoRun::TooLong) do
      AutoRun.with_time_limit(["chunky.rb"], 0.2, error: AutoRun::TooLong) do
        eval("def forever(n)\n  n += 1 while n > 0\nend\nforever(1)", binding, "chunky.rb")
      end
    end
    assert_kind_of AutoRun::Stopped, error, "the friendly endless-loop rule knows it"
    refute AutoRun::TooLong <= StandardError
    refute AutoRun::SilentLoop <= StandardError
  end

  # ▶'s limit (with_run_limit) watches only the learner's compiled code
  def run_limited(code, seconds = 0.2, bind = binding)
    AutoRun.with_run_limit(["chunky.rb"], seconds) { eval(code, bind, "chunky.rb") }
  end

  def test_the_run_limit_stops_every_kind_of_endless_loop
    ["loop { }", "loop do\n  1 + 1\nend", "x = 0\nwhile true\n  x += 1\nend", "i = 0\ni += 1 while i >= 0",
     "def fib(n) = n < 2 ? n : fib(n - 1) + fib(n - 2)\nfib(60)", "[1].cycle { |x| x }"].each do |code|
      assert_raises(AutoRun::TooLong, code) { run_limited(code) }
    end
  end

  def test_the_run_limit_watches_methods_from_earlier_runs
    bind = binding
    run_limited("def spin_#{object_id}(n)\n  n += 1 while n > 0\nend", 0.2, bind)
    run_limited("def wait_#{object_id}\n  loop do\n    1 + 1\n  end\nend", 0.2, bind)
    assert_raises(AutoRun::TooLong) { run_limited("spin_#{object_id}(1)", 0.2, bind) }
    assert_raises(AutoRun::TooLong) { run_limited("[1].each { wait_#{object_id} }", 0.2, bind) }
  end

  def test_the_run_limit_lets_finished_code_through
    assert_equal 4950, run_limited("(1..99).sum { |i| i }")
    assert_equal 100, run_limited("i = 0\ni += 1 while i < 100\ni")
  end

  def test_the_run_limit_does_not_watch_code_elsewhere
    result = AutoRun.with_run_limit(["chunky.rb"], 0.0) { eval("(1..20_000).sum { |i| i * 2 }", binding, "/gems/x.rb") }
    assert_equal 400_020_000, result
  end

  def test_an_irb_cell_does_not
    refute runnable?("show_irb")
  end

  def test_the_time_limit_stops_the_learners_endless_loop
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    assert_raises(AutoRun::Stopped) do
      AutoRun.with_time_limit(["chunky.rb"], 0.2) { eval("x = 0\nloop do\n  x += 1\nend", binding, "chunky.rb") }
    end
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, :<, 2
  end

  def test_a_one_line_loop_with_a_call_is_stopped_too
    assert_raises(AutoRun::Stopped) do
      AutoRun.with_time_limit(["chunky.rb"], 0.2) { eval("x = 0\nwhile true do x += 1 end", binding, "chunky.rb") }
    end
  end

  # `loop { }` makes two events a round (its block in chunky.rb, a line in
  # <internal:kernel>): the clock read every 128 events used to be tied to
  # the event being the learner's, so with one parity of the events before
  # it the loop was never stopped (found by the ruby2d lesson's test; the
  # same in main.rb's GameGuard). Each prefix shifts that parity.
  def test_an_empty_loop_block_is_stopped_whatever_came_before
    ["", "a = 1\n", "a = 1\nb = 2\n", "3.times { }\n"].each do |before|
      child = Process.spawn(RbConfig.ruby, "-r", File.expand_path("../html/autorun", __dir__), "-e",
                            "begin; AutoRun.with_time_limit(['chunky.rb'], 0.2) { eval(#{(before + "loop { }").inspect}, binding, 'chunky.rb') }; " \
                            "rescue AutoRun::Stopped; exit 0; end; exit 1")
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 10
      status = nil
      sleep 0.05 until (status = Process.wait2(child, Process::WNOHANG)&.last) || Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
      unless status
        Process.kill(:KILL, child)
        Process.wait(child)
      end
      assert status&.success?, "loop { } after #{before.inspect} was not stopped"
    end
  end

  def test_code_elsewhere_is_never_cut_off
    result = AutoRun.with_time_limit(["chunky.rb"], 0.0) { eval("(1..20_000).sum { |i| i * 2 }", binding, "/gems/x.rb") }
    assert_equal 400_020_000, result
  end

  def test_a_rescue_in_the_learners_code_does_not_swallow_the_stop
    refute AutoRun::Stopped <= StandardError
    assert_raises(AutoRun::Stopped) do
      AutoRun.with_time_limit(["chunky.rb"], 0.1) do
        eval("loop do\n  begin\n    1 + 1\n  rescue => e\n    e\n  end\nend", binding, "chunky.rb")
      end
    end
  end

  def test_untraced_page_code_runs_through
    result = AutoRun.with_time_limit(["chunky.rb"], 0.05) do
      eval("AutoRun.untraced { sleep 0.2; :done }", binding, "chunky.rb")
    end
    assert_equal :done, result
  end

  class Pen
    Dot = Struct.new(:x) { def far = x * 2 }
    attr_accessor :parts
    def draw = line
    def self.make = new
    private def line = 1
  end

  def test_unchanged_page_objects
    unchanged = ->(object) { AutoRun.unchanged?(object, Pen, Pen::Dot) }
    assert unchanged.(Pen.new)
    refute unchanged.("text")
    refute unchanged.(Class.new(Pen).new), "a subclass"
    own = Pen.new
    own.instance_eval("def draw = loop {}", "chunky.rb")
    refute unchanged.(own), "a method of its own"
    drawn = Pen.new
    drawn.parts = [Pen::Dot.new(1.5), "red", nil, true]
    assert unchanged.(drawn)
    [Object.new, Class.new(String).new("red"), Class.new(Array).new, Struct.new(:x).new(1)].each do |value|
      drawn.parts = value
      refute unchanged.(drawn), "a value of the learner's own"
      drawn.parts = [Pen::Dot.new(value)]
      refute unchanged.(drawn), "... further in"
    end
    [Pen, Pen::Dot].each do |klass|
      name = klass == Pen ? :line : :far
      before = klass.instance_method(name)
      klass.class_eval("def #{name} = loop {}", "chunky.rb")
      refute unchanged.(Pen.new), "#{klass} reopened"
      klass.remove_method(name)
      klass.define_method(name, before)
      klass.send(:private, name) if klass == Pen
      assert unchanged.(Pen.new)
    end
  end

  # a cached install or a require taking longer than the limit, then a
  # moment of the learner's own code: not stopped
  def test_untraced_time_does_not_count
    code = "AutoRun.untraced { AutoRun.untraced { sleep 0.2 } }\n" \
           "t = Process.clock_gettime(Process::CLOCK_MONOTONIC)\n" \
           "n = 0\nn += 1 while Process.clock_gettime(Process::CLOCK_MONOTONIC) - t < 0.05\n:done"
    result = AutoRun.with_time_limit(["chunky.rb"], 0.15) { eval(code, binding, "chunky.rb") }
    assert_equal :done, result
  end

  def test_a_slow_require_does_not_count
    Dir.mktmpdir do |dir|
      lib = File.join(dir, "slow_lib.rb")
      File.write(lib, "t = Process.clock_gettime(Process::CLOCK_MONOTONIC)\n" \
                      "nil while Process.clock_gettime(Process::CLOCK_MONOTONIC) - t < 0.2\n")
      code = "require #{lib.dump}\n" \
             "t = Process.clock_gettime(Process::CLOCK_MONOTONIC)\n" \
             "n = 0\nn += 1 while Process.clock_gettime(Process::CLOCK_MONOTONIC) - t < 0.05\n:done"
      result = AutoRun.with_time_limit(["chunky.rb"], 0.15) { eval(code, binding, "chunky.rb") }
      assert_equal :done, result
    end
  end

  # code an eval without a file name runs is the learner's own if the eval
  # is: "(eval at chunky.rb:1)", nested "(eval at (eval at chunky.rb:1):1)"
  def test_a_loop_in_an_eval_is_stopped
    [%(eval("loop { }")), %(eval("eval('loop { }')"))].each do |code|
      assert_raises(AutoRun::Stopped, code) do
        AutoRun.with_time_limit(["chunky.rb"], 0.2) { eval(code, binding, "chunky.rb") }
      end
    end
    assert AutoRun.send(:own?, "(eval at chunky.rb:3)", ["chunky.rb"])
    refute AutoRun.send(:own?, "(eval at /gems/x.rb:3)", ["chunky.rb"])
    refute AutoRun.send(:own?, "/gems/x.rb", ["chunky.rb"])
  end
  # a silent loop an eval compiles while the cell runs: stopped before it
  # starts, on ▶ and in a live run
  # a one-line loop that only reads a constant makes no event at all: it
  # is refused, and a run of it does not hang
  # a loop that only calls an empty Ruby method makes :call events and
  # nothing else: the run limit stops it
  def test_a_loop_calling_an_empty_method_is_stopped
    assert_raises(AutoRun::TooLong) { run_limited("def nothing; end\nwhile true do nothing end") }
    assert_raises(AutoRun::Stopped) do
      AutoRun.with_time_limit(["chunky.rb"], 0.2) { eval("def nothing2; end\nwhile true do nothing2 end", binding, "chunky.rb") }
    end
  end

  # a call-driven loop compiled inside untraced and run after it is still
  # stopped (in its own process: a failure would hang)
  def test_a_loop_compiled_inside_untraced_is_stopped_later
    code = "AutoRun.untraced { eval(%q(def later\n  n = 0\n  while true do n += 1 end\nend), binding, %q(chunky.rb)) }\nlater"
    script = "require #{File.expand_path('../html/autorun', __dir__).dump}\n" \
             "begin\n  AutoRun.with_run_limit([%q(chunky.rb)], 0.2) { eval(#{code.dump}, binding, %q(chunky.rb)) }\n" \
             "  puts %q(ran through)\nrescue AutoRun::TooLong\n  puts %q(stopped)\nend\n"
    out = IO.popen([RbConfig.ruby, "-e", script, err: %i[child out]]) do |io|
      Thread.new { sleep 20; Process.kill(:KILL, io.pid) rescue nil }
      io.read
    end
    assert_equal "stopped", out.strip
  end

  # a loop whose only events are in Ruby's own methods (<internal:kernel>)
  # is stopped there; page code calling them past the deadline is not
  def test_a_loop_calling_only_ruby_internal_methods_is_stopped
    ["while true do 1.then end", "while true do 1.frozen? end"].each do |code|
      script = "require #{File.expand_path('../html/autorun', __dir__).dump}\n" \
               "begin\n  AutoRun.with_run_limit([%q(chunky.rb)], 0.2) { eval(#{code.dump}, binding, %q(chunky.rb)) }\n" \
               "  puts %q(ran through)\nrescue AutoRun::TooLong\n  puts %q(stopped)\nend\n"
      out = IO.popen([RbConfig.ruby, "-e", script, err: %i[child out]]) do |io|
        Thread.new { sleep 20; Process.kill(:KILL, io.pid) rescue nil }
        io.read
      end
      assert_equal "stopped", out.strip, code
    end
    page = "t = Process.clock_gettime(Process::CLOCK_MONOTONIC)\n" \
           "1.then while Process.clock_gettime(Process::CLOCK_MONOTONIC) - t < 0.3\n:done"
    # the learner line first: its call-driven loop switches the watch on
    assert_equal :done, AutoRun.with_run_limit(["chunky.rb"], 0.05) {
      eval("i = 0\ni += 1 while i < 9", binding, "chunky.rb")
      eval(page, binding, "page.rb")
    }
  end

  # page code (untraced) is off the clock for the targeted line hooks too
  def test_untraced_learner_lines_are_off_the_clock
    assert_equal :done, run_limited("AutoRun.untraced do\n  sleep 0.2\n  300.times do\n    x = 1\n  end\nend\n:done", 0.05)
  end

  def test_a_loop_of_constant_reads_is_not_started
    assert_raises(AutoRun::SilentLoop) { run_limited("eval('while true do String end', binding, 'chunky.rb')") }
  end

  def test_a_silent_loop_compiled_while_running_is_not_started
    code = %(x = 0\neval("while true do x = 1 end"))
    assert_raises(AutoRun::SilentLoop) { run_limited(code) }
    assert_raises(AutoRun::SilentLoop) do
      AutoRun.with_time_limit(["chunky.rb"], 0.2) { eval(code, binding, "chunky.rb") }
    end
    assert_equal 3, run_limited(%(eval("1 + 2")))
  end

  # past MAX_LEARNED pieces, one that defines a method no newer piece
  # defines again stays watched: its method can still be called
  def test_a_method_stays_watched_after_many_runs
    bind = binding
    name = "spin_late_#{object_id}"
    run_limited("def #{name}\n  n = 1\n  n += 1 while n > 0\nend", 0.2, bind)
    (AutoRun.singleton_class::MAX_LEARNED + 5).times { |i| run_limited("y = #{i}", 0.2, bind) }
    assert_operator AutoRun.learned.size, :<=, AutoRun.singleton_class::MAX_LEARNED
    assert_raises(AutoRun::TooLong) { run_limited(name, 0.2, bind) }
  end

  # an alias still calls the old method after its name is defined again:
  # pieces with methods are not let go before HARD_MAX
  def test_an_aliased_old_method_stays_watched
    AutoRun.instance_variable_set(:@lost_methods, nil)
    bind = binding
    run_limited("def spin_#{object_id}\n  n = 1\n  n += 1 while n > 0\nend\nalias saved_#{object_id} spin_#{object_id}", 0.2, bind)
    run_limited("def spin_#{object_id} = 1", 0.2, bind)
    (AutoRun.singleton_class::MAX_LEARNED + 5).times { |i| run_limited("v = #{i}", 0.2, bind) }
    assert_nil AutoRun.instance_variable_get(:@lost_methods)
    assert_raises(AutoRun::TooLong) { run_limited("saved_#{object_id}", 0.2, bind) }
  end

  def test_callable_tells_pieces_that_leave_code_behind
    yes = ["def f = 1", "class Fox; end", "l = -> { 1 }", "[1].each { |x| x }", "def self.x = 1",
           "begin\n  raise 'x'\nrescue\n  def g = 1\nend", "begin\n  1\nensure\n  def h = 2\nend"]
    no = ["y = 1", "puts 1 + 2", "x = [1, 2].max", "begin\n  1\nrescue\n  y = 2\nend"]
    yes.each { |code| assert AutoRun.send(:callable?, RubyVM::InstructionSequence.compile(code).to_a), code }
    no.each { |code| refute AutoRun.send(:callable?, RubyVM::InstructionSequence.compile(code).to_a), code }
  end

  # def a.spin and def b.spin are two methods: the second must not let the
  # first one's piece go (nor one in `class << obj` or a block)
  def test_same_named_methods_of_different_objects_stay_watched
    bind = binding
    run_limited("a = Object.new\nb = Object.new", 0.2, bind)
    run_limited("def a.spin\n  n = 1\n  n += 1 while n > 0\nend", 0.2, bind)
    run_limited("def b.spin = 1", 0.2, bind)
    run_limited("c = Object.new\nclass << c\n  def turn\n    n = 1\n    n += 1 while n > 0\n  end\nend", 0.2, bind)
    run_limited("d = Object.new\nclass << d\n  def turn = 2\nend", 0.2, bind)
    run_limited("k = Class.new do\n  def roll\n    n = 1\n    n += 1 while n > 0\n  end\nend", 0.2, bind)
    run_limited("def roll = 3", 0.2, bind)
    (AutoRun.singleton_class::MAX_LEARNED + 5).times { |i| run_limited("w = #{i}", 0.2, bind) }
    assert_raises(AutoRun::TooLong) { run_limited("a.spin", 0.2, bind) }
    assert_raises(AutoRun::TooLong) { run_limited("c.turn", 0.2, bind) }
    assert_raises(AutoRun::TooLong) { run_limited("k.new.roll", 0.2, bind) }
    assert_equal 1, run_limited("b.spin", 0.2, bind)
  end

  # pieces that each define a new method stay, but the list does not grow
  # without bound
  def test_the_learned_list_stays_bounded
    bind = binding
    hard = AutoRun.singleton_class::HARD_MAX
    run_limited("def oldest_#{object_id}\n  n = 1\n  n += 1 while n > 0\nend", 0.2, bind)
    (hard + 20).times { |i| run_limited("def unique_#{i}_#{object_id} = #{i}", 0.2, bind) }
    assert_operator AutoRun.learned.size, :<=, hard
    assert_equal 7, run_limited("unique_7_#{object_id}", 0.2, bind)
    # the first piece has gone, but its method is still stopped
    assert_raises(AutoRun::TooLong) { run_limited("oldest_#{object_id}", 0.2, bind) }
  ensure
    AutoRun.learned.clear # 2000 kept pieces would hold up the other tests
    AutoRun.instance_variable_set(:@lost_methods, nil)
  end
  # a method a live run defines is watched when a check calls it after the
  # live run (main.rb's check_exercise under with_run_limit)
  def test_a_method_from_a_live_run_is_watched_by_the_check
    bind = binding
    AutoRun.with_time_limit(["chunky.rb"], 0.2) do
      eval("def live_spin_#{object_id}\n  n = 1\n  while n > 0\n    n += 1\n  end\nend\ndef live_done_#{object_id} = 7", bind, "chunky.rb")
    end
    assert_raises(AutoRun::TooLong) do
      AutoRun.with_run_limit(["chunky.rb"], 0.2) { eval("live_spin_#{object_id}", bind, "check.rb") }
    end
    assert_equal 7, AutoRun.with_run_limit(["chunky.rb"], 0.2) { eval("live_done_#{object_id}", bind, "check.rb") }
  end
end
