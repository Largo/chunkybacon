// Knobs: controls that change a value in a cell's code ("knobs" on a code
// cell in lessons.js, docs/HANDOVER.md §6b2). A knob belongs to one
// variable: it finds the first line `name = <a plain value>` in the editor
// and writes the new value there, so the learner watches the code change
// and Ruby answer. The code stays the truth: typing another number moves
// the slider, and a line that holds no plain value any more (`n = 3 * 4`)
// switches the knob off until it does again.
//
//   { "name": "height", "min": 1, "max": 15 }                a slider ("step": 1 unless given)
//   { "name": "ink", "type": "color" }                       a colour, "#rrggbb"
//   { "name": "animal", "type": "text" }                     a string
//
// The shell mounts them once the editor holds its code (shell/app.rb) and
// runs the cell when window.chunkyTurned(idx, done) says one was turned;
// done is "done" when the learner let go, else "". A playground
// ("playground": true) also runs by itself when it scrolls into view.
(function () {
  "use strict";
  // changes made by a knob, as CodeMirror's history sees them: the leading
  // "+" joins one drag into one undo step. index.html's initCell leaves this
  // origin out of the ordinary live runs.
  var ORIGIN = "+knob";
  var COLOR = "\"#[0-9a-fA-F]{6}\"";
  var NUMBER = "-?\\d[\\d_]*(?:\\.\\d+)?";
  var STRING = "\"[^\"\\\\#]*\"";
  var watcher = null;

  function make(tag, className, text) {
    var node = document.createElement(tag);
    if (className) node.className = className;
    if (text !== undefined) node.textContent = text;
    return node;
  }

  // the cell's definition in the course, for the page on screen
  function cellOf(idx) {
    var state = window.ChunkyBridge.state;
    var lesson = window.LESSONS.lessons.find(function (l) { return l.id === state.lesson; });
    var page = lesson && (lesson[state.lang] || lesson.en);
    return page ? page.cells[Number(idx)] : null;
  }

  // where the knob's value stands in the code: { line, from, to, text }, or null
  function locate(cm, knob) {
    var literal = knob.type === "text" ? STRING : knob.type === "color" ? COLOR : NUMBER;
    var pattern = new RegExp("^(\\s*" + knob.name + "\\s*=\\s*)(" + literal + ")\\s*(?:#.*)?$");
    for (var line = 0; line < cm.lineCount(); line++) {
      var m = pattern.exec(cm.getLine(line));
      if (m) return { line: line, from: m[1].length, to: m[1].length + m[2].length, text: m[2] };
    }
    return null;
  }

  function decimals(step) {
    var part = String(step).split(".")[1];
    return part ? part.length : 0;
  }

  // a slider's position as Ruby code: whole numbers for a whole step; else a
  // Float, always with a point ("38.0"), or 7 / 2 would turn up unasked
  function numberCode(value, step) {
    var places = decimals(step);
    if (!places) return String(Math.round(Number(value)));
    return Number(value).toFixed(places).replace(/(\.\d+?)0+$/, "$1");
  }

  // the control's value as Ruby code
  function codeOf(input, knob) {
    // a colour's "#" cannot start an interpolation: a hex digit follows it
    if (knob.type === "color") return "\"" + input.value + "\"";
    // what may stand between plain double quotes
    if (knob.type === "text") return "\"" + input.value.replace(/["\\#]/g, "") + "\"";
    return numberCode(input.value, knob.step || 1);
  }

  function buildInput(knob) {
    var input = make("input", "knob-input");
    if (knob.type === "text") {
      input.type = "text";
      input.maxLength = knob.max || 30;
      input.autocomplete = "off";
      input.spellcheck = false;
    } else if (knob.type === "color") {
      input.type = "color";
    } else {
      input.type = "range";
      input.min = knob.min;
      input.max = knob.max;
      input.step = knob.step || 1;
    }
    input.setAttribute("aria-label", knob.name);
    return input;
  }

  function mountKnob(cm, idx, knob, box, lost) {
    var row = make("label", "knob knob-" + (knob.type || "range"));
    row.appendChild(make("code", "knob-name", knob.name));
    var input = buildInput(knob);
    row.appendChild(input);
    // the value as the code has it; a text field shows its own
    var shown = null;
    if (knob.type !== "text") {
      shown = make("span", "knob-value");
      shown.setAttribute("aria-hidden", "true");
      row.appendChild(shown);
    }
    box.appendChild(row);
    var mark = null;

    // the value in the code is marked in the editor, so the eye finds what
    // the knob changes
    function remark(at) {
      if (mark) mark.clear();
      mark = null;
      if (!at) return;
      mark = cm.markText({ line: at.line, ch: at.from }, { line: at.line, ch: at.to }, { className: "knob-mark" });
      mark.knob = true;   // clearCellMarks (index.html) leaves it
    }

    function read() {
      var at = locate(cm, knob);
      remark(at);
      input.disabled = !at;
      row.classList.toggle("is-lost", !at);
      row.title = at ? "" : lost;
      if (!at) return;
      var value = at.text;
      if (knob.type === "text" || knob.type === "color") value = value.slice(1, -1);
      else value = value.replace(/_/g, "");
      if (knob.type === "color") value = value.toLowerCase();   // as the input keeps it
      if (input.value !== value) input.value = value;
      if (shown) shown.textContent = knob.type === "color" ? at.text.slice(1, -1) : at.text;
      if (input.type === "range") {
        var share = (Number(input.value) - input.min) / (input.max - input.min);
        input.style.setProperty("--at", (share * 100) + "%");
      }
    }

    function write() {
      var at = locate(cm, knob);
      if (!at) return false;
      var text = codeOf(input, knob);
      if (text === at.text) return false;
      cm.replaceRange(text, { line: at.line, ch: at.from }, { line: at.line, ch: at.to }, ORIGIN);
      return true;
    }

    var turned = false;
    input.addEventListener("input", function () {
      if (!write()) return;
      turned = true;
      window.chunkyTurned(String(idx), "");
    });
    // let go (or a step with an arrow key)
    input.addEventListener("change", function () {
      if (!turned) return;
      turned = false;
      window.chunkyTurned(String(idx), "done");
    });
    return read;
  }

  // a playground runs once when it comes into view, not while the lesson
  // above it is read
  function watch(cell, idx) {
    if (!window.IntersectionObserver) { window.chunkyTurned(String(idx), ""); return; }
    if (!watcher) {
      watcher = new IntersectionObserver(function (entries) {
        entries.forEach(function (entry) {
          if (!entry.isIntersecting) return;
          watcher.unobserve(entry.target);
          // ▶ was quicker: its result stays
          if (entry.target.querySelector(".cell-out").childNodes.length || entry.target.classList.contains("running")) return;
          window.chunkyTurned(entry.target.getAttribute("data-play"), "");
        });
      }, { rootMargin: "150px" });
    }
    cell.setAttribute("data-play", String(idx));
    watcher.observe(cell);
  }

  window.ChunkyKnobs = {
    // +idx+: the cell; +lost+: the tooltip of a knob whose line is gone
    mount: function (idx, lost) {
      var cm = window.cellEditors[idx];
      var cell = cellOf(idx);
      var box = document.getElementById("cell-knobs-" + idx);
      if (!cm || !cell || !box) return;
      box.textContent = "";
      var readers = (cell.knobs || []).map(function (knob) { return mountKnob(cm, idx, knob, box, String(lost || "")); });
      var readAll = function () { readers.forEach(function (read) { read(); }); };
      cm.on("change", readAll);
      readAll();
      if (cell.playground === true) watch(box.closest(".cell"), idx);
    }
  };
})();
