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

  var LIMIT = 60000;      // ms for the cell itself, from TruffleRuby's "begin"
  var EARLIER = 240000;   // ms for the cells above that run first (a phone is slow)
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
          ready: "TruffleRuby ist bereit: %v, gestartet in %s s, Prozessoren: %c.", one: " Nur einer: Der JIT-Compiler teilt ihn mit deinem Programm, das Aufwärmen dauert hier viel länger.",
          failed: "TruffleRuby konnte nicht geladen werden: %m",
          stop: "■ Stopp" },
    en: { download: "Starting Linux in your browser … (about 65 MB the first time, then cached)",
          boot: "TruffleRuby is starting …",
          ready: "TruffleRuby is ready: %v, started in %s s, processors: %c.", one: " Only one: the JIT compiler shares it with your program, so warming up takes much longer here.",
          failed: "TruffleRuby could not be loaded: %m",
          stop: "■ Stop" },
    ja: { download: "ブラウザーで Linux を起動しています … (初回は約 65 MB、次からはキャッシュ)",
          boot: "TruffleRuby を起動しています …",
          ready: "TruffleRuby の準備ができました: %v (起動 %s 秒、プロセッサー: %c)", one: " プロセッサーが 1 つだけなので、JIT コンパイラーがあなたのプログラムと分け合い、ウォームアップにずっと時間がかかります。",
          failed: "TruffleRuby を読み込めませんでした: %m",
          stop: "■ 停止" },
    fr: { download: "Démarrage de Linux dans votre navigateur … (environ 65 Mo la première fois, ensuite en cache)",
          boot: "TruffleRuby démarre …",
          ready: "TruffleRuby est prêt : %v, démarré en %s s, processeurs : %c.", one: " Un seul : le compilateur JIT le partage avec votre programme, l'échauffement prend donc bien plus de temps ici.",
          failed: "TruffleRuby n'a pas pu être chargé : %m",
          stop: "■ Arrêter" },
    it: { download: "Avvio di Linux nel tuo browser … (circa 65 MB la prima volta, poi in cache)",
          boot: "TruffleRuby si sta avviando …",
          ready: "TruffleRuby è pronto: %v, avviato in %s s, processori: %c.", one: " Uno solo: il compilatore JIT lo divide con il tuo programma, quindi il riscaldamento qui richiede molto più tempo.",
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
      ? t.ready.replace("%v", tr.version).replace("%s", (tr.bootMs / 1000).toFixed(1)).replace("%c", String(tr.cpus || 1)) + ((tr.cpus || 1) === 1 ? t.one : "")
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

  // Several CPUs need a cross-origin isolated page, which the server sends
  // only on request (?coi=1, nginx/default.conf; the lesson's permalink gets
  // it by itself). Opened from another lesson, the page loads once more,
  // isolated. Where that did not help (Safari), or inside a frame, it stays
  // as it is: one CPU. A failed try is remembered for the tab
  // (sessionStorage chunkyCoiTried), so such a browser does not reload the
  // page on every visit as long as the tab is open.
  function isolate() {
    // isolated: forget the marker, so a later load in this tab without ?coi=1 tries again
    if (self.crossOriginIsolated && window.sessionStorage) sessionStorage.removeItem("chunkyCoiTried");
    if (self.crossOriginIsolated || window.top !== window || !window.sessionStorage) return false;
    var url = new URL(location.href);
    if (url.searchParams.get("coi") === "1" || sessionStorage.getItem("chunkyCoiTried")) return false;
    sessionStorage.setItem("chunkyCoiTried", "1");
    url.searchParams.set("coi", "1");
    location.replace(url.href);
    return true;
  }

  window.ensureTruffleRuby = function () {
    if (tr.ready) { show(); return Promise.resolve(true); }
    if (!tr.loading && isolate()) return new Promise(function () {});
    if (tr.loading) return tr.loading;
    tr.error = null;
    bootStarted = performance.now();
    progress = 0;
    setState("download");
    tr.loading = new Promise(function (resolve) {
      var worker;
      try {
        worker = new Worker(new URL("truffleruby_worker.js", document.baseURI).href, { type: "module" });   // (nginx gives every script COEP)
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
          tr.cpus = data.cpus || 1;   // several where the page is cross-origin isolated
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
        } else if (data.live !== undefined) {
          live(data);
        } else if (data.begin) {
          begun(data);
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
                timer: setTimeout(function () { stop(id); }, item.earlier.length ? EARLIER : LIMIT) };
    stopButton(item.idx, id);
    tr.worker.postMessage({ id: id, kind: "run", code: item.code, probe: item.probe, lang: lang(),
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
    if (!done.discard) reply(done.item, data, data.cellMs || 0, done.liveHtml);
    pump();
  }

  // show_live in the cell (truffleruby_kernel.rb): a card of bars and figures
  // below its ■ Stop, updated in place; the last one stays with the answer
  function esc(text) {
    return String(text).replace(/[&<>"']/g, function (c) {
      return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c];
    });
  }
  function liveHtml(d) {
    var stats = (d.stats || []).map(function (s) {
      return "<div class='tr-stat'><span>" + esc(s[0]) + "</span><strong>" + esc(s[1]) + "</strong></div>";
    }).join("");
    var rows = (d.rows || []).map(function (r) {
      var pct = r.max > 0 ? Math.max(0, Math.min(100, 100 * r.value / r.max)) : 0;
      return "<div class='tr-row'" + (r.kind ? " data-kind='" + esc(r.kind) + "'" : "") + ">" +
        "<span class='tr-label'>" + esc(r.label) + "</span>" +
        "<span class='tr-bar'><span style='width:" + pct.toFixed(1) + "%'></span></span>" +
        "<span class='tr-text'>" + esc(r.text) + "</span></div>";
    }).join("");
    return "<div class='tr-live'>" + (d.title ? "<div class='tr-title'>" + esc(d.title) + "</div>" : "") +
      (stats ? "<div class='tr-stats'>" + stats + "</div>" : "") +
      (rows ? "<div class='tr-rows'>" + rows + "</div>" : "") + "</div>";
  }
  function live(data) {
    if (!current || data.id !== current.id || current.discard) return;
    // the cells above that run first show nothing here: only the cell's own cards
    if (current.item.earlier.length && !current.begun) return;
    var d;
    try { d = JSON.parse(data.live); } catch (e) { return; }
    // one card per slot (show_live's slot:), in the order they came
    var slot = String(d.slot || "main");
    current.slots = current.slots || {};
    current.order = current.order || [];
    if (!(slot in current.slots)) current.order.push(slot);
    current.slots[slot] = liveHtml(d);
    current.liveHtml = current.order.map(function (s) { return current.slots[s]; }).join("");
    var out = document.getElementById("cell-out-" + current.item.idx);
    if (!out) return;
    var box = out.querySelector(".tr-live-slot");
    if (!box) {
      box = document.createElement("div");
      box.className = "tr-live-slot";
      out.appendChild(box);
    }
    box.innerHTML = current.liveHtml;
  }

  // the cells above are done, the cell itself runs: its own time limit
  function begun(data) {
    if (!current || data.id !== current.id) return;
    current.begun = true;
    if (current.stopping || !current.item.earlier.length) return;
    clearTimeout(current.timer);
    var id = current.id;
    current.timer = setTimeout(function () { stop(id); }, LIMIT);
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

  function reply(item, data, elapsed, shownHtml) {
    var earlier = item.earlier || [];
    var detail = {
      idx: item.idx, seq: item.seq, elapsed: elapsed / 1000,
      status: String(data.status), output: String(data.output || ""), value: String(data.inspect || ""),
      errorClass: String(data.errorClass || ""), line: Number(data.line) || 0,
      message: String(data.message || ""),
      restarted: !!data.restarted || data.status === "ended" || data.status === "failed",
      live: shownHtml || "",
      phase: String(data.phase || ""),
      probe: data.probe === null || data.probe === undefined ? "" : String(data.probe),
      earlier: earlier.map(function (pair) { return pair[0]; }).join(","),
      earlierFailed: (data.earlierFailed || []).map(function (i) { return earlier[i] && earlier[i][0]; }).join(",")
    };
    // (for test/truffleruby_test.mjs: what the exercise's probe said last)
    if (item.probe) tr.lastProbe = detail.probe;
    window.dispatchEvent(new CustomEvent("chunky:truffleruby", { detail: detail }));
  }
})();
