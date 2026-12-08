# Puts the TruffleRuby lesson's runtime into html/assets/truffleruby/
# (docs/HANDOVER.md §6z; "engine": "truffleruby", html/truffleruby_lab.js,
# html/truffleruby_worker.js): unkernel - Linux 7 compiled to WebAssembly,
# which runs aarch64 Linux programs - and truffleruby.erofs, the disk it
# reads: TruffleRuby's native standalone for linux-aarch64 plus the glibc
# it needs (Debian's packages). About 100 MB on disk, not in git
# (.gitignore), like html/assets/ironruby/. The disk is read lazily by
# range requests, so a learner downloads only what TruffleRuby touches
# (about 60 MB for its start).
#
#   ruby tools/vendor_truffleruby.rb           fetch what tools/truffleruby.json
#        pins (into .cache/truffleruby/, checked by SHA-256), build the disk
#        image there once, put it all in place - a no-op while current; what
#        tools/after_deploy.sh runs
#   ruby tools/vendor_truffleruby.rb --check   are the files in place the pinned ones?
#   ruby tools/vendor_truffleruby.rb --pin     after a change to the pins: build,
#        then write the image's SHA-256 into tools/truffleruby.json
#   ruby tools/vendor_truffleruby.rb --harness the x86_64 TruffleRuby that
#        test/check_harness.rb runs the lesson on (.cache/truffleruby/harness/)
#
# The image is reproducible (mkfs.erofs -T0 --all-root and a fixed UUID):
# the same inputs give the same bytes, so the pinned SHA-256 catches any
# difference. Needs mkfs.erofs (erofs-utils), tar and dpkg-deb or ar.
#
# Never on the 1-core server behind letsruby.com: the deploy hook on the
# Hetzner box runs this and copies html/assets/truffleruby/ over.
require "json"
require "digest"
require "fileutils"
require "open-uri"
require "tmpdir"
require "zlib"

ROOT = File.expand_path("..", __dir__)
PIN_FILE = File.join(__dir__, "truffleruby.json")
PIN = JSON.parse(File.read(PIN_FILE))
TARGET = File.join(ROOT, "html/assets/truffleruby")
CACHE = File.join(ROOT, ".cache/truffleruby")
IMAGE = File.join(CACHE, "truffleruby.erofs")
CRUBY_IMAGE = File.join(CACHE, "cruby.erofs")
RECORD = File.join(TARGET, "TRUFFLERUBY_VERSION.txt")

def sha256(path) = Digest::SHA256.file(path).hexdigest

def sh(*cmd, **opts)
  system(*cmd, exception: true, **opts)
end

# a pinned download, from the cache or the net
def fetch(url, sha, name)
  path = File.join(CACHE, name)
  unless File.file?(path) && sha256(path) == sha
    FileUtils.mkdir_p(CACHE)
    puts "  fetching #{url}"
    URI.open(url, "rb") { |io| File.binwrite("#{path}.part", io.read) }
    File.rename("#{path}.part", path)
  end
  digest = sha256(path)
  abort "#{path}: SHA-256 #{digest} is not tools/truffleruby.json's #{sha}" unless digest == sha
  path
end

def extract_deb(deb, into)
  if system("which dpkg-deb > /dev/null 2>&1")
    sh("dpkg-deb", "-x", deb, into)
  else
    Dir.mktmpdir do |tmp|
      Dir.chdir(tmp) { sh("ar", "x", deb) }
      data = Dir[File.join(tmp, "data.tar.*")].first or abort "#{deb}: no data.tar"
      sh("tar", "-xf", data, "-C", into)
    end
  end
end

def tarball
  tr = PIN["truffleruby"]
  fetch(tr["url"], tr["sha256"], File.basename(tr["url"]))
end

def build_image
  tr = PIN["truffleruby"]
  glibc = PIN["glibc"]
  abort "mkfs.erofs not found (apt-get install erofs-utils)" unless system("which mkfs.erofs > /dev/null 2>&1")
  Dir.mktmpdir("truffleruby-image") do |tmp|
    sh("tar", "-xzf", tarball, "-C", tmp)
    root = File.join(tmp, tr["dir"])
    tr["drop"].each { |name| FileUtils.rm_rf(File.join(root, name)) }
    debs = File.join(tmp, "debs")
    FileUtils.mkdir_p(debs)
    glibc["debs"].each { |name, deb| extract_deb(fetch(deb["url"], deb["sha256"], "#{name}.deb"), debs) }
    libdir = File.join(root, "glibc")
    FileUtils.mkdir_p(File.join(libdir, "locale"))
    glibc["libs"].each do |lib|
      found = [File.join(debs, "usr/lib/aarch64-linux-gnu", lib), File.join(debs, "usr/lib", lib)].find { |p| File.exist?(p) }
      abort "#{lib}: not in the Debian packages" unless found
      FileUtils.cp(File.realpath(found), File.join(libdir, lib))
    end
    FileUtils.cp_r(File.join(debs, "usr/lib/locale", glibc["locale"]), File.join(libdir, "locale"))
    glibc["debs"].each_key do |name|
      copyright = File.join(debs, "usr/share/doc", name, "copyright")
      FileUtils.cp(copyright, File.join(libdir, "#{name}.copyright")) if File.file?(copyright)
    end
    FileUtils.rm_f("#{IMAGE}.part")
    sh("mkfs.erofs", "--quiet", *PIN["image"]["mkfs"], "#{IMAGE}.part", root, err: File::NULL)
    File.rename("#{IMAGE}.part", IMAGE)
  end
  puts "  built #{IMAGE} (#{File.size(IMAGE) / 1_048_576} MB)"
end

# CRuby for the comparison (tools/truffleruby.json "cruby"): /usr/local of
# the pinned arm64 Docker image and the libraries its extensions load, as an
# erofs image mounted at /usr/local in the guest. Needs docker (it only
# pulls and exports; nothing runs on arm64).
def build_cruby_image
  cr = PIN["cruby"]
  abort "docker not found" unless system("which docker > /dev/null 2>&1")
  Dir.mktmpdir("cruby-image") do |tmp|
    sh("docker", "pull", "-q", "--platform", "linux/arm64", cr["docker_image"], out: File::NULL)
    cid = IO.popen(["docker", "create", "--platform", "linux/arm64", cr["docker_image"]], &:read).strip
    begin
      export = File.join(tmp, "export")
      FileUtils.mkdir_p(export)
      sh("sh", "-c", "docker export #{cid} | tar -x -C #{export} usr/local usr/lib/aarch64-linux-gnu usr/share/doc 2>/dev/null; true")
    ensure
      system("docker", "rm", cid, out: File::NULL)
    end
    root = File.join(export, "usr/local")
    deps = File.join(root, "deps")
    FileUtils.mkdir_p(deps)
    cr["libs"].each do |lib|
      path = File.join(export, "usr/lib/aarch64-linux-gnu", lib)
      abort "#{lib}: not in #{cr["docker_image"]}" unless File.exist?(path)
      FileUtils.cp(File.realpath(path), File.join(deps, lib))
    end
    cr["docs"].each do |pkg|
      copyright = File.join(export, "usr/share/doc", pkg, "copyright")
      FileUtils.cp(copyright, File.join(deps, "#{pkg}.copyright")) if File.file?(copyright)
    end
    FileUtils.rm_f("#{CRUBY_IMAGE}.part")
    sh("mkfs.erofs", "--quiet", *cr["mkfs"], "#{CRUBY_IMAGE}.part", root, err: File::NULL)
    File.rename("#{CRUBY_IMAGE}.part", CRUBY_IMAGE)
  end
  puts "  built #{CRUBY_IMAGE} (#{File.size(CRUBY_IMAGE) / 1_048_576} MB)"
end

def cruby_image
  want = PIN["cruby"]["sha256"]
  build_cruby_image unless File.file?(CRUBY_IMAGE) && (want.nil? || sha256(CRUBY_IMAGE) == want)
  digest = sha256(CRUBY_IMAGE)
  if want.nil?
    abort "#{CRUBY_IMAGE}: SHA-256 #{digest}; no pin yet - run with --pin" unless ARGV.include?("--pin")
  elsif digest != want && !ARGV.include?("--pin")
    abort "#{CRUBY_IMAGE}: SHA-256 #{digest} is not tools/truffleruby.json's #{want} (--pin after checking)"
  end
  CRUBY_IMAGE
end

def image
  want = PIN["image"]["sha256"]
  build_image unless File.file?(IMAGE) && (want.nil? || sha256(IMAGE) == want)
  digest = sha256(IMAGE)
  if want.nil?
    abort "#{IMAGE}: SHA-256 #{digest}; no pin yet - run with --pin" unless ARGV.include?("--pin")
  elsif digest != want && !ARGV.include?("--pin")
    abort "#{IMAGE}: SHA-256 #{digest} is not tools/truffleruby.json's #{want} (another mkfs.erofs? --pin after checking)"
  end
  IMAGE
end

def unkernel_dist
  uk = PIN["unkernel"]
  tgz = fetch(uk["url"], uk["sha256"], File.basename(uk["url"]))
  dir = File.join(CACHE, "unkernel-#{uk["version"]}")
  unless File.directory?(File.join(dir, "package/dist"))
    FileUtils.rm_rf(dir)
    FileUtils.mkdir_p(dir)
    sh("tar", "-xzf", tgz, "-C", dir)
  end
  File.join(dir, "package")
end

# what goes into html/assets/truffleruby/unkernel/: the browser's side of the SDK
def unkernel_files(package)
  Dir.chdir(File.join(package, "dist")) do
    Dir["**/*"].select { |f| File.file?(f) }
               .reject { |f| f.end_with?(".d.mts") || f.match?(%r{\A(node|cli)\.mjs\z|_chunks/(node|cli-imports)\.mjs\z}) }
               .sort
  end
end

# versioned names: they never change, so nginx lets browsers keep them for
# good (a cached half of an old image must never meet blocks of a new one);
# MANIFEST.json, revalidated every time, names them
def unkernel_dir = "unkernel-#{PIN["unkernel"]["version"]}"
def image_name = "truffleruby-#{PIN["image"]["sha256"].to_s[0, 16]}.erofs"
def cruby_name = "cruby-#{PIN["cruby"]["sha256"].to_s[0, 16]}.erofs"

def record_text
  "truffleruby=#{PIN["truffleruby"]["version"]}\nunkernel=#{PIN["unkernel"]["version"]}\nimage=#{PIN["image"]["sha256"]}\n" \
    "cruby=#{PIN["cruby"]["version"]} #{PIN["cruby"]["sha256"]}\n"
end

def current?
  File.file?(RECORD) && File.read(RECORD) == record_text &&
    File.file?(File.join(TARGET, image_name)) && File.file?(File.join(TARGET, unkernel_dir, "web.mjs")) &&
    File.file?(File.join(TARGET, cruby_name)) &&
    File.file?(File.join(TARGET, "MANIFEST.json"))
end

if ARGV.include?("--harness")
  h = PIN["harness"]
  dir = File.join(CACHE, "harness")
  bin = File.join(dir, h["dir"], "bin/truffleruby")
  unless File.executable?(bin)
    FileUtils.mkdir_p(dir)
    sh("tar", "-xzf", fetch(h["url"], h["sha256"], File.basename(h["url"])), "-C", dir)
  end
  puts bin
  exit 0
end

if ARGV.include?("--check")
  if current? && sha256(File.join(TARGET, image_name)) == PIN["image"]["sha256"]
    puts "current html/assets/truffleruby/ (TruffleRuby #{PIN["truffleruby"]["version"]}, unkernel #{PIN["unkernel"]["version"]})"
    exit 0
  end
  puts "html/assets/truffleruby/ is missing or not the pinned one"
  exit 1
end

if current? && !ARGV.include?("--pin")
  puts "current html/assets/truffleruby/"
  exit 0
end

img = image
crimg = cruby_image
if ARGV.include?("--pin")
  PIN["image"]["sha256"] = sha256(img)
  PIN["cruby"]["sha256"] = sha256(crimg)
  File.write(PIN_FILE, "#{JSON.pretty_generate(PIN)}\n")
  puts "pinned truffleruby.erofs #{PIN["image"]["sha256"]} and cruby.erofs #{PIN["cruby"]["sha256"]} in tools/truffleruby.json"
end
package = unkernel_dist

staging = "#{TARGET}.new"
FileUtils.rm_rf(staging)
FileUtils.mkdir_p(staging)
unkernel_files(package).each do |name|
  dest = File.join(staging, unkernel_dir, name)
  FileUtils.mkdir_p(File.dirname(dest))
  FileUtils.cp(File.join(package, "dist", name), dest)
  # nginx's gzip_static: the kernel goes from 13 to 4 MB over the wire
  if name.end_with?(".wasm", ".mjs")
    Zlib::GzipWriter.open("#{dest}.gz", Zlib::BEST_COMPRESSION) { |gz| gz.write(File.binread(dest)) }
  end
end
# not compressed: the worker reads it by range requests (zstd inside already)
FileUtils.cp(img, File.join(staging, image_name))
FileUtils.cp(crimg, File.join(staging, cruby_name))

licenses = File.join(staging, "licenses")
FileUtils.mkdir_p(licenses)
%w[LICENSE LICENSE-MIT THIRD-PARTY.md].each do |name|
  FileUtils.cp(File.join(package, name), File.join(licenses, "unkernel-#{name}")) if File.file?(File.join(package, name))
end
Dir.mktmpdir do |tmp|
  dir = PIN["truffleruby"]["dir"]
  # Oracle GraalVM edition: GraalVM Free Terms and Conditions (GRAALVM_LICENSE.txt);
  # its notices must stay with it (the image keeps doc/legal too)
  names = %w[LICENCE.md 3rd_party_licenses.txt GRAALVM_LICENSE.txt GRAALVM_license-information-user-manual.zip]
  system("tar", "-xzf", tarball, "-C", tmp, *names.map { |n| "#{dir}/#{n}" }, err: File::NULL)
  names.each do |name|
    path = File.join(tmp, dir, name)
    FileUtils.cp(path, File.join(licenses, "truffleruby-#{name}")) if File.file?(path)
  end
end

File.write(File.join(staging, "MANIFEST.json"), "#{JSON.pretty_generate(
  "truffleruby" => PIN["truffleruby"]["version"],
  "unkernel" => PIN["unkernel"]["version"],
  "image_sha256" => PIN["image"]["sha256"],
  "unkernel_dir" => unkernel_dir,
  "image" => image_name,
  "cruby" => PIN["cruby"]["version"],
  "cruby_image" => cruby_name,
  # what a learner downloads before the first answer (measured, test/truffleruby_test.mjs): the progress bar's 100 %
  "boot_bytes" => PIN["image"]["boot_bytes"] || 62_000_000
)}\n")
File.write(File.join(staging, "NOTICE.md"), <<~MD)
  # The TruffleRuby lesson's runtime

  - **unkernel** #{PIN["unkernel"]["version"]} (`#{unkernel_dir}/`): the Linux kernel
    compiled to WebAssembly (GPL-2.0) and its JavaScript SDK (MIT).
    Source: https://github.com/pithings/unkernel - npm package `unkernel`.
    Licenses: `licenses/unkernel-*`.
  - **TruffleRuby** #{PIN["truffleruby"]["version"]}, the Oracle GraalVM edition, native
    standalone for linux-aarch64 (`#{image_name}`, mounted at `/tr` in the
    guest), redistributed unmodified and free of charge under the GraalVM
    Free Terms and Conditions (`licenses/truffleruby-GRAALVM_LICENSE.txt`);
    TruffleRuby itself is EPL-2.0 / GPL-2.0 / LGPL-2.1 (`licenses/truffleruby-LICENCE.md`,
    third-party notices in `licenses/truffleruby-3rd_party_licenses.txt` and in the
    image under `/tr/doc/legal`). Source of TruffleRuby:
    https://github.com/truffleruby/truffleruby.
  - **glibc, libgcc, zlib** from Debian 13 (`/tr/glibc` in the image):
    #{PIN["glibc"]["debs"].map { |n, d| "#{n} #{d["version"]}" }.join(", ")}.
    Their copyright files are in the image next to the libraries; sources:
    https://snapshot.debian.org/package/glibc/, .../gcc-14/, .../zlib/.
  - **CRuby** #{PIN["cruby"]["version"]} (`#{cruby_name}`, mounted at `/usr/local`):
    `/usr/local` of the official Docker image `#{PIN["cruby"]["docker_image"]}`
    (Ruby license / BSD-2-Clause; https://www.ruby-lang.org/, source:
    https://github.com/ruby/ruby), and the Debian 13 libraries its
    extensions load (#{PIN["cruby"]["libs"].join(", ")}), their copyright
    files next to them in `deps/`.
MD
File.write(File.join(staging, "TRUFFLERUBY_VERSION.txt"), record_text)

FileUtils.rm_rf("#{TARGET}.old")
FileUtils.mv(TARGET, "#{TARGET}.old") if File.directory?(TARGET)
FileUtils.mv(staging, TARGET)
FileUtils.rm_rf("#{TARGET}.old")
puts "html/assets/truffleruby/: TruffleRuby #{PIN["truffleruby"]["version"]} on unkernel #{PIN["unkernel"]["version"]}"
