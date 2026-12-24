# run_tests in cells (html/minitest_cells.rb): a cell that runs again finds
# its tests again, and only those it holds now.
#
#   ruby test/minitest_cells_test.rb
#
# The classes under test are Minitest classes themselves, so this file does
# without Minitest's autorun: each case is a plain comparison.
ENV["MT_NO_PLUGINS"] = "1"
require "minitest"
require "stringio"
require_relative "../html/minitest_cells"

# serial, as on the page (main.rb): the thread pool would hang after a run that raised
Minitest.parallel_executor = Object.new.tap { |stub| def stub.shutdown = nil }
Minitest::Runnable.runnables.clear
$failures = 0

def report(code)
  old, $stdout = $stdout, StringIO.new
  TOPLEVEL_BINDING.eval(code)
  MinitestCells.run
  $stdout.string[/\d+ runs, \d+ assertions, \d+ failures, \d+ errors/]
ensure
  $stdout = old
end

def check(name, got, want)
  puts "#{got == want ? "PASS" : "FAIL"} #{name}#{" - got #{got.inspect}, want #{want.inspect}" unless got == want}"
  $failures += 1 unless got == want
end

GREEN = "class TestA < Minitest::Test\n  def test_one = assert(true)\n  def test_two = assert(true)\nend"
check "the first run", report(GREEN), "2 runs, 2 assertions, 0 failures, 0 errors"
check "the same cell again", report(GREEN), "2 runs, 2 assertions, 0 failures, 0 errors"
check "a test that now fails", report(GREEN.sub("assert(true)", "assert(false)")), "2 runs, 2 assertions, 1 failures, 0 errors"
check "a renamed test does not run under its old name", report(GREEN.sub("test_one", "test_first")), "2 runs, 2 assertions, 0 failures, 0 errors"
check "a deleted test is gone", report("class TestA < Minitest::Test\n  def test_two = assert(true)\nend"), "1 runs, 1 assertions, 0 failures, 0 errors"
check "another cell's class alone", report("class TestB < Minitest::Test\n  def test_b = refute(false)\nend"), "1 runs, 1 assertions, 0 failures, 0 errors"
check "setup first, then the tests",
      report("class TestB < Minitest::Test\n  def setup = @n = 1\n  def test_b = assert_equal(1, @n)\nend"), "1 runs, 1 assertions, 0 failures, 0 errors"
check "nothing new, nothing to run", report("1 + 1"), "0 runs, 0 assertions, 0 failures, 0 errors"
check "reopened twice before a run: both keep their tests",
      report("class TestC < Minitest::Test\n  def test_c = assert(true)\nend\nclass TestC < Minitest::Test\n  def test_d = assert(true)\nend"),
      "2 runs, 2 assertions, 0 failures, 0 errors"

RAISES = "class TestD < Minitest::Test\n  def self.runnable_methods = $broken ? raise(ArgumentError, \"broken\") : super\n  def test_d = assert(false)\nend"
$broken = true
check "a run that raises", (report(RAISES) rescue $!.message), "broken"
$broken = false
check "the corrected cell after it runs its test", report(RAISES), "1 runs, 1 assertions, 1 failures, 0 errors"

puts $failures.zero? ? "ALL MINITEST CELL CHECKS OK" : "#{$failures} failures"
exit($failures.zero? ? 0 : 1)
