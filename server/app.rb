# frozen_string_literal: true

# The optional server: the course without it is a static site (nginx serves
# html/, lessons live at /#methoden). Run this instead and a lesson has a
# permalink - /de/methoden - with its own title and link preview, and there
# is room for backend code under /api.
#
#   cd server && bundle install && bundle exec puma -p 8012
#
# What it serves:
#   /                                     welcome.html, the landing page
#   /learn, /de, /de/methoden, /en/methods,   index.html, told about permalinks
#   /ja/メソッド, /en/workshop
#                                         (<base>, <meta name="chunky-permalinks">)
#                                         and titled for the lesson
#   /sitemap.xml                          every page above, for search engines
#   /api/lessons                          the lessons and their titles, JSON
#   /api/mcp                              the course as an MCP server (mcp.rb)
#   /rubygems/..., /proxy/ruby-lang/...   the same bridges as nginx/default.conf
#   everything else under html/           as it is (.gz copies where they exist)
require "roda"
require "net/http"
require "rack/utils"
require "digest"
require_relative "course"
require_relative "mcp"

class ChunkyServer < Roda
  HTML = File.expand_path("../html", __dir__)
  INDEX = File.join(HTML, "index.html")
  WELCOME = File.join(HTML, "welcome.html")
  LESSONS = File.join(HTML, "lessons.js")
  # the code revalidates on every load, as with nginx; a 304 is cheap
  STATIC_HEADERS = { "Cache-Control" => "no-cache" }.freeze
  BRIDGE_HEADERS = %w[content-type last-modified etag].freeze
  # nginx/default.conf's $chunky_bridge_ok: "<Referer>|<host asked>" - the
  # bridges serve only pages on the host they were asked on
  BRIDGE_REFERER = %r{^https?://([^/:|]+)(:[0-9]+)?/[^|]*\|\1$}i

  plugin :public, root: HTML, gzip: true, headers: STATIC_HEADERS
  plugin :head
  plugin :json
  plugin :not_found do
    "<!DOCTYPE html><meta charset=\"UTF-8\"><title>404 – Let's Ruby</title>" \
      "<p>Diese Seite gibt es nicht. · This page does not exist. · このページはありません。</p>" \
      "<p><a href=\"#{h(base_path)}\">Let's Ruby</a></p>"
  end

  def self.course = Course.cached(LESSONS)

  route do |r|
    # a path that does not unescape to UTF-8 (/en/%ff) is no page here;
    # r.public would raise on it before any route could say 404
    unless Rack::Utils.unescape_path(r.path_info).force_encoding(Encoding::UTF_8).valid_encoding?
      response.status = 404
      r.halt
    end
    r.public
    course = self.class.course

    # / is the landing page (it sends an old /#methoden link on to /learn);
    # the course is /learn, /de, /de/methoden
    r.root do
      response["cache-control"] = "no-cache"
      welcome
    end
    r.is("learn") { page }
    r.get "sitemap.xml" do
      response["content-type"] = "application/xml"
      course.sitemap(origin)
    end

    r.on "api" do
      r.get("lessons") { course.index }
      # the Model Context Protocol endpoint (POST, and GET/DELETE answered as the spec wants)
      r.is("mcp") { r.run LetsRubyMCP.app }
      # its Server Card (SEP-2127): public, cacheable, for any page to read
      r.get("mcp", "server-card") do
        card = JSON.generate(LetsRubyMCP.server_card)
        response["content-type"] = LetsRubyMCP::SERVER_CARD_TYPE
        response["access-control-allow-origin"] = "*"
        response["access-control-allow-methods"] = "GET"
        response["access-control-allow-headers"] = "Content-Type, If-None-Match"
        response["access-control-expose-headers"] = "ETag"
        response["cache-control"] = "public, max-age=3600"
        etag = %("#{Digest::SHA256.hexdigest(card)[0, 16]}")
        response["etag"] = etag
        if request.get_header("HTTP_IF_NONE_MATCH") == etag
          response.status = 304
          ""
        else
          card
        end
      end
    end

    # nginx/default.conf's bridges: hardcoded hosts, GET and HEAD only, on
    # rubygems.org only the two kinds of path the gem installer asks for,
    # and only for the course's own pages (bridge)
    r.on "rubygems" do
      r.get("api", "v1", "gems", String) { |name| bridge("rubygems.org", "/api/v1/gems/#{name}") }
      r.get("gems", String) { |file| bridge("rubygems.org", "/gems/#{file}") }
      response.status = 403
      "403 Forbidden"
    end
    r.get("proxy", "ruby-lang", /(.*)/) { |rest| bridge("www.ruby-lang.org", "/#{rest}") }

    r.on String do |lang|
      next unless course.lang?(lang)

      r.is { page(lang) }
      # /en/variables: a lesson by its word in the language. A lesson's id
      # (/en/variablen, the addresses before the words) moves there for good.
      r.is(String) do |segment|
        named = Rack::Utils.unescape_path(segment).force_encoding(Encoding::UTF_8)
        next unless named.valid_encoding?

        id = course.find(lang, named)
        next page(lang, id) if id

        r.redirect("#{base_path}#{course.path(lang, named)}", 301) if course.page?(named)
      end
    end
  end

  private

  def h(text) = Rack::Utils.escape_html(text.to_s)

  # the address canonical links name: PUBLIC_ORIGIN (https://letsruby.com on
  # the server, so a page reached under an old host name points search
  # engines at the new one), else the host the request came to
  def origin
    public_origin = ENV["PUBLIC_ORIGIN"].to_s.chomp("/")
    public_origin.empty? ? request.base_url : public_origin
  end

  # where the course lives - "/" unless it is mounted under a path
  def base_path = "#{request.script_name}/"

  # welcome.html with its links into the course as permalinks - /de/hallo,
  # not learn#hallo, which a search engine takes for /learn - in German, the
  # page's language until pages.js picks the reader's; it keeps the original
  # (data-href) and, told about permalinks, links in the reader's language
  def welcome
    html = File.read(WELCOME, encoding: "UTF-8")
    course = self.class.course
    linked = []
    html = html.gsub(/href="learn(?:#([^"]*))?"/) do
      id = Regexp.last_match(1)
      linked << id if id
      %(href="#{h base_path}#{course.path("de", id)}" data-href="learn#{"##{id}" if id}")
    end
    # the lesson finder (welcome.js draws it again, in the reader's
    # language): every lesson a link, so a search engine finds them all
    html = html.sub(%r{(<div id="finderList">).*?(</div>)}m) { "#{$1}#{finder_html}#{$2}" }
    # each linked lesson's path in every language, for pages.js
    paths = course.langs.to_h { |lang| [lang, linked.uniq.to_h { |id| [id, course.path(lang, id)] }] }
    html.sub('<meta charset="utf-8">') do |charset|
      %(#{charset}\n  <meta name="chunky-permalinks" content="#{h base_path}">) +
        %(\n  <script type="application/json" id="chunky-paths">#{JSON.generate(paths)}</script>)
    end
  end

  # The parts of the course and their lessons, in German, in the markup of
  # welcome.js (groupsHtml) - folded, as it draws them. A link keeps its
  # "learn#id" as data-href: pages.js makes the reader's language of it.
  def finder_html
    course = self.class.course
    course.ids.slice_when { |_, id| course.lesson(id)["section"] }.map do |ids|
      items = ids.map do |id|
        %(<li><a href="#{h base_path}#{course.path("de", id)}" data-href="learn##{h id}">) +
          %(<span class="num">#{course.number(id)}</span><span class="name">#{h course.l10n(id, "de")["title"]}</span></a></li>)
      end
      %(<details class="finder-group" data-group="#{h ids.first}"><summary>) +
        %(<span class="finder-name">#{h course.section("de", ids.first)}</span>) +
        %(<span class="finder-count">#{ids.size}</span></summary>) +
        %(<ol class="finder-lessons">#{items.join}</ol></details>)
    end.join
  end

  # index.html, told that it has permalinks and, for a lesson, titled and
  # described for it (search engines and link previews read this). The
  # index and the lesson's text and code come along as plain HTML, so a
  # search engine reads the lesson without running the course; the shell
  # draws both again when it starts.
  def page(lang = nil, id = nil)
    # cross-origin isolated on demand, as nginx does (nginx/default.conf):
    # ?coi=1, or the TruffleRuby lesson itself - shared memory for its
    # several CPUs (HANDOVER §6z); every other page gets no such header
    # (read from the query string itself: a malformed ?x=%zz elsewhere in
    # it must not turn the page into an error)
    if request.query_string.match?(/(?:\A|&)coi=1(?:&|\z)/) || id == "truffleruby"
      response["cross-origin-opener-policy"] = "same-origin"
      response["cross-origin-embedder-policy"] = "credentialless"
    end
    course = self.class.course
    base = base_path
    html = File.read(INDEX, encoding: "UTF-8")
    added = [%(<base href="#{h base}">), %(<meta name="chunky-permalinks" content="#{h base}">)]
    if lang
      html = html.sub(/<html lang="[^"]*">/) { %(<html lang="#{lang}">) }
      title = course.title(lang, id)
      description = course.description(lang, id)
      html = html.sub(%r{<title>.*?</title>}m) { "<title>#{h title}</title>" }
      html = meta(html, "name", "description", description)
      html = meta(html, "property", "og:title", title)
      html = meta(html, "property", "og:description", description)
      url = ->(language) { "#{origin}#{base}#{course.path(language, id)}" }
      added << %(<link rel="canonical" href="#{h url.(lang)}">)
      added << %(<meta property="og:url" content="#{h url.(lang)}">)
      course.langs.each { |language| added << %(<link rel="alternate" hreflang="#{language}" href="#{h url.(language)}">) }
      html = html.sub('<nav id="lessonNav"></nav>') { %(<nav id="lessonNav">#{nav_html(lang)}</nav>) }
      if course.lesson?(id)
        html = html.sub('<article id="lessonBody"></article>') { %(<article id="lessonBody">#{lesson_html(lang, id)}</article>) }
      end
    end
    # <base> before the first relative URL in <head>
    html.sub('<meta charset="UTF-8">') { |charset| ([charset] + added).join("\n    ") }
  end

  # every lesson, linked, in the course's order
  def nav_html(lang)
    course = self.class.course
    links = course.ids.map { |id| %(<li><a href="#{h base_path}#{course.path(lang, id)}">#{h course.numbered_title(lang, id)}</a></li>) }
    "<ol>#{links.join}</ol>"
  end

  # a lesson's text (lessons.js's own HTML) and its code, as it starts
  def lesson_html(lang, id)
    self.class.course.cells(lang, id).map do |cell|
      cell["t"] == "h" ? cell["html"].to_s : "<pre><code>#{h cell['code']}</code></pre>"
    end.join
  end

  def meta(html, attribute, name, value)
    html.sub(/(<meta #{attribute}="#{Regexp.escape(name)}" content=")[^"]*(")/) { "#{$1}#{h value}#{$2}" }
  end

  # As nginx: refused unless the Referer is a page on the host asked (its
  # Host header without the port, as nginx's $host - not Rack's host, which
  # would believe an X-Forwarded-Host), and never loadable by another site
  # (Cross-Origin-Resource-Policy).
  def bridge(host, path)
    response["cross-origin-resource-policy"] = "same-origin"
    asked = request.get_header("HTTP_HOST").to_s.sub(/:[0-9]*\z/, "")
    unless "#{request.referer}|#{asked}".match?(BRIDGE_REFERER)
      response.status = 403
      return "403 Forbidden"
    end
    query = request.query_string
    path = "#{path}?#{query}" unless query.empty?
    upstream = Net::HTTP.start(host, 443, use_ssl: true, open_timeout: 10, read_timeout: 60) do |http|
      klass = request.head? ? Net::HTTP::Head : Net::HTTP::Get
      http.request(klass.new(path, "User-Agent" => "chunkybacon"))
    end
    response.status = upstream.code.to_i
    BRIDGE_HEADERS.each { |name| response[name] = upstream[name] if upstream[name] }
    upstream.body.to_s
  rescue StandardError => e
    response.status = 502
    response["content-type"] = "text/plain"
    "bridge to #{host} failed: #{e.class}: #{e.message}"
  end
end
