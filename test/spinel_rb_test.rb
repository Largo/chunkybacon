# Minitest for the Spinel lesson's kernel side (html/spinel.rb): CRuby's run
# of the program - what the check reads and the page compares with:
# ruby test/spinel_rb_test.rb   (the page and Spinel itself: node spinel_test.mjs)
require "minitest/autorun"
require "json"
require_relative "../html/spinel"
require_relative "../html/autorun"

class SpinelRbTest < Minitest::Test
  def test_the_oracle_captures_the_output
    program = spinel(%(def fib(n) = n < 2 ? n : fib(n - 1) + fib(n - 2)\nputs fib(20)\np [1, 2]\n))
    assert_kind_of ChunkySpinel::Program, program
    assert program.ok?
    assert_equal "6765\n[1, 2]\n", program.output
    assert_operator program.ms, :>=, 0
  end

  def test_the_cell_keeps_its_own_stdout
    before = $stdout
    spinel(%(puts "inside"\n))
    assert_same before, $stdout
  end

  def test_an_exception_is_the_programs_not_the_cells
    program = spinel(%(puts "before"\nraise ArgumentError, "kaputt\\nmore"\n))
    refute program.ok?
    assert_equal "before\n", program.output
    assert_equal "ArgumentError: kaputt", program.error
  end

  def test_a_syntax_error_is_an_error_of_the_program
    program = spinel("def x(\n")
    refute program.ok?
    assert_match(/\ASyntaxError/, program.error)
  end

  def test_the_program_runs_in_a_scope_of_its_own
    spinel(%(geheim = 42\n))
    refute binding.local_variable_defined?(:geheim)
  end

  def test_only_a_string_is_a_program
    error = assert_raises(ArgumentError) { spinel(nil) }
    assert_match(/<<~RUBY/, error.message)
  end

  def test_inspect_is_short
    assert_equal "#<Spinel::Program 2 lines>", spinel(%(a = 1\nb = 2\n)).inspect
  end

  # lesson `fluxpinel`: the same run by CRuby, marked for the Fluxpinel widget
  def test_fluxpinel_is_the_same_oracle_for_the_interpreter
    program = fluxpinel(%(x = 6\np eval("x * 7")\n))
    assert program.ok?
    assert_equal "42\n", program.output
    assert_equal :fluxpinel, program.engine
    assert_nil spinel(%(p 1\n)).engine
    assert_equal "#<Fluxpinel::Program 2 lines>", program.inspect
  end

  def test_a_fluxpinel_cell_is_wrapped_once
    assert_equal %(fluxpinel("p 1")), ChunkySpinel.cell_source("p 1", :fluxpinel)
    assert_equal %(spinel("p 1")), ChunkySpinel.cell_source("p 1")
    assert_equal %(fluxpinel("p 1")), ChunkySpinel.cell_source(%(fluxpinel("p 1")), :fluxpinel)
    heredoc = %(x = fluxpinel <<~RUBY\n  p 1\nRUBY\n)
    assert_equal heredoc, ChunkySpinel.cell_source(heredoc, :fluxpinel)
    assert_equal %(fluxpinel (<<~R)\np 1\nR\n), ChunkySpinel.cell_source(%(fluxpinel (<<~R)\np 1\nR\n), :fluxpinel)
  end

  # the word in a String or a comment is no call: the cell is still wrapped
  def test_fluxpinel_in_a_string_or_comment_is_wrapped
    [%(puts "fluxpinel (wasm) is an interpreter"\n), %(# fluxpinel(code) runs it\np 1\n),
     %(s = <<~TXT\n  fluxpinel(x)\nTXT\nputs s\n)].each do |code|
      assert_equal "fluxpinel(#{code.inspect})", ChunkySpinel.cell_source(code, :fluxpinel), code
      assert_equal "spinel(#{code.inspect})", ChunkySpinel.cell_source(code), code
    end
    # the other engine's name in a comment or a String: wrapped too
    [%(# spinel (compiled)\nputs 1\n), %(puts "spinel(x) compiles"\n)].each do |code|
      assert_equal "fluxpinel(#{code.inspect})", ChunkySpinel.cell_source(code, :fluxpinel), code
      assert_equal "spinel(#{code.inspect})", ChunkySpinel.cell_source(code), code
    end
    # real calls of spinel stay as they are
    [%(spinel <<~RUBY\n  p 1\nRUBY\n), %(program = spinel(<<~RUBY)\np 1\nRUBY\n), %(spinel("p 1")\n)].each do |code|
      assert_equal code, ChunkySpinel.cell_source(code, :fluxpinel), code
      assert_equal code, ChunkySpinel.cell_source(code), code
    end
  end

  # a live run (main.rb) guards the oracle's file too: `loop { }` in a
  # fluxpinel cell stops after the limit instead of freezing the page
  def test_a_live_run_stops_an_endless_loop_in_the_oracle
    source = ChunkySpinel.cell_source("loop { }", :fluxpinel)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    assert_raises(AutoRun::Stopped) do
      AutoRun.with_time_limit(["chunky.rb"] + ChunkySpinel::ORACLE_FILES, 0.2) { eval(source, binding, "chunky.rb") }
    end
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, :<, 2
    assert_raises(AutoRun::Stopped) do
      AutoRun.with_time_limit(["chunky.rb"] + ChunkySpinel::ORACLE_FILES, 0.2) { spinel("x = 0\nloop do\n  x += 1\nend\n") }
    end
    # a loop in an eval inside the program (its file: "(eval at (fluxpinel):1)"), nested too
    [%(eval("loop { }")), %(eval("eval('loop { }')"))].each do |code|
      source = ChunkySpinel.cell_source(code, :fluxpinel)
      assert_raises(AutoRun::Stopped, code) do
        AutoRun.with_time_limit(["chunky.rb"] + ChunkySpinel::ORACLE_FILES, 0.2) { eval(source, binding, "chunky.rb") }
      end
    end
  end

  # what the shell needs for its widget (shell/spinel.rb): plain strings
  # main.rb hands over, and every ui string it names, in every language
  def test_the_shells_labels_are_in_lessons_js
    text = File.read(File.expand_path("../html/lessons.js", __dir__), encoding: "UTF-8")
    data = JSON.parse(text[/JSON\.stringify\((.*)\);\s*\z/m, 1])
    shell = File.read(File.expand_path("../html/shell/spinel.rb", __dir__))
    keys = shell.scan(/t\("((?:spinel|flux)[A-Za-z]+|irbExitNote)"/).flatten.uniq
    assert_operator keys.size, :>=, 20
    assert_includes keys, "fluxRun"
    data["ui"].each_key do |lang|
      keys.each { |key| assert data["ui"][lang].key?(key), "ui.#{key} missing in #{lang}" }
    end
  end
end
