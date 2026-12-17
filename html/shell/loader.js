// Starts the page shell: the Ruby files named in shell/manifest.txt, joined
// in that order into ONE <script type="text/picoruby"> (PicoRuby runs every
// script tag as a task of its own, concurrently - one tag means every
// definition exists before boot.rb uses it), then the PicoRuby runtime,
// whose loader is patched to read text/picoruby (tools/patch_picoruby_loader.rb)
// so it leaves main.rb (text/ruby) to CRuby. index.html preloads the
// runtime meanwhile.
(function () {
  "use strict";

  function get(path) {
    // no-cache: revalidate, so a deploy is seen on the next load
    return fetch("shell/" + path, { cache: "no-cache" }).then(function (response) {
      if (!response.ok) throw new Error(path + ": HTTP " + response.status);
      return response.text();
    });
  }

  // The fonts of a lesson's first screen (index.html preloads the four
  // files; the italic is one, lesson 1 has italics), or FONT_WAIT ms, whichever is first: the shell draws the lesson
  // the moment it runs, and a font that arrives after that breaks the
  // lines anew (font-display: swap) - the page below moves, a layout shift
  // (HANDOVER §7c). Normally they are long there, fetched beside lessons.js;
  // a font that cannot be had (offline, blocked) ends the wait at once, and
  // one later than the wait swaps in as it always did.
  var FONT_WAIT = 1500;
  var FIRST_FONTS = ['1em "Atkinson Hyperlegible Next"', 'italic 1em "Atkinson Hyperlegible Next"', '700 1em "Outfit"', '1em "Atkinson Hyperlegible Mono"'];
  function firstFonts() {
    if (!document.fonts || !document.fonts.load) return Promise.resolve();
    var loaded = Promise.all(FIRST_FONTS.map(function (font) { return document.fonts.load(font); }));
    var waited = new Promise(function (resolve) { setTimeout(resolve, FONT_WAIT); });
    return Promise.race([loaded, waited]).catch(function () { /* drawn in the fallback, then */ });
  }
  var fonts = firstFonts();

  get("manifest.txt").then(function (manifest) {
    var files = manifest.split("\n").map(function (line) { return line.trim(); })
      .filter(function (line) { return line !== "" && line.charAt(0) !== "#"; });
    return Promise.all([Promise.all(files.map(get)), fonts]).then(function (got) {
      var sources = got[0];
      var ruby = document.createElement("script");
      ruby.type = "text/picoruby";
      ruby.textContent = sources.map(function (source, i) {
        return "# ---- shell/" + files[i] + "\n" + source;
      }).join("\n");
      document.body.appendChild(ruby);
      var runtime = document.createElement("script");
      runtime.src = "assets/picoruby/init.iife.js";
      document.body.appendChild(runtime);
    });
  }).catch(function (error) {
    console.error("the page shell could not be loaded:", error);
    var text = document.getElementById("spinnerText");
    if (text) text.textContent = String(error);
  });
})();
