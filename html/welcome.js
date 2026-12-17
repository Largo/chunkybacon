// The landing page's ways into the course (welcome.html), drawn from the
// table of contents in lesson-index.js (tools/build_lesson_index.rb) and
// from what this browser has stored (storage.js: "chunky_done", the
// finished lessons; "chunky_current", the lesson last opened):
//
//   - "Continue" names the lesson to go on with and says how far the course
//     is - for a learner who has been here; everyone else gets lesson 1.
//   - The finder (#lektionen): every lesson by part of the course, each a
//     link, with a search over the titles in the page's language.
//
// Links are written as "learn#<id>"; pages.js turns them into the course's
// address in the page's language (learn?lang=en#id, or the permalink).
//
// The script runs once, deferred - and for a returning learner a first time
// while the page is still being read, to hand "Continue" its drawing (see
// the end).
(function () {
  "use strict";
  var index = window.CHUNKY_INDEX;
  var query = "";
  var open = [];   // the parts of the course unfolded in the finder, by key

  function by(id) { return document.getElementById(id); }
  function lang() {
    var l = document.documentElement.lang;
    return index && index.titles[l] ? l : "en";
  }
  function ui(key) { return index.ui[lang()][key]; }
  // "%d of %d done" with its numbers, in order
  function fill(text, numbers) {
    var i = 0;
    return String(text).replace(/%d/g, function () { return numbers[i++]; });
  }
  function escape(text) {
    return String(text).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
  }
  function numbered(at) { return (at + 1) + ". " + index.titles[lang()][at]; }

  function stored(key) {
    try { return window.localStorage.getItem(key); } catch (e) { return null; }
  }
  // the finished lessons this course still has
  function doneIds() {
    try {
      var list = JSON.parse(stored("chunky_done") || "[]");
      if (!Array.isArray(list)) return [];
      return index ? list.filter(function (id) { return index.ids.indexOf(id) >= 0; }) : list;
    } catch (e) { return []; }
  }
  function relink() { if (window.chunkyPages) window.chunkyPages.relink(); }
  // for comparing: lower case, and full-width letters as plain ones (what
  // a Japanese keyboard types: "Ｒａｉｌｓ" finds "Rails")
  function plain(text) {
    text = String(text);
    return (text.normalize ? text.normalize("NFKC") : text).toLowerCase();
  }

  // ---------- "Continue" ----------

  // Where to go on: the lesson last opened - or, if that one is done, the
  // next one that is not. -1 for a visitor with nothing to continue.
  function resumeAt(done) {
    var at = index.ids.indexOf(String(stored("chunky_current") || "").replace(/"/g, ""));
    if (!done.length && at <= 0) return -1;
    if (at < 0) at = 0;
    for (var i = at; i < index.ids.length; i++) if (done.indexOf(index.ids[i]) < 0) return i;
    return at;
  }

  function drawResume() {
    var link = by("continue");
    var start = by("start");
    if (!link || !start) return;
    var done = doneIds();
    // without the table of contents: "Continue" opens the course, which
    // knows the lesson - for the same visitors as with it (resumeAt: not
    // for one who has only opened lesson 1; welcome.html's script before
    // the buttons names that lesson too)
    var current = String(stored("chunky_current") || "").replace(/"/g, "");
    var at = index ? resumeAt(done) : (done.length || (current && current !== "hallo") ? 0 : -1);
    link.hidden = at < 0;
    start.className = at < 0 ? "btn primary" : "btn ghost";
    by("soFar").hidden = at < 0 || !index || !done.length;
    // the line for a newcomer goes where "Continue" comes
    if (by("newcomer")) by("newcomer").hidden = at >= 0;
    if (at < 0 || !index) return;

    link.setAttribute("data-href", "learn#" + index.ids[at]);
    by("continueTitle").textContent = numbered(at);
    by("soFarFill").style.width = (done.length * 100 / index.ids.length) + "%";
    by("soFarText").textContent = fill(ui("navDone"), [done.length, index.ids.length]);
  }

  // ---------- the finder ----------

  // [{key, name, from, to}] in the course's order; +to+ is exclusive
  function groups() {
    return index.groups.map(function (group, k) {
      var next = index.groups[k + 1];
      return { key: index.ids[group.at], name: group.name[lang()] || group.name.en,
               from: group.at, to: next ? next.at : index.ids.length };
    });
  }

  // a finished lesson's tick is CSS: a screen reader hears "(done)" after
  // the name, as in the course's index (shell/view.rb, nav_link)
  function lessonHtml(at, done) {
    var id = index.ids[at];
    var finished = done.indexOf(id) >= 0;
    return '<li><a href="learn#' + escape(id) + '"' + (finished ? ' class="done"' : "") + ">" +
      '<span class="num">' + (at + 1) + '</span><span class="name">' + escape(index.titles[lang()][at]) + "</span>" +
      (finished ? '<span class="sr-only"> (' + escape(ui("navLessonDone")) + ")</span>" : "") + "</a></li>";
  }

  // the parts of the course, folded; one that was open stays open
  function groupsHtml(done) {
    return groups().map(function (group) {
      var items = "";
      var finished = 0;
      for (var at = group.from; at < group.to; at++) {
        items += lessonHtml(at, done);
        if (done.indexOf(index.ids[at]) >= 0) finished++;
      }
      var total = group.to - group.from;
      var count = done.length ? finished + "/" + total : String(total);
      var label = done.length ? ' title="' + escape(fill(ui("navDone"), [finished, total])) + '"' : "";
      return '<details class="finder-group' + (finished === total ? " complete" : "") + '" data-group="' + escape(group.key) + '"' +
        (open.indexOf(group.key) >= 0 ? " open" : "") + ">" +
        '<summary><span class="finder-name">' + escape(group.name) + "</span>" +
        '<span class="finder-count"' + label + ">" + count + "</span></summary>" +
        '<ol class="finder-lessons">' + items + "</ol></details>";
    }).join("");
  }

  // The lessons a search finds: by title, by number ("12"), or all of a
  // part whose name matches ("pico") - as the course's own index does
  // (shell/view.rb, nav_match?).
  function matches(needle) {
    var found = [];
    groups().forEach(function (group) {
      var whole = plain(group.name).indexOf(needle) >= 0;
      for (var at = group.from; at < group.to; at++) {
        if (whole || plain(numbered(at)).indexOf(needle) >= 0) found.push(at);
      }
    });
    return found;
  }

  function drawFinder() {
    var list = by("finderList");
    if (!index || !list) return;
    var done = doneIds();
    var needle = plain(query.trim());
    // which parts are unfolded outlives a search and a change of language
    var shown = list.querySelectorAll("details");
    if (shown.length) {
      open = Array.prototype.filter.call(shown, function (d) { return d.open; })
        .map(function (d) { return d.getAttribute("data-group"); });
    }
    var status = by("finderStatus");
    var search = by("finderSearch");
    by("finderSearchBox").hidden = false;
    search.setAttribute("placeholder", ui("navSearch"));
    search.setAttribute("aria-label", ui("navSearch"));
    if (needle === "") {
      list.innerHTML = groupsHtml(done);
      status.textContent = "";
    } else {
      var found = matches(needle);
      list.innerHTML = found.length
        ? '<ol class="finder-lessons found">' + found.map(function (at) { return lessonHtml(at, done); }).join("") + "</ol>"
        : "";
      status.textContent = found.length ? fill(ui("navFound"), [found.length]) : ui("navNone");
    }
    relink();
  }

  function remember() {
    try { history.replaceState({ finder: query }, ""); } catch (e) { /* a search that back forgets */ }
  }

  function wireFinder() {
    var search = by("finderSearch");
    if (!index || !search) return;
    // The search is kept with this entry of the browser's history: back
    // from a lesson shows what was found, a new visit starts empty.
    try { query = search.value = String((history.state || {}).finder || ""); } catch (e) { /* none kept */ }
    search.addEventListener("input", function () { query = search.value; remember(); drawFinder(); });
    // Enter opens the first lesson found, Escape empties the field - as in
    // the course's index
    search.addEventListener("keydown", function (event) {
      // an IME confirms its text with Enter too: that is no "open the first hit"
      if (event.isComposing || event.keyCode === 229) return;
      if (event.key === "Enter") {
        var first = by("finderList").querySelector("ol.found a");
        if (first) { event.preventDefault(); location.href = first.href; }
      } else if (event.key === "Escape" && query !== "") {
        event.preventDefault();
        search.value = query = "";
        remember();
        drawFinder();
      }
    });
  }

  function draw() { drawResume(); drawFinder(); relink(); }

  // Read before the page's buttons exist (welcome.html does that for a
  // returning learner): nothing to draw yet. The page calls
  // chunkyDrawResume once "Continue" is there, so the lesson's name is in
  // it at the first paint. The deferred run does the rest - the finder, the
  // links in the page's language, the listeners.
  if (!by("finderList")) { window.chunkyDrawResume = drawResume; return; }

  wireFinder();
  draw();
  // another language (pages.js), and coming back from the course with the
  // browser's back button: the page as it was, the progress as it is now
  document.addEventListener("chunky-lang", draw);
  window.addEventListener("pageshow", function (event) { if (event.persisted) draw(); });
})();
