# What a failed check says about the attempt (html/exercise_feedback.rb):
# the first entry whose condition holds, its text with the attempt quoted.
#   ruby test/exercise_feedback_test.rb
require "minitest/autorun"
require_relative "../html/exercise_feedback"

class ExerciseFeedbackTest < Minitest::Test
  ENTRIES = [
    { "if" => 'output.include?("Hello") || result.to_s.include?("Hello")', "say" => "Nearly: the cell shows %{shown}." },
    { "if" => "age.is_a?(String)", "say" => "<code>age</code> is text: %{result}." },
    { "if" => 'code.include?("elseif")', "say" => "Ruby writes <code>elsif</code>." },
    { "if" => "true", "say" => "Not yet: %{output} / %{result}." }
  ].freeze

  # a cell's binding after its run, as main.rb's check_exercise leaves it
  def bind(output: "", result: nil, code: "", **locals)
    b = binding
    locals.each { |name, value| b.local_variable_set(name, value) }
    b
  end

  def say(**given)
    ExerciseFeedback.text(ENTRIES, bind(**given), given[:output].to_s, given[:result])
  end

  def test_the_first_entry_that_holds_answers
    assert_equal 0, ExerciseFeedback.first(ENTRIES, bind(output: "Hello World\n"))
    assert_equal 1, ExerciseFeedback.first(ENTRIES, bind(age: "7"))
    assert_equal 2, ExerciseFeedback.first(ENTRIES, bind(code: "if x\nelseif y\nend"))
    assert_equal 3, ExerciseFeedback.first(ENTRIES, bind(output: "Hi\n"))
    assert_equal 0, ExerciseFeedback.first(ENTRIES, bind(output: "Hello", code: "elseif")), "the earlier entry wins"
  end

  def test_a_condition_that_raises_does_not_hold
    # `age` was never assigned: a NameError, not an answer
    assert_equal 3, ExerciseFeedback.first(ENTRIES, bind(output: "x"))
    assert_nil ExerciseFeedback.first([{ "if" => "nope.zero?", "say" => "x" }, { "if" => "1 +", "say" => "x" },
                                       { "if" => "raise Exception", "say" => "x" }, { "if" => "exit", "say" => "x" }], bind)
  end

  # past ▶'s time limit a condition does not just fail: the check says so
  def test_a_condition_past_the_time_limit_is_not_swallowed
    stub = Module.new
    stub.const_set(:TooLong, Class.new(Exception))
    Object.const_set(:AutoRun, stub) unless defined?(AutoRun)
    assert_raises(AutoRun::TooLong) do
      ExerciseFeedback.first([{ "if" => "raise AutoRun::TooLong", "say" => "x" }, { "if" => "true", "say" => "y" }], bind)
    end
  end

  def test_no_entries_no_answer
    assert_nil ExerciseFeedback.first(nil, bind)
    assert_nil ExerciseFeedback.first([], bind)
    assert_nil ExerciseFeedback.text(nil, bind, "", nil)
    assert_nil ExerciseFeedback.first(["true", { "if" => "true" }, { "say" => "x" }, { "if" => 1, "say" => "x" }], bind), "malformed entries are passed over"
    assert_nil ExerciseFeedback.text([{ "if" => "false", "say" => "x" }], bind, "", nil)
  end

  def test_shown_is_the_output_or_the_value
    assert_equal "Nearly: the cell shows <code>Hello World</code>.", say(output: "Hello World\n")
    assert_equal 'Nearly: the cell shows <code>=&gt; "Hello"</code>.', say(result: "Hello")
  end

  def test_output_and_result_alone
    assert_equal "Not yet: <code>Hi</code> / <code>12</code>.", say(output: "Hi\n", result: 12)
    assert_equal '<code>age</code> is text: <code>"7"</code>.', say(age: "7", result: "7")
    assert_equal "Not yet: <code></code> / <code>nil</code>.", say(output: "")
  end

  def test_the_attempt_is_escaped
    text = say(output: %(<img src=x onerror=alert(1)> & "Hello"\n))
    assert_includes text, "&lt;img src=x onerror=alert(1)&gt; &amp;"
    refute_includes text, "<img"
    assert_includes say(result: "<b>Hello</b>"), "&lt;b&gt;Hello&lt;/b&gt;"
  end

  def test_long_and_many_lined_output_is_shortened
    five = say(output: "Hello\n" * 5)
    assert_equal "Nearly: the cell shows <code>Hello ⏎ Hello ⏎ Hello ⏎ …</code>.", five
    long = say(output: "Hello #{'x' * 300}\n")
    assert_operator long.length, :<, 140
    assert_includes long, "…"
    assert_operator say(result: "Hello" * 100).length, :<, 140
  end

  def test_a_value_whose_inspect_raises_is_named_by_its_class
    odd = Class.new { def inspect = raise("no"); def to_s = "Hello" }.new
    assert_match(/<code>=&gt; #&lt;Class:0x\h+&gt;<\/code>/, say(result: odd))
  end

  def test_a_placeholder_in_the_attempt_is_not_filled_again
    assert_equal "Not yet: <code>%{result}</code> / <code>nil</code>.", say(output: "%{result}")
  end

  def test_other_percent_signs_stay
    assert_equal "50 % of %{name} <code>nil</code>", ExerciseFeedback.fill("50 % of %{name} %{result}", "", nil)
  end
end
