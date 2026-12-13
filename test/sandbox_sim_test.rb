# The virtual filesystem behind File/Dir for relative paths (html/sandbox_sim.rb):
#   ruby test/sandbox_sim_test.rb
require "minitest/autorun"
require_relative "../html/sandbox_sim"

class SandboxSimTest < Minitest::Test
  def setup = SandboxFS.reset!

  # a cell's __dir__ is ".", so File.join(__dir__, name) makes "./name"
  def test_dot_slash_is_the_same_file
    File.write("./quittung.txt", "Speck 2.50")
    assert_equal "Speck 2.50", File.read("quittung.txt")
    assert File.exist?("./quittung.txt")
  end

  def test_a_glob_finds_files_with_or_without_dot_slash
    File.write("./quittung.txt", "Speck 2.50")
    assert_includes Dir.glob("*.txt"), "quittung.txt"
    assert_includes Dir.glob("./*.txt"), "./quittung.txt", "as on a disk, the prefix stays"
    assert_equal Dir.glob("*.txt").map { |f| "./#{f}" }, Dir.glob("./*.txt")
  end

  def test_append_mode_appends
    File.write("log.txt", "a\n")
    File.write("log.txt", "b\n", mode: "a")
    File.write("log.txt", "c\n", mode: File::WRONLY | File::APPEND)
    assert_equal "a\nb\nc\n", File.read("log.txt")
    File.write("neu.txt", "x", mode: "a")
    assert_equal "x", File.read("neu.txt"), "appending to no file makes it"
  end

  def test_write_answers_bytes_as_on_a_disk
    assert_equal 4, File.write("u.txt", "üü")
    assert_equal 2, File.write("u.txt", "ab", mode: "a")
    assert_equal "üüab", File.read("u.txt")
  end

  def test_readlines_and_foreach_read_the_store
    File.write("notes.txt", "milk\nbread\n")
    assert_equal ["milk\n", "bread\n"], File.readlines("notes.txt")
    assert_equal %w[milk bread], File.readlines("notes.txt", chomp: true)
    lines = []
    assert_nil File.foreach("notizen.txt", chomp: true) { |l| lines << l }
    assert_equal SandboxFS::DEMO_FILES["notizen.txt"].lines(chomp: true), lines
    assert_equal ["milk\n", "bread\n"], File.foreach("notes.txt").to_a
    assert_raises(Errno::ENOENT) { File.readlines("nope.txt") }
  end
end
