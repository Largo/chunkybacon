// CRuby's ruby+stdlib.wasm (32 MB, 10 MB gzipped), kept in the site's
// Cache Storage so a second visit does not download it again
// (docs/HANDOVER.md §6c2). The browser's own HTTP cache is no help here: a
// file this big is often not stored at all, or evicted first.
//
//   chunkyRubyWasm.response()  the wasm, a Response for compileStreaming:
//                              index.html calls it in <head>, so the download
//                              starts with the page, and the patched loader
//                              (browser.script.iife.js) takes the same one
//   chunkyRubyWasm.warm()      only into the cache, nothing kept in memory:
//                              the landing page, once it is idle
//
// A cached copy is still checked: one conditional request (If-None-Match,
// a 304 of a few hundred bytes), so after a deploy the new Ruby comes at
// once and never meets an old main.rb. Without a network, or with a
// server error for the check, the cached copy is used; without Cache Storage (an opaque origin, some private modes)
// it is a plain fetch, as before.
(function () {
  "use strict";
  var URL_ = "ruby+stdlib.wasm";
  var STORE = "chunky-ruby-wasm-1";
  var started = null;

  function openStore() {
    if (!window.caches) return Promise.resolve(null);
    return window.caches.open(STORE).catch(function () { return null; });
  }

  // what the server matches a cached copy against
  function validators(cached) {
    var headers = {};
    var etag = cached.headers.get("ETag");
    var modified = cached.headers.get("Last-Modified");
    if (etag) headers["If-None-Match"] = etag;
    if (modified) headers["If-Modified-Since"] = modified;
    return headers;
  }

  function storable(response) {
    return response.status === 200 && response.type === "basic";
  }

  // keep: the caller reads the Response (compileStreaming), so the cache
  // gets a clone; otherwise the cache takes the download itself
  function load(keep, priority) {
    return openStore().then(function (store) {
      if (!store) return keep ? fetch(URL_) : null;
      return store.match(URL_).catch(function () { return null; }).then(function (cached) {
        if (cached) {
          // cache "no-store": past the HTTP cache, our validators reach the server
          return fetch(URL_, { cache: "no-store", headers: validators(cached) }).then(function (response) {
            if (response.status === 304) return keep ? cached : null;
            // a server error (a 500 mid-deploy) is no answer either: the copy
            if (!response.ok) return keep ? cached : null;
            return fresh(store, response, keep);
          }, function () {
            return keep ? cached : null;   // offline: the copy we have
          });
        }
        return fetch(URL_, { priority: priority }).then(function (response) {
          return fresh(store, response, keep);
        });
      });
    });
  }

  // a new download: into the store (a failed put, e.g. no quota, only costs
  // the next visit a download), and to the caller
  function fresh(store, response, keep) {
    if (!storable(response)) return keep ? response : null;
    if (!keep) return store.put(URL_, response).catch(function () {}).then(function () { return null; });
    store.put(URL_, response.clone()).catch(function () {});
    return response;
  }

  window.chunkyRubyWasm = {
    // one download per page, shared by whoever asks first
    response: function (priority) {
      if (!started) {
        started = load(true, priority || "auto");
        // a failed start is not kept: the loader's own call tries again
        started.catch(function () { started = null; });
      }
      return started;
    },
    warm: function () {
      return load(false, "low").catch(function () {});
    }
  };

  // <script src="ruby_wasm.js" async data-start="now">, defer data-start="idle"
  //   now:  the course page - the download starts with the page (async: not
  //         after the 7 MB lessons.js is parsed), at low priority so the
  //         shell's own files come first
  //   idle: the landing page - into the cache once the page is idle, unless
  //         the visitor saves data or is on a slow connection
  var script = document.currentScript;
  var start = script ? script.getAttribute("data-start") : null;
  if (start === "now") window.chunkyRubyWasm.response("low");
  if (start === "idle") {
    var connection = navigator.connection;
    if (connection && (connection.saveData || /2g/.test(connection.effectiveType || ""))) return;
    var warm = function () {
      if (window.requestIdleCallback) window.requestIdleCallback(window.chunkyRubyWasm.warm, { timeout: 5000 });
      else setTimeout(window.chunkyRubyWasm.warm, 2000);
    };
    if (document.readyState === "complete") warm(); else window.addEventListener("load", warm);
  }
})();
