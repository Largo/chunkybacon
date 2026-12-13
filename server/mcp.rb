# frozen_string_literal: true

# The course as a Model Context Protocol server (docs/HANDOVER.md §7b): an AI
# assistant - Claude, ChatGPT, an editor's agent - asks it for the lessons of
# Let's Ruby instead of explaining Ruby from memory, links the learner to
# them, gives an exercise's hints one step at a time, and hands out code as
# a link that runs it in the learner's browser (the embedded cell). Nothing
# runs on the server, nothing is stored, nobody logs in: it reads
# html/lessons.js, the file the page loads.
#
#   POST /api/mcp   Streamable HTTP, stateless, answers as plain JSON
#
#   claude mcp add --transport http letsruby https://letsruby.com/api/mcp
#
#   GET  /api/mcp/server-card   its MCP Server Card (SEP-2127), which
#        html/.well-known/ai-catalog.json points to: how an agent finds it
#
# Tools: search_lessons, list_lessons, get_lesson, get_exercise, get_hint,
# make_run_link, cheatsheet. A resource template letsruby://lesson/{lang}/{id}
# (a lesson as Markdown) and a prompt, ruby_tutor.
require "mcp"
require "zlib"
require "uri"
require "cgi"
require_relative "course"

module LetsRubyMCP
  VERSION = "1.0.0"
  LANGS = %w[de en ja fr it].freeze
  # a run link's code: the address carries it, so it stays short enough for every browser
  MAX_CODE_BYTES = 16_000
  ENGINES = {
    "picoruby" => "PicoRuby (in a Web Worker)", "jruby" => "JRuby (TeaVM, in a Web Worker)",
    "ironruby" => "IronRuby (.NET in WebAssembly)", "truffleruby" => "TruffleRuby (in Linux, in WebAssembly)"
  }.freeze

  INSTRUCTIONS = <<~TEXT
    Let's Ruby (letsruby.com) is a free, interactive Ruby course in German, English, Japanese, French and Italian:
    %<count>d lessons of text and runnable code cells - Ruby runs in the learner's browser, nothing to install.
    Use this server when someone learns Ruby or asks how something in Ruby works:
    - search_lessons finds the lessons about a topic; link the learner to their url, and explain with their text and code (get_lesson).
    - For practice, get_exercise gives a lesson's task and starter code. Help with get_hint one level at a time;
      ask for the solution (reveal_solution) only when the learner explicitly wants it.
    - Instead of code to copy, give make_run_link: a link that opens the code runnable in the browser.
    - cheatsheet lists the official Ruby documentation for a topic.
    Answer in the learner's language and pass it as lang (de, en, ja, fr, it).
  TEXT

  module_function

  def course = Course.cached(File.expand_path("../html/lessons.js", __dir__))

  # where links point: PUBLIC_ORIGIN (https://letsruby.com on the server)
  def origin
    value = ENV["PUBLIC_ORIGIN"].to_s.chomp("/")
    value.empty? ? "https://letsruby.com" : value
  end

  def lang(value) = LANGS.include?(value.to_s) ? value.to_s : "en"

  def url(lang, id = nil) = "#{origin}/#{course.path(lang, id)}"

  # a lesson by id ("methoden"), permalink word in any language ("methods",
  # "メソッド"), number ("9") or title; nil when nothing fits
  def find(ref)
    ref = ref.to_s.strip
    c = course
    return ref if c.lesson?(ref)
    return c.ids[ref.to_i - 1] if ref.match?(/\A\d+\z/) && ref.to_i.between?(1, c.ids.size)

    word = ref.downcase
    c.langs.each do |l|
      id = c.find(l, word) || c.find(l, decode(word))
      return id if id && c.lesson?(id)
    end
    c.ids.find { |id| c.langs.any? { |l| c.l10n(id, l)&.dig("title").to_s.downcase == word } } ||
      c.ids.find { |id| c.langs.any? { |l| c.l10n(id, l)&.dig("title").to_s.downcase.include?(word) } }
  end

  # %-decoded, or as it is when it is no valid %-encoding ("100%")
  def decode(word)
    URI.decode_uri_component(word)
  rescue ArgumentError
    word
  end

  def find!(ref) = find(ref) || raise(ArgumentError, "No lesson #{ref.to_s.inspect}. Try search_lessons or list_lessons.")

  def title(lang, id) = course.numbered_title(lang, id)

  # lessons.js's HTML as Markdown: headings, paragraphs, lists, code, links
  def markdown(html)
    text = html.to_s.dup
    text.gsub!(%r{<pre[^>]*>\s*<code[^>]*>(.*?)</code>\s*</pre>}m) { "\n```\n#{unescape(Regexp.last_match(1).gsub(/<[^>]+>/, ""))}\n```\n" }
    text.gsub!(%r{<div class=['"]offweb['"](?: data-title=['"]([^'"]*)['"])?[^>]*>}) { "\n\n**#{Regexp.last_match(1) || "On your machine"}:** " }
    text.gsub!(%r{<h2[^>]*>(.*?)</h2>}m) { "\n\n## #{Regexp.last_match(1)}\n\n" }
    text.gsub!(%r{<h3[^>]*>(.*?)</h3>}m) { "\n\n### #{Regexp.last_match(1)}\n\n" }
    text.gsub!(%r{<code[^>]*>(.*?)</code>}m) { "`#{Regexp.last_match(1).gsub(/<[^>]+>/, "")}`" }
    text.gsub!(%r{<(strong|b)>(.*?)</\1>}m) { "**#{Regexp.last_match(2)}**" }
    text.gsub!(%r{<(em|i)>(.*?)</\1>}m) { "*#{Regexp.last_match(2)}*" }
    text.gsub!(%r{<a [^>]*href=['"]([^'"]+)['"][^>]*>(.*?)</a>}m) do
      href = Regexp.last_match(1)
      label = Regexp.last_match(2)
      href.start_with?("http") ? "[#{label}](#{href})" : label
    end
    text.gsub!(%r{<li[^>]*>}, "\n- ")
    text.gsub!(%r{</p>|</div>|</ul>|</ol>}, "\n\n")
    text.gsub!(%r{<br\s*/?>}, "\n")
    text.gsub!(/<[^>]+>/, "")
    unescape(text).gsub(/[ \t]+\n/, "\n").gsub(/\n{3,}/, "\n\n").strip
  end

  def unescape(text) = CGI.unescapeHTML(text.to_s.gsub("&nbsp;", " "))

  # the exercise cells of a lesson: the main one first, then the bonus ones
  def exercises(lang, id) = course.cells(lang, id).select { |cell| cell["t"] == "x" }

  def where_it_runs(id)
    lesson = course.lesson(id)
    engine = ENGINES[lesson["engine"]]
    return "Its cells run on #{engine} in the page, not on CRuby." if engine
    return "A Raspberry Pi Pico lesson: its cells run on PicoRuby with a simulated board in the page." if lesson["pico"]

    "Its cells run on CRuby (ruby.wasm) in the page."
  end

  def lesson_markdown(lang, id)
    c = course
    out = +"# #{title(lang, id)}\n\n#{url(lang, id)}\n"
    section = c.section(lang, id)
    out << "Part: #{section}\n" if section
    out << "#{where_it_runs(id)} All code cells of a lesson share one binding.\n\n"
    exercise_no = 0
    c.cells(lang, id).each do |cell|
      case cell["t"]
      when "h" then out << markdown(cell["html"]) << "\n\n"
      when "c" then out << "```ruby\n#{cell["code"].to_s.chomp}\n```\n\n"
      when "x"
        exercise_no += 1
        out << "Exercise #{exercise_no}#{" (bonus)" if cell["bonus"]}, starter code (solve it with get_exercise / get_hint):\n" \
               "```ruby\n#{cell["code"].to_s.chomp}\n```\n\n"
      end
    end
    out.strip + "\n"
  end

  # "deflate-raw" and base64url, as html/embed.js and tools/make_embed_url.rb
  def run_link(code, lang: nil, gems: nil, engine: nil)
    z = Zlib::Deflate.new(Zlib::BEST_COMPRESSION, -Zlib::MAX_WBITS)
    packed = z.deflate(code, Zlib::FINISH)
    z.close
    fragment = [["code", [packed].pack("m0").tr("+/", "-_").delete("=")]]   # base64url, no padding
    fragment << ["engine", engine] if engine
    fragment << ["gems", gems] if gems
    fragment << ["lang", lang] if lang
    "#{origin}/embed.html##{URI.encode_www_form(fragment)}"
  end

  def text(value) = MCP::Tool::Response.new([{ type: "text", text: value }])

  def error(message) = MCP::Tool::Response.new([{ type: "text", text: message }], error: true)

  READ_ONLY = { read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false }.freeze
  LANG_PROPERTY = { type: "string", enum: LANGS, description: "The learner's language: de, en, ja, fr or it (default en)" }.freeze
  LESSON_PROPERTY = { type: "string", description: "The lesson: its id (\"methoden\"), permalink word (\"methods\"), number or title" }.freeze

  class SearchLessons < MCP::Tool
    tool_name "search_lessons"
    title "Search the Ruby course"
    description "Finds the lessons of the Let's Ruby course about a Ruby topic (e.g. \"blocks\", \"hash\", " \
                "\"string methods\", \"classes\", \"testing\"). Returns their titles, links and a summary."
    input_schema(properties: { query: { type: "string", description: "What the learner wants to learn" },
                               lang: LANG_PROPERTY, limit: { type: "integer", minimum: 1, maximum: 20 } },
                 required: ["query"])
    annotations(**READ_ONLY)

    def self.call(query:, lang: "en", limit: 6, server_context: nil)
      l = LetsRubyMCP.lang(lang)
      c = LetsRubyMCP.course
      words = query.to_s.downcase.scan(/[[:alnum:]_?!.]+/).reject { |w| w.size < 2 }
      return LetsRubyMCP.error("Give a topic to search for.") if words.empty?

      scored = c.ids.filter_map do |id|
        score = 0
        [l, "en"].uniq.each do |sl|
          loc = c.l10n(id, sl) || {}
          head = "#{id} #{c.slug(sl, id)} #{loc["title"]}".downcase
          body = loc.fetch("cells", []).map { |cell| cell["html"] || cell["code"] }.join(" ").downcase
          words.each do |w|
            score += 8 if head.include?(w)
            score += [body.scan(w).size, 6].min
          end
        end
        [id, score] if score.positive?
      end
      top = scored.sort_by { |id, score| [-score, c.ids.index(id)] }.first(limit.to_i.clamp(1, 20))
      return LetsRubyMCP.text("No lesson found for #{query.inspect}. list_lessons shows them all.") if top.empty?

      LetsRubyMCP.text(top.map do |id, _|
        "- #{LetsRubyMCP.title(l, id)} (id `#{id}`)\n  #{LetsRubyMCP.url(l, id)}\n  #{c.description(l, id, 220)}"
      end.join("\n"))
    end
  end

  class ListLessons < MCP::Tool
    tool_name "list_lessons"
    title "The course's table of contents"
    description "Every lesson of the Let's Ruby course in order, grouped by part (basics, side trips, " \
                "advanced, expert ...), with ids and links."
    input_schema(properties: { lang: LANG_PROPERTY })
    annotations(**READ_ONLY)

    def self.call(lang: "en", server_context: nil)
      l = LetsRubyMCP.lang(lang)
      c = LetsRubyMCP.course
      lines = ["Let's Ruby: #{c.ids.size} lessons - #{LetsRubyMCP.url(l)}"]
      part = nil
      c.ids.each do |id|
        section = c.section(l, id)
        lines << "\n## #{section}" if section && section != part
        part = section
        lines << "- #{LetsRubyMCP.title(l, id)} (`#{id}`) #{LetsRubyMCP.url(l, id)}"
      end
      LetsRubyMCP.text(lines.join("\n"))
    end
  end

  class GetLesson < MCP::Tool
    tool_name "get_lesson"
    title "Read a lesson"
    description "A lesson of the Let's Ruby course as Markdown: its explanations and code examples, in order, " \
                "with its link. Exercises show only their starter code."
    input_schema(properties: { lesson: LESSON_PROPERTY, lang: LANG_PROPERTY }, required: ["lesson"])
    annotations(**READ_ONLY)

    def self.call(lesson:, lang: "en", server_context: nil)
      LetsRubyMCP.text(LetsRubyMCP.lesson_markdown(LetsRubyMCP.lang(lang), LetsRubyMCP.find!(lesson)))
    rescue ArgumentError => e
      LetsRubyMCP.error(e.message)
    end
  end

  class GetExercise < MCP::Tool
    tool_name "get_exercise"
    title "A lesson's exercise"
    description "The exercise of a lesson: the task, the starter code, and how many hints there are. " \
                "Lessons may have bonus exercises (number 2, 3 ...). The solution is not included - see get_hint."
    input_schema(properties: { lesson: LESSON_PROPERTY, lang: LANG_PROPERTY,
                               exercise: { type: "integer", minimum: 1, description: "1 = the main exercise (default)" } },
                 required: ["lesson"])
    annotations(**READ_ONLY)

    def self.call(lesson:, lang: "en", exercise: 1, server_context: nil)
      l = LetsRubyMCP.lang(lang)
      id = LetsRubyMCP.find!(lesson)
      cells = LetsRubyMCP.course.cells(l, id)
      xs = cells.each_index.select { |i| cells[i]["t"] == "x" }
      return LetsRubyMCP.error("#{LetsRubyMCP.title(l, id)} has no exercise.") if xs.empty?
      return LetsRubyMCP.error("#{LetsRubyMCP.title(l, id)} has #{xs.size} exercise(s).") unless exercise.to_i.between?(1, xs.size)

      at = xs[exercise.to_i - 1]
      cell = cells[at]
      # the task is the text cell right above (its <div class='task'>)
      task_html = cells[0...at].reverse.find { |c| c["t"] == "h" }&.dig("html").to_s
      task = task_html[%r{<div class=['"]task['"]>.*}m] || task_html
      levels = Array(cell["hints"]).size + (cell["hint"] ? 1 : 0)
      LetsRubyMCP.text(<<~MD)
        # #{LetsRubyMCP.title(l, id)} - exercise #{exercise}#{" (bonus)" if cell["bonus"]}
        #{LetsRubyMCP.url(l, id)}

        #{LetsRubyMCP.markdown(task)}

        Starter code:
        ```ruby
        #{cell["code"].to_s.chomp}
        ```

        #{LetsRubyMCP.where_it_runs(id)} The cells above the exercise run first, so it may use what they define.
        Hints: #{levels} level(s) (get_hint, level 1 first)#{"; a solution exists (get_hint with reveal_solution, only if the learner asks)" if cell["solution"]}.
        The learner checks their answer on the lesson's page: #{LetsRubyMCP.url(l, id)}
      MD
    rescue ArgumentError => e
      LetsRubyMCP.error(e.message)
    end
  end

  class GetHint < MCP::Tool
    tool_name "get_hint"
    title "A hint for an exercise"
    description "The course's hints for an exercise, one level at a time: level 1 is a gentle nudge, the " \
                "last level nearly the answer. Give the learner one level, let them try, then the next. " \
                "reveal_solution returns the model solution - use it only when the learner explicitly asks for the solution."
    input_schema(properties: { lesson: LESSON_PROPERTY, lang: LANG_PROPERTY,
                               level: { type: "integer", minimum: 1, description: "1 = the first, gentlest hint" },
                               exercise: { type: "integer", minimum: 1, description: "1 = the main exercise (default)" },
                               reveal_solution: { type: "boolean", description: "The model solution instead of a hint" } },
                 required: ["lesson"])
    annotations(**READ_ONLY)

    def self.call(lesson:, lang: "en", level: 1, exercise: 1, reveal_solution: false, server_context: nil)
      l = LetsRubyMCP.lang(lang)
      id = LetsRubyMCP.find!(lesson)
      cell = LetsRubyMCP.exercises(l, id)[exercise.to_i - 1]
      return LetsRubyMCP.error("#{LetsRubyMCP.title(l, id)} has no exercise #{exercise}.") unless cell

      if reveal_solution
        return LetsRubyMCP.error("This exercise has no model solution.") unless cell["solution"]

        return LetsRubyMCP.text("Model solution for #{LetsRubyMCP.title(l, id)}, exercise #{exercise} " \
                                "(other solutions can be right too; the page checks them):\n```ruby\n#{cell["solution"].to_s.chomp}\n```\n" \
                                "Run it: #{LetsRubyMCP.url(l, id)}")
      end
      ladder = Array(cell["hints"]) + [cell["hint"]].compact
      return LetsRubyMCP.error("This exercise has no hints.") if ladder.empty?

      n = level.to_i.clamp(1, ladder.size)
      more = n < ladder.size ? "Next: level #{n + 1}." : "That was the last hint; the model solution is there if the learner asks for it (reveal_solution)."
      LetsRubyMCP.text("Hint #{n} of #{ladder.size}: #{LetsRubyMCP.markdown(ladder[n - 1])}\n\n#{more}")
    rescue ArgumentError => e
      LetsRubyMCP.error(e.message)
    end
  end

  class MakeRunLink < MCP::Tool
    tool_name "make_run_link"
    title "A link that runs Ruby code"
    description "Turns Ruby code into a link that opens it as a runnable, editable cell on letsruby.com: the code " \
                "runs in the learner's browser (CRuby 4.0 as WebAssembly; pure-Ruby gems can be installed). " \
                "Give this link instead of code to copy and paste. Nothing is stored: the code travels in the link."
    input_schema(properties: { code: { type: "string", description: "The Ruby code" }, lang: LANG_PROPERTY,
                               gems: { type: "string", description: "Comma-separated pure-Ruby gems to install first, e.g. \"chunky_png\"" } },
                 required: ["code"])
    annotations(**READ_ONLY)

    def self.call(code:, lang: nil, gems: nil, server_context: nil)
      source = code.to_s.encode("UTF-8").gsub("\r\n", "\n").chomp
      return LetsRubyMCP.error("No code.") if source.strip.empty?
      return LetsRubyMCP.error("Too long for a link (#{source.bytesize} bytes, at most #{MAX_CODE_BYTES}).") if source.bytesize > MAX_CODE_BYTES

      gems = gems.to_s.split(/[,\s]+/).grep(/\A[A-Za-z0-9_.-]+\z/).join(",")
      link = LetsRubyMCP.run_link(source, lang: lang && LetsRubyMCP.lang(lang), gems: gems.empty? ? nil : gems)
      LetsRubyMCP.text("#{link}\n\nMarkdown: [▶ Run it in Let's Ruby](#{link})")
    rescue EncodingError
      LetsRubyMCP.error("The code is not valid UTF-8.")
    end
  end

  class Cheatsheet < MCP::Tool
    tool_name "cheatsheet"
    title "Ruby documentation links"
    description "The course's cheat sheet: for a topic (e.g. \"strings\", \"arrays\", \"hashes\", \"classes\"), " \
                "links into the official Ruby documentation and the lessons that teach it. Without a topic: the topics."
    input_schema(properties: { topic: { type: "string" }, lang: LANG_PROPERTY })
    annotations(**READ_ONLY)

    def self.call(topic: nil, lang: "en", server_context: nil)
      l = LetsRubyMCP.lang(lang)
      c = LetsRubyMCP.course
      name = ->(sec) { sec.dig("title", l) || sec.dig("title", "en") || sec["id"] }
      if topic.to_s.strip.empty?
        return LetsRubyMCP.text("Topics: " + c.cheatsheet.map { |sec| "#{name.(sec)} (`#{sec["id"]}`)" }.join(", "))
      end

      t = topic.to_s.downcase.strip
      sec = c.cheatsheet.find { |s| s["id"] == t } ||
            c.cheatsheet.find { |s| s["title"].to_h.values.any? { |v| v.to_s.downcase == t } } ||
            c.cheatsheet.find { |s| s["id"].include?(t) || s["title"].to_h.values.any? { |v| v.to_s.downcase.include?(t) } }
      return LetsRubyMCP.error("No topic #{topic.inspect}. Topics: #{c.cheatsheet.map { |s| s["id"] }.join(", ")}") unless sec

      docs = Array(sec["docs"]).map do |d|
        link = l == "ja" && d["urlJa"] ? d["urlJa"] : d["url"]
        "- [#{d[l] || d["en"]}](#{link})"
      end
      lessons = Array(sec["lessons"]).select { |id| c.lesson?(id) }.map { |id| "- #{LetsRubyMCP.title(l, id)}: #{LetsRubyMCP.url(l, id)}" }
      LetsRubyMCP.text("# #{name.(sec)}\n\nDocumentation:\n#{docs.join("\n")}\n\nLessons:\n#{lessons.join("\n")}")
    end
  end

  TOOLS = [SearchLessons, ListLessons, GetLesson, GetExercise, GetHint, MakeRunLink, Cheatsheet].freeze

  TUTOR = MCP::Prompt.define(
    name: "ruby_tutor",
    title: "Learn a Ruby topic with Let's Ruby",
    description: "Teach a Ruby topic with the Let's Ruby course: find the lesson, explain, practise, hints step by step",
    arguments: [
      MCP::Prompt::Argument.new(name: "topic", description: "What to learn, e.g. \"blocks\" or \"hashes\"", required: true),
      MCP::Prompt::Argument.new(name: "lang", description: "de, en, ja, fr or it", required: false)
    ]
  ) do |args, server_context:|
    l = LetsRubyMCP.lang(args[:lang] || args["lang"])
    topic = args[:topic] || args["topic"]
    MCP::Prompt::Result.new(
      description: "Ruby tutor: #{topic}",
      messages: [MCP::Prompt::Message.new(role: "user", content: MCP::Content::Text.new(<<~TEXT))]
        I want to learn this in Ruby: #{topic}
        Be my tutor, in my language (#{l}), with the Let's Ruby course:
        1. Find the lesson(s) with search_lessons, read the best one with get_lesson and link it.
        2. Explain the idea briefly with the lesson's own examples; give code as make_run_link links so I can run it.
        3. Then give me the lesson's exercise (get_exercise). When I am stuck, give me one hint at a time (get_hint,
           level 1 first). Show the solution only if I ask for it.
      TEXT
    )
  end

  def server
    @server ||= begin
      s = MCP::Server.new(
        name: "letsruby",
        title: "Let's Ruby",
        version: VERSION,
        website_url: origin,
        instructions: format(INSTRUCTIONS, count: course.ids.size),
        tools: TOOLS,
        prompts: [TUTOR],
        resource_templates: [MCP::ResourceTemplate.new(
          uri_template: "letsruby://lesson/{lang}/{id}", name: "lesson", title: "A lesson of Let's Ruby",
          description: "A lesson as Markdown: lang is de, en, ja, fr or it, id the lesson's id (list_lessons)",
          mime_type: "text/markdown"
        )]
      )
      s.resources_read_handler do |params|
        uri = params[:uri].to_s
        m = uri.match(%r{\Aletsruby://lesson/([a-z]{2})/([^/]+)\z})
        id = m && LetsRubyMCP.find(LetsRubyMCP.decode(m[2]))
        raise MCP::Server::ResourceNotFoundError.new(uri, params) unless id

        [{ uri: uri, mimeType: "text/markdown", text: LetsRubyMCP.lesson_markdown(LetsRubyMCP.lang(m[1]), id) }]
      end
      s
    end
  end

  SERVER_CARD_SCHEMA = "https://static.modelcontextprotocol.io/schemas/v1/server-card.schema.json"
  SERVER_CARD_TYPE = "application/mcp-server-card+json"

  # The MCP Server Card (SEP-2127, the experimental-ext-server-card schema):
  # what a client learns before it connects - name, where, which transport.
  # The domain's AI Catalog (html/.well-known/ai-catalog.json) links it.
  def server_card
    {
      "$schema" => SERVER_CARD_SCHEMA,
      "name" => "com.letsruby/course",
      "version" => VERSION,
      "title" => "Let's Ruby",
      "description" => "Teach Ruby with the Let's Ruby course: lessons, exercises, hints, runnable code links",
      "websiteUrl" => origin,
      "repository" => { "url" => "https://github.com/Largo/chunkybacon", "source" => "github", "subfolder" => "server" },
      "icons" => [{ "src" => "#{origin}/assets/brand/letsruby-mark.svg", "mimeType" => "image/svg+xml" }],
      "remotes" => [{
        "type" => "streamable-http",
        "url" => "#{origin}/api/mcp",
        "supportedProtocolVersions" => MCP::Configuration::SUPPORTED_STABLE_PROTOCOL_VERSIONS
      }]
    }
  end

  # The Rack app for /api/mcp. Stateless and plain JSON: one POST, one
  # answer, nothing kept between requests (Puma's threads share it). Host
  # names it answers for: MCP_ALLOWED_HOSTS, else PUBLIC_ORIGIN's and
  # localhost - DNS-rebinding protection; any Origin may call it (nothing
  # here depends on a cookie or the caller).
  def app
    @app ||= begin
      hosts = ENV["MCP_ALLOWED_HOSTS"].to_s.split(",").map(&:strip).reject(&:empty?)
      hosts = [URI(origin).host, "letsruby.com"].uniq if hosts.empty?
      MCP::Server::Transports::StreamableHTTPTransport.new(
        server, stateless: true, enable_json_response: true,
        allowed_hosts: hosts, allowed_origins: :any, max_request_bytes: 64 * 1024
      )
    end
  end
end
