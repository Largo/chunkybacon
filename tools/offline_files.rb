# Writes html/offline-files.txt: what the offline copy holds (html/sw.js,
# docs/HANDOVER.md §6c) - every file the page may load, i.e. everything
# under html/ but the .gz copies (nginx serves them in place of the file),
# notices, the worker's own files, the embedded cell's (embed.html and
# its embed*.js/css: other sites' pages load it, never the offline course)
# the link-preview card in social/ (scrapers fetch it, the page never does)
# lesson_refs.rb (the server's and the tests' twin of shell/bridge.js's
# resolveLessonNumbers; the page never loads it), and what agents read
# (.well-known/ai-catalog.json, llms.txt).
# Only adding, renaming or deleting a file changes the list; an edited file
# is noticed by its ETag.
#
#   ruby tools/offline_files.rb           # rewrite the list
#   ruby tools/offline_files.rb --check   # exit 1 if it is out of date
HTML = File.expand_path("../html", __dir__)
LIST = File.join(HTML, "offline-files.txt")
SKIP = /\.(gz|md)$|\.example\.html$|^(impressum|datenschutz)\.html$|^(sw\.js|offline-files\.txt)$|^embed[-.]|^compile\/toolchain\/|^social\/|^lesson_refs\.rb$|^\.well-known\/|^llms\.txt$/

HEADER = <<~TEXT
  # The files the offline copy holds (html/sw.js): written by
  # tools/offline_files.rb - rerun it after adding, renaming or deleting a
  # file under html/. Paths are relative to this file.
TEXT

# -z: names as they are (without it git quotes "café.png", which then is
# no file); outside a checkout git fails, and an empty list would be written
listed = Dir.chdir(HTML) { `git ls-files -z -co --exclude-standard` }
abort "tools/offline_files.rb: git ls-files failed - run it in a git checkout" unless $?.success?
files = listed.force_encoding(Encoding::UTF_8).split("\0")
           .reject { |path| path.match?(SKIP) || !File.file?(File.join(HTML, path)) }
           .sort
abort "tools/offline_files.rb: no files found under html/" if files.empty?
text = HEADER + files.join("\n") + "\n"

if ARGV.include?("--check")
  current = File.exist?(LIST) && File.read(LIST) == text
  puts current ? "current html/offline-files.txt (#{files.size} files)" : "STALE   html/offline-files.txt: run ruby tools/offline_files.rb"
  exit(current ? 0 : 1)
end
File.write(LIST, text)
puts "wrote   html/offline-files.txt (#{files.size} files)"
