# The MCP endpoint (server/mcp.rb, docs/HANDOVER.md §7b) under
# Rack::MockRequest, as an MCP client speaks to it: initialize, the lists,
# every tool, the resource and the prompt, and what it refuses.
#   cd server && bundle exec ruby ../test/mcp_test.rb
require "minitest/autorun"
require "json"
require "zlib"
require "rack"
require_relative "../server/app"

class MCPTest < Minitest::Test
  APP = ChunkyServer.freeze.app
  COURSE = Course.load(File.expand_path("../html/lessons.js", __dir__))

  def rpc(method, params = nil, host: "letsruby.com", origin: nil)
    body = { jsonrpc: "2.0", id: 1, method: method }
    body[:params] = params if params
    env = { "HTTP_HOST" => host, "CONTENT_TYPE" => "application/json", "HTTP_ACCEPT" => "application/json, text/event-stream",
            "HTTP_MCP_PROTOCOL_VERSION" => "2025-06-18", input: JSON.generate(body) }
    env["HTTP_ORIGIN"] = origin if origin
    Rack::MockRequest.new(APP).post("/api/mcp", env)
  end

  def result(method, params = nil) = JSON.parse(rpc(method, params).body).fetch("result")

  def tool(name, **args)
    res = result("tools/call", { name: name, arguments: args })
    [res["content"].map { |c| c["text"] }.join, res["isError"]]
  end

  def test_initialize_names_the_server_and_says_how_to_use_it
    res = rpc("initialize", { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "test", version: "1" } })
    assert_equal 200, res.status
    assert_equal "application/json", res.headers["content-type"]
    assert_nil res.headers["mcp-session-id"], "stateless: no session"
    info = JSON.parse(res.body)["result"]
    assert_equal "letsruby", info.dig("serverInfo", "name")
    assert_includes info["instructions"], "#{COURSE.ids.size} lessons"
    assert_includes info["instructions"], "reveal_solution"
  end

  def test_the_tools_are_listed_read_only
    tools = result("tools/list")["tools"]
    assert_equal %w[search_lessons list_lessons get_lesson get_exercise get_hint make_run_link cheatsheet], tools.map { |t| t["name"] }
    tools.each { |t| assert t.dig("annotations", "readOnlyHint"), t["name"] }
  end

  def test_search_finds_the_lesson_about_a_topic_in_the_language_asked
    text, error = tool("search_lessons", query: "hash", lang: "de", limit: 3)
    refute error
    assert_match(/\A- \d+\. Hashes \(id `hashes`\)\n  https:\/\/letsruby.com\/de\/hashes/, text)
    text, = tool("search_lessons", query: "yield", lang: "en")
    assert_includes text.lines.first, "`bloecke`"
    _, error = tool("search_lessons", query: "?")
    assert error
  end

  def test_list_lessons_is_the_whole_course_by_part
    text, = tool("list_lessons", lang: "en")
    assert_equal COURSE.ids.size, text.scan(/^- \d+\./).size
    assert_includes text, "## Basics"
    assert_includes text, "- 1. Hello, World! (`hallo`) https://letsruby.com/en/hello-world"
  end

  def test_get_lesson_by_id_word_or_number_as_markdown
    by_word, = tool("get_lesson", lesson: "methods", lang: "en")
    by_id, = tool("get_lesson", lesson: "methoden", lang: "en")
    by_number, = tool("get_lesson", lesson: (COURSE.ids.index("methoden") + 1).to_s, lang: "en")
    assert_equal by_id, by_word
    assert_equal by_id, by_number
    assert_includes by_id, "https://letsruby.com/en/methods"
    assert_includes by_id, "```ruby\n"
    refute_match(/<(p|code|strong|div)\b/, by_id, "no HTML left")
    refute_includes by_id, "number * number", "an exercise's solution is not in the lesson"
    text, = tool("get_lesson", lesson: "truffleruby", lang: "de")
    assert_includes text, "TruffleRuby (in Linux, in WebAssembly)"
    _, error = tool("get_lesson", lesson: "no-such-lesson")
    assert error
  end

  def test_an_exercise_comes_without_its_solution_and_hints_one_at_a_time
    text, = tool("get_exercise", lesson: "methoden", lang: "en")
    assert_includes text, "**Task:**"
    assert_includes text, "# def square(number)"
    refute_includes text, "number * number"
    first, = tool("get_hint", lesson: "methoden", lang: "en", level: 1)
    assert_match(/\AHint 1 of \d+:/, first)
    refute_includes first, "number * number"
    last, = tool("get_hint", lesson: "methoden", lang: "en", level: 99)
    assert_includes last, "That was the last hint"
    solution, = tool("get_hint", lesson: "methoden", lang: "en", reveal_solution: true)
    assert_includes solution, "number * number"
    _, error = tool("get_exercise", lesson: "hallo", exercise: 9)
    assert error
  end

  def test_a_run_link_carries_the_code_as_embed_js_reads_it
    code = "puts \"Grüezi 🦊\" * 2\n[1, 2, 3].sum"
    text, = tool("make_run_link", code: code, lang: "de", gems: "chunky_png, ; rm -rf")
    url = text.lines.first.strip
    assert url.start_with?("https://letsruby.com/embed.html#code=")
    fragment = URI.decode_www_form(url.split("#", 2).last).to_h
    packed = fragment["code"].tr("-_", "+/")
    packed += "=" * ((4 - packed.size % 4) % 4)
    assert_equal code, Zlib::Inflate.new(-Zlib::MAX_WBITS).inflate(packed.unpack1("m0")).force_encoding("UTF-8")
    assert_equal "de", fragment["lang"]
    assert_equal "chunky_png,rm,-rf", fragment["gems"], "only gem-name characters pass"
    _, error = tool("make_run_link", code: "x" * (LetsRubyMCP::MAX_CODE_BYTES + 1))
    assert error
  end

  def test_the_cheatsheet_links_the_documentation
    topics, = tool("cheatsheet", lang: "en")
    assert_includes topics, "`strings`"
    text, = tool("cheatsheet", topic: "strings", lang: "ja")
    assert_includes text, "https://docs.ruby-lang.org/ja/"
    assert_includes text, "https://letsruby.com/ja/"
  end

  def test_a_lesson_as_a_resource_and_the_tutor_prompt
    templates = result("resources/templates/list")["resourceTemplates"]
    assert_equal ["letsruby://lesson/{lang}/{id}"], templates.map { |t| t["uriTemplate"] }
    contents = result("resources/read", { uri: "letsruby://lesson/fr/hashes" })["contents"]
    assert_equal "text/markdown", contents.first["mimeType"]
    assert_includes contents.first["text"], "https://letsruby.com/fr/"
    res = JSON.parse(rpc("resources/read", { uri: "letsruby://lesson/en/nope" }).body)
    assert_equal(-32_602, res.dig("error", "code"))
    res = JSON.parse(rpc("resources/read", { uri: "letsruby://lesson/en/%zz" }).body)
    assert_equal(-32_602, res.dig("error", "code"), "a stray % is not found, not an internal error")
    text, error = tool("get_lesson", lesson: "100%")
    assert error
    assert_includes text, "No lesson"
    prompt = result("prompts/get", { name: "ruby_tutor", arguments: { topic: "blocks", lang: "ja" } })
    assert_includes prompt["messages"].first.dig("content", "text"), "blocks"
  end

  # discovery (MCP SEP-2127): the domain's AI Catalog points at the Server Card
  def test_the_ai_catalog_points_at_the_server_card
    catalog = JSON.parse(File.read(File.expand_path("../html/.well-known/ai-catalog.json", __dir__)))
    entry = catalog["entries"].find { |e| e["type"] == "application/mcp-server-card+json" }
    assert_equal "https://letsruby.com/api/mcp/server-card", entry["url"]
    res = Rack::MockRequest.new(APP).get("/api/mcp/server-card", "HTTP_ACCEPT" => "application/mcp-server-card+json")
    assert_equal 200, res.status
    assert_equal "application/mcp-server-card+json", res.headers["content-type"]
    assert_equal "*", res.headers["access-control-allow-origin"]
    assert_equal "public, max-age=3600", res.headers["cache-control"]
    card = JSON.parse(res.body)
    assert_equal "https://static.modelcontextprotocol.io/schemas/v1/server-card.schema.json", card["$schema"]
    assert_match %r{\A[a-zA-Z0-9.-]+/[a-zA-Z0-9._-]+\z}, card["name"]
    assert_operator card["description"].size, :<=, 100
    assert_equal [{ "type" => "streamable-http", "url" => "https://letsruby.com/api/mcp" }],
                 card["remotes"].map { |r| r.slice("type", "url") }
    again = Rack::MockRequest.new(APP).get("/api/mcp/server-card", "HTTP_IF_NONE_MATCH" => res.headers["etag"])
    assert_equal 304, again.status
  end

  def test_other_host_names_are_refused
    assert_equal 403, rpc("tools/list", host: "evil.example").status
    assert_equal 200, rpc("tools/list", origin: "https://claude.ai").status, "any Origin may call it"
  end
end
