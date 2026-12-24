# The rules of Chunky Mini (html/chunky_llm.rb) that find a name:
#   ruby test/chunky_llm_test.rb
require "minitest/autorun"

class ChunkyLLMTest < Minitest::Test
  # the pattern alone, from the source: the file itself needs the ruby_llm gem
  # (test/check_harness.rb runs it with that)
  NAME_GIVEN = eval(File.read(File.expand_path("../html/chunky_llm.rb", __dir__), encoding: "UTF-8")[/^  NAME_GIVEN = (.+)$/, 1])

  def name_in(text) = text[NAME_GIVEN, 1]

  def test_names
    { "My name is Kaz." => "Kaz", "my name's Kaz" => "Kaz", "I'm Kaz!" => "Kaz", "I’m Kaz" => "Kaz", "Hi, I am Kaz and I like bacon." => "Kaz",
      "call me kaz" => "kaz", "Ich heisse Jürg." => "Jürg", "Mein Name ist Anne-Marie" => "Anne-Marie" }.each do |text, name|
      assert_equal name, name_in(text), text
    end
  end

  def test_no_names
    ["I'm hungry", "I am a fox", "I'm Swiss.", "I'm Kaz's friend", "I'm Learning Ruby", "What's my name?", "Ich bin müde"].each { |text| assert_nil name_in(text), text }
  end
end
