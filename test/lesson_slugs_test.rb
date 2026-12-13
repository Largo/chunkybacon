# frozen_string_literal: true

# tools/lesson_slugs.rb: the slugs it gives new lessons
#   ruby test/lesson_slugs_test.rb
require "minitest/autorun"
require_relative "../tools/lesson_slugs"

class LessonSlugsTest < Minitest::Test
  def course(*lessons) = { "ui" => { "de" => {}, "en" => { "workshopSlug" => "workshop" } }, "lessons" => lessons }
  def lesson(id, title) = { "id" => id, "en" => { "title" => title } }

  def test_a_slug_comes_from_the_short_title
    assert_equal({ "en" => { "strings" => "strings" } }, LessonSlugs.missing(course(lesson("strings", "Strings – working with text"))))
  end

  # the router reads a slug before an id: /en/hash must stay lesson hash
  def test_no_slug_is_another_lessons_id
    slugs = LessonSlugs.missing(course(lesson("hash", "Hashes"), lesson("intro", "Hash – a first look")))["en"]
    assert_equal "hashes", slugs["hash"]
    refute_equal "hash", slugs["intro"]
  end

  def test_no_slug_is_the_workshops_word
    refute_equal "workshop", LessonSlugs.missing(course(lesson("w", "Workshop")))["en"]["w"]
  end

  def test_an_existing_slug_is_kept_and_taken
    taken = lesson("a", "Loops").tap { |l| l["en"]["slug"] = "loops" }
    slugs = LessonSlugs.missing(course(taken, lesson("b", "Loops – again")))["en"]
    refute slugs.key?("a")
    refute_equal "loops", slugs["b"]
  end
end
