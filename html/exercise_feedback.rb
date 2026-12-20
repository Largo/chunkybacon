# What a failed check says about the attempt in the cell: an exercise ("x")
# may carry "feedback", a list of { "if" => a Ruby condition, "say" => a
# text }. The conditions see what the check sees (output, result, code and
# the cell's own variables); after a failed check the first one that holds
# is answered with its text, in place of a hint (docs/HANDOVER.md §6v,
# docs/PEDAGOGY.md P14). Like "check", the conditions are the same in en,
# ja, fr and it; the texts are each language's own.
#
# A text may quote the attempt: %{shown} is what the cell showed (its
# output, or "=> value" where it printed nothing), %{output} and %{result}
# the two alone - escaped and shortened, as <code>.
#
# Pure Ruby: main.rb asks it after check_exercise, test/check_harness.rb
# proves each entry with a wrong answer of its own.
module ExerciseFeedback
  FILE = "feedback.rb"
  PLACEHOLDER = /%\{(shown|output|result)\}/
  MAX = 80

  module_function

  # the index of the first entry whose condition holds in +bind+, or nil; a
  # condition that raises (a variable the attempt never made) does not hold
  def first(entries, bind)
    return nil unless entries.is_a?(Array)

    entries.each_index.find { |i| holds?(entries[i], bind) }
  end

  def holds?(entry, bind)
    return false unless entry.is_a?(Hash) && entry["if"].is_a?(String) && entry["say"].is_a?(String)

    !!eval(entry["if"], bind, FILE) # rubocop:disable Security/Eval - the lesson's own condition, like its check
  rescue Exception => e # rubocop:disable Lint/RescueException - like main.rb's check_exercise
    # past ▶'s time limit: the check says so (main.rb's check_exercise)
    raise if defined?(AutoRun::TooLong) && e.is_a?(AutoRun::TooLong)

    false
  end

  # the text of the first entry that holds, its placeholders filled, or nil
  def text(entries, bind, output, result)
    i = first(entries, bind) or return nil
    fill(entries[i]["say"], output, result)
  end

  def fill(say, output, result)
    say.gsub(PLACEHOLDER) do
      case Regexp.last_match(1)
      when "output" then code_html(printed(output))
      when "result" then code_html(inspected(result))
      else code_html(output.to_s.strip.empty? ? "=> #{inspected(result)}" : printed(output))
      end
    end
  end

  # up to three printed lines on one, shortened
  def printed(output)
    lines = output.to_s.strip.split("\n").map(&:rstrip)
    text = lines.first(3).join(" ⏎ ")
    text += " ⏎ …" if lines.length > 3
    shorten(text)
  end

  def inspected(value)
    shorten(value.inspect)
  rescue Exception # rubocop:disable Lint/RescueException - an inspect of the learner's own may raise
    value.class.to_s
  end

  def shorten(text) = text.length > MAX ? "#{text[0, MAX - 1]}…" : text

  def code_html(text)
    "<code>#{text.gsub('&', '&amp;').gsub('<', '&lt;').gsub('>', '&gt;')}</code>"
  end
end
