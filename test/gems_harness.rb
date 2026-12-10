# Offline harness for BrowserGems: installs the cached gems through the
# exact code the browser runs (fetch lambdas backed by File.read) and
# exercises them: chunky_png draws a PNG, gammo parses HTML with CSS
# selectors. Also verifies the native-gem guard and unknown-gem error.
require_relative "../html/browser_gems"
require "tmpdir"

# gem code "lives" under this root; in the browser it is /browser_gems in
# wasm memory, here a temp dir, so gem assets never touch the real root
BrowserGems.root = Dir.mktmpdir("browser_gems")
at_exit { FileUtils.rm_rf(BrowserGems.root) }

CACHE = File.expand_path("../html/gems/cache", __dir__)

BrowserGems.cache_base = "cache"
BrowserGems.proxy_base = "remote"
BrowserGems.fetch_binary = lambda do |url|
  path = url.sub("cache/", "#{CACHE}/")
  File.exist?(path) ? File.binread(path) : nil
end
BrowserGems.fetch_text = lambda do |url|
  path = url.sub("cache/", "#{CACHE}/")
  File.exist?(path) ? File.read(path) : nil
end

failures = 0
check = lambda do |name, cond|
  puts "#{cond ? 'PASS' : 'FAIL'} #{name}"
  failures += 1 unless cond
end

check.call "manifest lists cached gems",
           (%w[chunky_png gammo racc sinatra roda rack three-rb] - BrowserGems.manifest.keys).empty?

version = BrowserGems.install("chunky_png")
check.call "chunky_png installs from cache", version == BrowserGems.manifest["chunky_png"]["version"]

require "chunky_png"
image = ChunkyPNG::Image.new(8, 8, ChunkyPNG::Color::TRANSPARENT)
8.times { |i| image[i, i] = ChunkyPNG::Color.rgb(232, 114, 42) }
png = image.to_blob
check.call "chunky_png draws a real PNG", png.start_with?("\x89PNG".b)
check.call "chunky_png data url works", image.to_data_url.start_with?("data:image/png;base64,")

BrowserGems.install("gammo")
require "gammo"
require "gammo/css_selector"
html = '<html><body><h1>Menu</h1><a href="/speck">Speck</a><a href="/ei">Ei</a></body></html>'
doc = Gammo.new(html).parse
texts = doc.css("a").map(&:inner_text)
check.call "gammo parses and css-selects", texts == %w[Speck Ei]

# three-rb: the gem is named three-rb but required as "three" - the deep
# require_relative chain inside it is what the gem-space loader has to get
# right. The scene graph itself is pure Ruby and works without a canvas.
BrowserGems.install("three-rb")
require "three"
scene = Three::Scene.new
scene.add(Three::Mesh.new(Three::BoxGeometry.new(1, 1, 1),
                          Three::MeshBasicMaterial.new(color: 0xe8722a)))
check.call "three-rb installs as three-rb and loads as three",
           BrowserGems.installed.key?("three-rb") && defined?(Three::VERSION)
check.call "three-rb builds a scene graph", scene.children.length == 1
check.call "gammo reads attributes", doc.css("a").first.attributes.to_h["href"] == "/speck"

# --- web frameworks through the exact browser code path ---
require_relative "../html/rack_playground"

BrowserGems.install("sinatra")
require "sinatra/base"
class HarnessSinatra < Sinatra::Base
  get "/" do
    "<h1>Imbiss</h1>"
  end
  get "/hallo/:name" do
    "Hallo, #{params[:name]}!"
  end
end
status, body = mock_get(HarnessSinatra, "/")
check.call "sinatra root route", status == 200 && body.include?("Imbiss")
status, body = mock_get(HarnessSinatra, "/hallo/Kaz")
check.call "sinatra param route", status == 200 && body == "Hallo, Kaz!"
status, _ = mock_get(HarnessSinatra, "/nope")
check.call "sinatra 404", status == 404

# a cell run again: its routes replace those of its last run, other cells' apps stay
run_cell = lambda do |cell, code|
  RackPlayground.fresh_apps(cell) { eval(code, TOPLEVEL_BINDING) }
end
bacon = ->(text) { %(class RerunApp < Sinatra::Base\n  get("/bacon") { #{text.inspect} }\nend) }
run_cell.call(1, 'class OtherCellApp < Sinatra::Base; get("/") { "other" }; end')
run_cell.call(3, bacon.call("bacn"))
run_cell.call(3, bacon.call("CHUNKY BACON!"))
check.call "sinatra: a corrected route wins when its cell runs again", mock_get(RerunApp, "/bacon") == [200, "CHUNKY BACON!"]
run_cell.call(3, "class RerunApp < Sinatra::Base; end")
check.call "sinatra: a route taken out of the cell is gone", mock_get(RerunApp, "/bacon").first == 404
run_cell.call(3, 'class RerunApp < Sinatra::Base; get("/") { "first" }; get("/") { "second" }; end')
check.call "sinatra: within one run the first route still wins", mock_get(RerunApp, "/") == [200, "first"]
begin
  run_cell.call(3, bacon.call("half") + "\nraise 'oops'")
rescue RuntimeError
  nil
end
run_cell.call(3, bacon.call("whole"))
check.call "sinatra: also after a run that raised", mock_get(RerunApp, "/bacon") == [200, "whole"]
check.call "sinatra: another cell's app keeps its routes", mock_get(OtherCellApp, "/") == [200, "other"]
check.call "sinatra: the app defined outside a cell keeps its routes", mock_get(HarnessSinatra, "/").first == 200

BrowserGems.install("roda")
require "roda"
class HarnessRoda < Roda
  route do |r|
    r.root { "<h1>Laden</h1>" }
    r.get "speck" do
      "3 Streifen"
    end
    r.get "gruss", String do |name|
      "Hallo, #{name}!"
    end
  end
end
status, body = mock_get(HarnessRoda, "/")
check.call "roda root route", status == 200 && body.include?("Laden")
status, body = mock_get(HarnessRoda, "/gruss/Chunky")
check.call "roda string matcher", status == 200 && body == "Hallo, Chunky!"
status, _ = mock_get(HarnessRoda, "/pizza")
check.call "roda 404", status == 404

# a native gem this Ruby does not have built in (CRuby here may have
# sqlite3 or pg installed, which then count as built in, as they should)
native = BrowserGems::NATIVE_GEMS.find do |n|
  require n.tr("-", "/")
  false
rescue LoadError
  true
end
begin
  BrowserGems.install(native)
  check.call "#{native} raises NativeGemError", false
rescue BrowserGems::NativeGemError => e
  check.call "#{native} raises NativeGemError", e.message == native
end

check.call "a native gem built into Ruby counts as installed",
           BrowserGems.install("openssl") == "builtin"

begin
  BrowserGems.install("definitely-not-a-gem-#{rand(1000)}")
  check.call "unknown gem raises NotFoundError", false
rescue BrowserGems::NotFoundError
  check.call "unknown gem raises NotFoundError", true
end

# --- ruby_pptx: an optional native dependency, and non-Ruby lib files ---
# ruby_pptx declares nokogiri but falls back to REXML without it, and reads
# its templates (default.pptx and friends) relative to __dir__.
begin
  BrowserGems.install("ruby_pptx")
  check.call "ruby_pptx installs without its optional nokogiri",
             BrowserGems.installed.key?("ruby_pptx") && !BrowserGems.installed.key?("nokogiri")
  check.call "ruby_pptx brings its pure-Ruby dependencies",
             %w[rubyzip rexml].all? { |dep| BrowserGems.installed.key?(dep) }
  template = File.join(BrowserGems.root, "ruby_pptx-#{BrowserGems.installed["ruby_pptx"]}", "lib",
                       "ruby_pptx", "templates", "default.pptx")
  check.call "ruby_pptx's templates are written where its code looks for them",
             File.file?(template) && File.binread(template, 2) == "PK"

  # the same gem through the rubygems.org path, whose metadata does list
  # nokogiri: it must be skipped there too, not refused
  entry = BrowserGems.manifest.delete("ruby_pptx")
  BrowserGems.installed.delete("ruby_pptx")
  fetch_text, fetch_binary = BrowserGems.fetch_text, BrowserGems.fetch_binary
  BrowserGems.fetch_text = lambda do |url|
    next fetch_text.call(url) unless url == "remote/api/v1/gems/ruby_pptx.json"
    { "version" => entry["version"],
      "dependencies" => { "runtime" => %w[nokogiri rexml rubyzip].map { |n| { "name" => n } } } }.to_json
  end
  BrowserGems.fetch_binary = lambda do |url|
    url == "remote/gems/#{entry["file"]}" ? fetch_binary.call("cache/#{entry["file"]}") : fetch_binary.call(url)
  end
  begin
    check.call "ruby_pptx from rubygems.org skips nokogiri too",
               BrowserGems.install("ruby_pptx") == entry["version"] && !BrowserGems.installed.key?("nokogiri")
  rescue BrowserGems::NativeGemError
    check.call "ruby_pptx from rubygems.org skips nokogiri too", false
  ensure
    BrowserGems.fetch_text, BrowserGems.fetch_binary = fetch_text, fetch_binary
    BrowserGems.manifest["ruby_pptx"] = entry
  end
end

# --- SciRuby (lessons 30-32), before nokogiri too: prime names forwardable
# and singleton, default gems of the image, so distribution installs from
# the cache alone; Rubyvis draws with REXML rather than installing
# nokogiri-pure to find out whether it could use it ---
remote = []
cache_text = BrowserGems.fetch_text
BrowserGems.fetch_text = ->(url) { remote << url if url.start_with?("remote/"); cache_text.call(url) }
BrowserGems.install("distribution")
BrowserGems.fetch_text = cache_text
check.call "distribution installs from the cache alone",
           remote.empty? && BrowserGems.installed["prime"] && BrowserGems.installed["forwardable"] == "builtin"
require "distribution"
check.call "distribution computes a normal distribution", (Distribution::Normal.cdf(1.96) - 0.975).abs < 0.001
BrowserGems.install("rubyvis")
require "rubyvis"
chart = Rubyvis::Panel.new { width 20; height 10; bar { data [1]; width 5; height 5; bottom 0 } }
chart.render
# (Rubyvis reopens Nokogiri::XML::Node for its own use, so that name exists
# anyway; nokogiri-pure, below, loads over it)
check.call "rubyvis draws its SVG with REXML, without installing nokogiri",
           chart.to_svg.start_with?("<svg") && Rubyvis.xml_engine == :rexml && !BrowserGems.installed.key?("nokogiri")
BrowserGems.install("daru")
require "daru"
frame = Daru::DataFrame.new({ fox: %w[Chunky Bacon], age: [3, 5] })
check.call "daru groups and sums", frame.group_by(:fox).sum[:age].to_h == { "Bacon" => 5, "Chunky" => 3 }

# --- nokogiri: nokogiri-pure from the cache, real files on $LOAD_PATH ---
# (after ruby_pptx, whose checks need nokogiri not installed yet)
BrowserGems.install("nokogiri")
require "nokogiri"
check.call "nokogiri is nokogiri-pure", defined?(Nokogiri::Pure::VERSION) &&
                                         $LOADED_FEATURES.any? { |f| f.start_with?(BrowserGems.root) && f.end_with?("/nokogiri.rb") }
doc = Nokogiri::HTML5("<ul><li class=a>Chunky<li>Bacon</ul>")
check.call "nokogiri parses HTML5 with CSS selectors", doc.css("li.a").map(&:text) == ["Chunky"]
xml = Nokogiri::XML(%(<r xmlns:x="urn:x"><x:b>two &amp; three</x:b></r>))
check.call "nokogiri namespaced XPath", xml.xpath("//x:b", "x" => "urn:x").text == "two & three"

# --- bigdecimal: a dependency substituted by bigdecimal-pure from the cache ---
check.call "bigdecimal installs as bigdecimal-pure",
           BrowserGems.install("bigdecimal") == BrowserGems.manifest["bigdecimal-pure"]["version"] &&
           BrowserGems.installed.key?("bigdecimal-pure")
require "bigdecimal"
check.call "BigDecimal works after the substitution", BigDecimal("0.1") + BigDecimal("0.2") == BigDecimal("0.3")

check.call "second install is a no-op returning version",
           BrowserGems.install("chunky_png") == version

puts failures.zero? ? "ALL GEM CHECKS OK" : "#{failures} failures"
exit(failures.zero? ? 0 : 1)
