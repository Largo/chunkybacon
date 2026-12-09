# Runs one program Spinel built (spinel/boot.js?role=run; shell/spinel.rb
# starts a worker per run and stops it when the time is up: an endless loop
# cannot be interrupted any other way). What the program prints is sent as
# it is printed.
#
# For the lesson `fluxpinel` it runs Fluxpinel instead (the interpreter on
# Spinel's runtime, html/assets/spinel/<stamp>/fluxpinel.wasm, built with
# Spinel by tools/build_spinel.rb): the source as /work/main.rb, Fluxpinel's
# and Spinel's Ruby libraries from fluxpinel-files.tar at /flux/, as
# `ruby /work/main.rb`. Fetched for each run (the browser's cache keeps
# them: a build's folder never changes).
#
#   <- up
#   -> {wasm, stdin}   <- {type: "out", fd, text} ..., {type: "done", code, ms} | {type: "crashed", error}
#   -> {flux: true, source}   <- {type: "loaded", ms, version}, then as above
module SpinelRunWorker
  # a file of the build, as JavaScript has it; a worker may wait for it
  # (synchronous XMLHttpRequest: PicoRuby's own fetch answers Ruby strings)
  def self.get(url, type)
    request = JS.global[:XMLHttpRequest].new
    request.open("GET", url, false)
    request[:responseType] = type
    request.send
    raise "#{url}: HTTP #{request[:status]}" unless request[:status] == 200

    request[:response]
  end

  # fluxpinel.wasm, compiled, and a filesystem with its libraries
  def self.fluxpinel(source)
    started = JS.global[:performance].now
    base = JS.global[:URL].new("../assets/spinel/", JS.global[:location][:href])[:href]
    manifest = get("#{base}manifest.json", "json")
    dir = JS.global[:URL].new("#{manifest[:dir]}/", base)[:href]
    wasm = JS.global[:WebAssembly][:Module].new(get("#{dir}fluxpinel.wasm", "arraybuffer"))
    fs = SpinelWasi::MemFS.new
    fs.add_tar(JS.global[:Uint8Array].new(get("#{dir}fluxpinel-files.tar", "arraybuffer")), "/flux/")
    fs.write_text("/work/main.rb", source)
    spinel = manifest[:spinel]
    post("type" => "loaded", "ms" => JS.global[:performance].now - started,
         "version" => "#{spinel[:date]} (#{spinel[:commit].to_s[0, 7]})")
    [wasm, fs]
  end

  def self.post(fields)
    message = JS.global[:Object].new
    fields.each { |key, value| message[key] = value }
    JS.global.postMessage(message)
  end

  def self.run(data)
    stream = JS.global[:Object].new
    stream[:stream] = true
    decoders = { 1 => JS.global[:TextDecoder].new, 2 => JS.global[:TextDecoder].new }
    worker = SpinelRunWorker
    sender = ->(fd) { ->(bytes) { worker.post("type" => "out", "fd" => fd, "text" => decoders[fd].decode(bytes, stream)) } }
    stdin = JS.global[:TextEncoder].new.encode(data[:stdin].to_s)
    started = JS.global[:performance].now
    begin
      if data[:flux] == true
        wasm, fs = fluxpinel(data[:source].to_s)
        args = ["ruby", "/work/main.rb"]
        started = JS.global[:performance].now   # the run alone: "loaded" had the loading
      else
        wasm = JS.global[:WebAssembly][:Module].new(data[:wasm])
        fs = SpinelWasi::MemFS.new
        args = ["main"]
      end
      result = SpinelWasi.run(wasm, args: args, fs: fs, stdin: stdin, out: sender.call(1), err: sender.call(2))
      post("type" => "done", "code" => result["code"], "ms" => JS.global[:performance].now - started)
    rescue StandardError => e
      # a trap: out of memory, the stack, unreachable code
      post("type" => "crashed", "error" => e.message.to_s)
    end
  end
end

JS.global.addEventListener("message", sync: true) { |event| SpinelRunWorker.run(event[:data]) }
SpinelRunWorker.post("type" => "up")
