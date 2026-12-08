// The TruffleRuby lesson's worker (docs/HANDOVER.md §6z), a module Worker
// started by truffleruby_lab.js. It boots unkernel - Linux compiled to
// WebAssembly, running aarch64 programs - with the TruffleRuby image
// (assets/truffleruby/truffleruby.erofs: TruffleRuby's native standalone for
// linux-aarch64 plus the glibc it needs, read by range requests as Linux
// asks for blocks) as its disk, and starts truffleruby_kernel.rb there: one
// TruffleRuby process for all the lesson's cells.
//
// From the page: {id, kind: "run", code, earlier: [code, ...], probe},
// {id, kind: "fresh"}, {kind: "interrupt"} (Ctrl-C for the cell that runs).
// To the page: {progress: "download", done, total}, {progress: "boot"},
// {ready: true, version}, {failed: message} (no id: the boot failed), and
// per request {id, status, output, inspect, errorClass, line, message,
// probe, earlierFailed: [i, ...], cellMs}.
const BASE = new URL("assets/truffleruby/", self.location.href);
const GLIBC = "/tr/glibc";
// up to 4 CPUs where the page may share memory: TruffleRuby's threads
// (and its JIT compiler's) then really run in parallel
const CPUS = self.crossOriginIsolated && typeof SharedArrayBuffer === "function"
  ? Math.max(1, Math.min(4, (navigator.hardwareConcurrency || 2) - 1)) : 1;
// CRuby (the comparison's) lives at /usr/local: its libruby and the
// libraries its extensions load (deps/) after the shared glibc
const ENV = { LD_LIBRARY_PATH: `${GLIBC}:/usr/local/lib:/usr/local/deps`, LOCPATH: `${GLIBC}/locale`, LANG: "C.UTF-8",
              HOME: "/root", PATH: "/tr/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin" };

let manifest = null;
let done = 0;
const realFetch = self.fetch.bind(self);
// what came over the wire so far, for the page's progress bar (the disk is
// read by many small range requests; the kernel is one big file)
self.fetch = async (input, init) => {
  const response = await realFetch(input, init);
  if (!response.body) return response;
  const counted = response.body.pipeThrough(new TransformStream({
    transform(chunk, controller) {
      done += chunk.byteLength;
      if (!ready && manifest) postMessage({ progress: "download", done, total: manifest.boot_bytes });
      controller.enqueue(chunk);
    }
  }));
  return new Response(counted, { status: response.status, statusText: response.statusText, headers: response.headers });
};

let ready = false;
let vm = null;
let server = null;
let reader = null;
let buffer = new Uint8Array(0);
const encoder = new TextEncoder();
const decoder = new TextDecoder();
const queue = [];
let busy = false;

function concat(a, b) {
  const out = new Uint8Array(a.length + b.length);
  out.set(a, 0);
  out.set(b, a.length);
  return out;
}

async function fill() {
  const { value, done: end } = await reader.read();
  if (end) throw new Error("TruffleRuby ended");
  buffer = concat(buffer, value);
}

async function line() {
  for (;;) {
    const nl = buffer.indexOf(10);
    if (nl >= 0) {
      const text = decoder.decode(buffer.subarray(0, nl));
      buffer = buffer.slice(nl + 1);
      return text;
    }
    await fill();
  }
}

async function bytes(n) {
  while (buffer.length < n) await fill();
  const out = buffer.slice(0, n);
  buffer = buffer.slice(n);
  return out;
}

// one answer: "<key> <size>\n<bytes>" fields up to "END"; a "live" field
// (show_live, while the cell runs) goes to the page at once
async function answer(id) {
  const fields = {};
  for (;;) {
    const head = await line();
    if (head === "END") return fields;
    const space = head.lastIndexOf(" ");
    const key = head.slice(0, space);
    const value = decoder.decode(await bytes(Number(head.slice(space + 1))));
    if (key === "live") postMessage({ id, live: value });
    else if (key === "begin") postMessage({ id, begin: true });
    else fields[key] = value;
  }
}

function block(text) {
  const b = encoder.encode(text);
  return concat(encoder.encode(`${b.length}\n`), b);
}

async function send(parts) {
  const writer = server.stdin.getWriter();
  try {
    for (const part of parts) await writer.write(part);
  } finally {
    writer.releaseLock();
  }
}

async function boot() {
  // the versioned names of the kernel and the image (tools/vendor_truffleruby.rb)
  const got = await realFetch(new URL("MANIFEST.json", BASE), { cache: "no-cache" });
  if (!got.ok) throw new Error(`assets/truffleruby/MANIFEST.json: HTTP ${got.status}`);
  manifest = await got.json();
  postMessage({ progress: "download", done: 0, total: manifest.boot_bytes });
  const { createKernel, openHttpDisk, checkSupport } = await import(new URL(`${manifest.unkernel_dir}/web.mjs`, BASE).href);
  const support = await checkSupport();
  if (!support.ok) throw new Error(support.problems.join("; "));
  vm = await createKernel({
    // TruffleRuby's image, and CRuby's for the comparison (read only when used)
    disks: [await openHttpDisk(new URL(manifest.image, BASE).href, { persist: false })]
      .concat(manifest.cruby_image ? [await openHttpDisk(new URL(manifest.cruby_image, BASE).href, { persist: false })] : []),
    memoryMiB: 1024,
    network: false,
    // several CPUs (unkernel's SMP kernel, one thread each) need shared
    // memory, i.e. a cross-origin isolated page; otherwise one CPU
    cpus: CPUS
  });
  vm.onOutput(() => {});
  const setup = await vm.exec("sh", ["-c",
    "mkdir -p /tr /lib /usr/local && mount -t erofs -o ro /dev/wda /tr && " +
    (manifest.cruby_image ? "mount -t erofs -o ro /dev/wdb /usr/local && " : "") +
    `ln -sf ${GLIBC}/ld-linux-aarch64.so.1 /lib/ld-linux-aarch64.so.1 && mkdir -p /root && cat > /root/kernel.rb`],
    { input: await (await realFetch(new URL("truffleruby_kernel.rb", self.location.href), { cache: "no-cache" })).text() });
  if (setup.exitCode !== 0) throw new Error(`setup: ${setup.stderr || setup.stdout}`);
  await startServer();
}

// (again after TruffleRuby ended: then the page's status line stays "ready")
async function startServer(again = false) {
  if (!again) postMessage({ progress: "boot" });
  buffer = new Uint8Array(0);
  server = await vm.spawn("/tr/bin/truffleruby", ["/root/kernel.rb"], { pty: false, cwd: "/root", env: ENV });
  server.stderr.cancel();
  reader = server.stdout.getReader();
  const hello = await answer();
  if (!hello.ready) throw new Error("no READY from TruffleRuby");
  return hello.ready;
}

async function handle(msg) {
  if (msg.kind === "fresh") {
    await send([encoder.encode("FRESH\n")]);
    await answer();
    return { id: msg.id, status: "fresh" };
  }
  const earlier = msg.earlier || [];
  const lang = /^[a-z]{2}$/.test(msg.lang || "") ? ` ${msg.lang}` : "";
  await send([encoder.encode(`RUN ${earlier.length}${lang}\n`), ...earlier.map(block), block(msg.code), block(msg.probe || "")]);
  const f = await answer(msg.id);
  return {
    id: msg.id, status: f.status, output: f.output || "", inspect: f.inspect || "",
    errorClass: f.errorClass || "", line: Number(f.line) || 0, message: f.message || "",
    probe: f.probe === undefined ? null : f.probe,
    earlierFailed: (f.earlierFailed || "").split(",").filter(Boolean).map(Number),
    cellMs: Number(f.cellMs) || 0,
    phase: f.phase || ""
  };
}

async function pump() {
  if (busy || !ready) return;
  busy = true;
  while (queue.length) {
    const msg = queue.shift();
    try {
      postMessage(await handle(msg));
    } catch (e) {
      // TruffleRuby itself ended (killed, out of memory): a new one, the
      // variables are gone
      postMessage({ id: msg.id, status: "ended", message: String((e && e.message) || e), output: "" });
      try { await startServer(true); } catch (e2) { postMessage({ failed: String((e2 && e2.message) || e2) }); }
    }
  }
  busy = false;
}

self.onmessage = (event) => {
  const msg = event.data;
  if (msg.kind === "interrupt") {
    if (server && busy) server.kill("SIGINT");
    return;
  }
  queue.push(msg);
  pump();
};

(async () => {
  try {
    const t0 = performance.now();
    await boot();
    ready = true;
    const probe = await handle({ id: 0, kind: "run", code: "RUBY_DESCRIPTION", earlier: [], probe: "" });
    postMessage({ ready: true, version: JSON.parse(probe.inspect || "\"\""), bootMs: performance.now() - t0, bytes: done,
                 cpus: (vm.stats && vm.stats().cpus) || CPUS });
    pump();
  } catch (e) {
    postMessage({ failed: String((e && e.message) || e) });
  }
})();
