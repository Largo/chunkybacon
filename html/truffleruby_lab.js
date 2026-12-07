// TruffleRuby for the TruffleRuby lesson (docs/HANDOVER.md §6z): a lesson
// with "engine": "truffleruby" runs its cells on TruffleRuby 40 - Ruby on
// GraalVM, with its JIT compiler - instead of CRuby. TruffleRuby runs in a
// real Linux: unkernel, Linux compiled to WebAssembly, in a Web Worker
// (truffleruby_worker.js), which emulates the aarch64 CPU TruffleRuby was
// built for. This is the page's side of it, modelled on ironruby_lab.js.
//
//   ensureTruffleRuby()                 the shell calls it when the lesson opens
//                                       (about 65 MB the first time, then cached)
//   chunkyTruffleRuby.run(idx, code, earlier, seq, probe)
//                                       main.rb, for a cell: +earlier+ is a JSON
//                                       list of [idx, code] of the cells above
//                                       that have not run in this page yet; they
//                                       run first, quietly, as CRuby's do.
//                                       +probe+: the exercise's TruffleRuby check
//   chunkyTruffleRuby.reset()           main.rb, a new lesson or a reset
//
// Answers come back as a "chunky:truffleruby" event on window, with the
// fields of ironruby_lab.js's: {idx, seq, elapsed (the cell's own run, s),
// status ("ok" | "error" | "stopped" | "ended" (TruffleRuby itself ended in
// the cell and was started anew) | "failed"), restarted, output, value,
// errorClass, line, message, probe, earlier, earlierFailed}. One request at
// a time, in order. ■ Stop (or the time limit) sends Ctrl-C: the cell ends
// with Interrupt and the variables stay. Only when TruffleRuby does not
// answer that either is the worker ended and a new one started.
//
// While it loads, every .truffleruby-status element on the page (the
// lesson's first text cell has one) shows how far it is, with a progress bar.
(function () {
  "use strict";

  var LIMIT = 60000;      // ms: a first run that waits for the JIT compiler can take 15 s
  var GRACE = 5000;       // ms after Ctrl-C before the worker is ended
  var queue = [];
  var current = null;
  var nextId = 1;
  var state = "idle";     // idle | download | boot | ready | failed
  var progress = 0;
  var bootStarted = 0;

  var TEXT = {
    de: { download: "Linux startet in deinem Browser … (rund 65 MB beim ersten Mal, danach aus dem Cache)",
          boot: "TruffleRuby startet …",
          ready: "TruffleRuby ist bereit: %v, gestartet in %s s.",
          failed: "TruffleRuby konnte nicht geladen werden: %m",
          stop: "■ Stopp" },
    en: { download: "Starting Linux in your browser … (about 65 MB the first time, then cached)",
          boot: "TruffleRuby is starting …",
          ready: "TruffleRuby is ready: %v, started in %s s.",
          failed: "TruffleRuby could not be loaded: %m",
          stop: "■ Stop" },
    ja: { download: "ブラウザーで Linux を起動しています … (初回は約 65 MB、次からはキャッシュ)",
          boot: "TruffleRuby を起動しています …",
          ready: "TruffleRuby の準備ができました: %v (起動 %s 秒)",
          failed: "TruffleRuby を読み込めませんでした: %m",
          stop: "■ 停止" },
    fr: { download: "Démarrage de Linux dans votre navigateur … (environ 65 Mo la première fois, ensuite en cache)",
          boot: "TruffleRuby démarre …",
          ready: "TruffleRuby est prêt : %v, démarré en %s s.",
          failed: "TruffleRuby n'a pas pu être chargé : %m",
          stop: "■ Arrêter" },
    it: { download: "Avvio di Linux nel tuo browser … (circa 65 MB la prima volta, poi in cache)",
          boot: "TruffleRuby si sta avviando …",
          ready: "TruffleRuby è pronto: %v, avviato in %s s.",
          failed: "Impossibile caricare TruffleRuby: %m",
          stop: "■ Ferma" }
  };

  var tr = window.chunkyTruffleRuby = {
    ready: false, loading: null, error: null, version: "", bootMs: 0, worker: null,

    run: function (idx, code, earlier, seq, probe) {
      var list = [];
      try { list = JSON.parse(String(earlier || "[]")); } catch (e) { list = []; }
      enqueue({ idx: Number(idx), code: String(code), earlier: list, seq: Number(seq),
                probe: probe ? String(probe) : "" });
    },
    reset: function () {
      queue = [];
      if (current) {
        // its answer was for the page that went away: stop it, then start fresh
        var id = current.id;
        current.discard = true;
        if (tr.worker) tr.worker.postMessage({ kind: "interrupt" });
        current.timer && clearTimeout(current.timer);
        current.timer = setTimeout(function () { kill(id); }, GRACE);
      }
      if (tr.worker) tr.worker.postMessage({ id: nextId++, kind: "fresh" });
    },
    status: function () { return state; }
  };

  function lang() {
    var l = (document.documentElement.lang || "en").slice(0, 2);
    return TEXT[l] ? l : "en";
  }

  function show() {
    var t = TEXT[lang()];
    var text = state === "ready"
      ? t.ready.replace("%v", tr.version).replace("%s", (tr.bootMs / 1000).toFixed(1))
      : state === "failed" ? t.failed.replace("%m", tr.error || "")
      : t[state] || "";
    var els = document.querySelectorAll(".truffleruby-status");
    for (var i = 0; i < els.length; i++) {
      var el = els[i];
      var label = el.querySelector(".truffleruby-status-text");
      var bar = el.querySelector("progress");
      if (!label) {
        el.textContent = "";
        label = document.createElement("span");
        label.className = "truffleruby-status-text";
        el.appendChild(label);
        bar = document.createElement("progress");
        bar.max = 1;
        el.appendChild(bar);
      }
      if (label.textContent !== text) label.textContent = text;
      bar.hidden = !(state === "download" || state === "boot");
      if (state === "download") bar.value = progress; else bar.removeAttribute("value");
      el.setAttribute("data-state", state);
    }
  }
  tr.show = show;
  var body = document.getElementById("lessonBody");
  if (body && window.MutationObserver) {
    new MutationObserver(function () { if (state !== "idle") show(); }).observe(body, { childList: true });
  }

  function setState(s) { state = s; show(); }

  window.ensureTruffleRuby = function () {
    if (tr.ready) { show(); return Promise.resolve(true); }
    if (tr.loading) return tr.loading;
    tr.error = null;
    bootStarted = performance.now();
    progress = 0;
    setState("download");
    tr.loading = new Promise(function (resolve) {
      var worker;
      try {
        worker = new Worker(new URL("truffleruby_worker.js", document.baseURI).href, { type: "module" });
      } catch (e) {
        fail(null, (e && e.message) || e, resolve);
        return;
      }
      worker.onmessage = function (event) {
        var data = event.data;
        if (data.progress) {
          if (data.progress === "download") progress = Math.min(1, (data.done || 0) / (data.total || 1));
          setState(data.progress === "download" && progress >= 0.99 ? "boot" : data.progress);
        } else if (data.ready) {
          tr.worker = worker;
          tr.ready = true;
          tr.version = data.version;
          tr.bootMs = performance.now() - bootStarted;
          tr.bytes = data.bytes;
          setState("ready");
          resolve(true);
        } else if (data.failed !== undefined && data.id === undefined) {
          if (tr.ready) {
            // TruffleRuby could not be started again after it ended
            endWorker();
            tr.error = String(data.failed);
            setState("failed");
          } else {
            fail(worker, data.failed, resolve);
          }
        } else {
          answered(data);
        }
      };
      worker.onerror = function (event) {
        if (!tr.ready) fail(worker, event.message || "truffleruby_worker.js could not start", resolve);
      };
    }).then(function (ok) {
      tr.loading = null;
      pump();
      return ok;
    });
    return tr.loading;
  };

  function fail(worker, message, resolve) {
    if (worker) worker.terminate();
    tr.error = String(message);
    console.error("TruffleRuby (lesson) failed to load:", message);
    setState("failed");
    var waiting = queue;
    queue = [];
    waiting.forEach(function (item) { reply(item, { status: "failed", message: tr.error, output: "" }, 0); });
    resolve(false);
  }

  function enqueue(item) {
    queue.push(item);
    if (!tr.ready && !tr.loading) window.ensureTruffleRuby();
    pump();
  }

  function pump() {
    if (current || !tr.ready || queue.length === 0) return;
    var item = queue.shift();
    var id = nextId++;
    current = { id: id, item: item, started: performance.now(),
                timer: setTimeout(function () { stop(id); }, LIMIT) };
    stopButton(item.idx, id);
    tr.worker.postMessage({ id: id, kind: "run", code: item.code, probe: item.probe,
                            earlier: item.earlier.map(function (pair) { return String(pair[1]); }) });
  }

  function stopButton(idx, id) {
    var out = document.getElementById("cell-out-" + idx);
    if (!out) return;
    var button = document.createElement("button");
    button.type = "button";
    button.className = "ironruby-stop truffleruby-stop";
    button.textContent = TEXT[lang()].stop;
    button.addEventListener("click", function () { stop(id); });
    out.innerHTML = "";
    out.appendChild(button);
    out.style.display = "block";
  }

  function answered(data) {
    if (data.status === "fresh") return;
    if (!current || data.id !== current.id) return;
    clearTimeout(current.timer);
    var done = current;
    current = null;
    if (!done.discard) reply(done.item, data, data.cellMs || 0);
    pump();
  }

  // ■ Stop, or the time limit: Ctrl-C first (the binding stays)
  function stop(id) {
    if (!current || current.id !== id || current.stopping) return;
    current.stopping = true;
    clearTimeout(current.timer);
    if (tr.worker) tr.worker.postMessage({ kind: "interrupt" });
    current.timer = setTimeout(function () { kill(id); }, GRACE);
  }

  // TruffleRuby did not answer Ctrl-C: end the worker, start a new one
  function kill(id) {
    if (!current || current.id !== id) return;
    var done = current;
    current = null;
    endWorker();
    if (!done.discard) reply(done.item, { status: "stopped", output: "", restarted: true }, performance.now() - done.started);
    window.ensureTruffleRuby();
  }

  function endWorker() {
    if (tr.worker) tr.worker.terminate();
    tr.worker = null;
    tr.ready = false;
    state = "idle";
  }

  function reply(item, data, elapsed) {
    var earlier = item.earlier || [];
    var detail = {
      idx: item.idx, seq: item.seq, elapsed: elapsed / 1000,
      status: String(data.status), output: String(data.output || ""), value: String(data.inspect || ""),
      errorClass: String(data.errorClass || ""), line: Number(data.line) || 0,
      message: String(data.message || ""),
      restarted: !!data.restarted || data.status === "ended" || data.status === "failed",
      probe: data.probe === null || data.probe === undefined ? "" : String(data.probe),
      earlier: earlier.map(function (pair) { return pair[0]; }).join(","),
      earlierFailed: (data.earlierFailed || []).map(function (i) { return earlier[i] && earlier[i][0]; }).join(",")
    };
    // (for test/truffleruby_test.mjs: what the exercise's probe said last)
    if (item.probe) tr.lastProbe = detail.probe;
    window.dispatchEvent(new CustomEvent("chunky:truffleruby", { detail: detail }));
  }
})();
