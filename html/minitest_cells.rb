# run_tests for cells: Minitest runs the test classes registered with it, and
# a class registers once, when it is created. In a notebook a cell runs again
# and only reopens its class, so the second ▶ would find no tests at all
# ("0 runs, 0 assertions, 0 failures") - also with a test that must fail.
#
# So a class that gets a method after a run is registered again, and the
# tests it had in that run are dropped: a test the learner renamed or deleted
# does not go on running.
#
# Pure Ruby on Minitest 5 or 6: main.rb and test/check_harness.rb load it
# once Minitest is there; test/minitest_cells_test.rb.
module MinitestCells
  @ran = {}   # test class => its test methods at its last run

  # Runs the tests defined since the last call and prints Minitest's report.
  # True when all passed.
  def self.run
    Minitest.run([])
  ensure
    # also after a run that raised: the corrected cell finds its class again
    Minitest::Runnable.runnables.each { |klass| @ran[klass] = own_tests(klass) }
    Minitest::Runnable.runnables.clear
  end

  # +klass+ got the method +name+: the first one since its last run?
  def self.defined(klass, name)
    tests = @ran.delete(klass) or return

    (tests - [name]).each { |test| klass.send(:remove_method, test) if own_tests(klass).include?(test) }
    Minitest::Runnable.runnables << klass unless Minitest::Runnable.runnables.include?(klass)
  end

  def self.own_tests(klass) = klass.public_instance_methods(false).grep(/\Atest_/)

  module Hook
    def method_added(name)
      super
      MinitestCells.defined(self, name)
    end
  end
  Minitest::Test.singleton_class.prepend(Hook)
end
