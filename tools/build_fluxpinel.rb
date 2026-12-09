# Fluxpinel for the browser: the interpreter of HASUMI Hitoshi that runs on
# Spinel's runtime (matz/spinel, directory fluxpinel/), built for wasm32-wasi
# at the Spinel commit tools/spinel.json pins. Not a tool of its own:
# tools/build_spinel.rb loads this file, builds Fluxpinel after Spinel's
# runtime, and puts the two files beside spinel.wasm in
# html/assets/spinel/<stamp>/ (its stamp covers this file too):
#
#   fluxpinel.wasm        the interpreter: fluxpinel/src/main.c (one C
#                         translation unit), all of prism, Spinel's runtime
#                         archive as the page builds it (libspinel_rt.a)
#   fluxpinel-files.tar   what it reads at /flux/: lib/ (Fluxpinel's Ruby),
#                         builtins/ and packages/ (Spinel's Ruby, no tests)
#
# A native build and a wasm build:
#
# 1. native, with the host's git, cc, make and Ruby: Fluxpinel's Makefile
#    generates C its source includes - bop_gen_out.c (the wrappers of
#    Spinel's builtin methods; bop_gen, a C program) and off.flags (the
#    wrappers that do not compile or link, found by compiling them against
#    Spinel's native runtime archive: tools/bop_report.rb), prelude.inc,
#    responds.inc, gem_dirs.h (Ruby scripts). For that, Spinel's native
#    runtime archive is built (make lib/libspinel_rt.a, ~20 s). The tree is
#    a git checkout of the commit: GitHub's tarball has no fluxpinel/
#    (.gitattributes: export-ignore). Kept in .cache/spinel/fluxpinel/.
# 2. wasm, with the clang the Spinel build runs (YoWASP's, in its worker
#    processes, objects cached): main.c with the generated files, as the
#    Makefile compiles it with FFI=0 THREADS=0 (no libffi, no threads in
#    WASI), plus a few stand-ins for what WASI lacks (FX_PAGE_H,
#    TERMIOS_H, STUBS_C), linked with the page's runtime archive.
module BuildFluxpinel
  SELF = File.expand_path(__FILE__)
  # in the page's filesystem (html/spinel/run_worker.rb mounts the tar there)
  MOUNT = "/flux"

  # Source fixes, each [file, text, replacement]: skipped once the file has
  # the replacement, an error when it has neither (look again then).
  # Fluxpinel's Makefile offers THREADS=0, but at ed262c0 three places that
  # use the threaded runtime were outside #ifdef SP_THREADS (upstream bug,
  # not reported yet: docs/HANDOVER.md §6n2).
  PATCHES = [
    ["fluxpinel/src/fiber.c",
     "      /* SIGINT and SIGTERM with no trap go on to the main thread (walk.c) */\n      fx_sig_defaults_threaded();\n",
     "      /* SIGINT and SIGTERM with no trap go on to the main thread (walk.c) */\n#ifdef SP_THREADS\n      fx_sig_defaults_threaded();\n#endif\n"],
    ["fluxpinel/src/fx_tu.c",
     "static void fx_lock_slice(void) {\n",
     "#ifdef SP_THREADS\nstatic void fx_lock_slice(void) {\n"],
    ["fluxpinel/src/fx_tu.c",
     "  FX_UNLOCKED(for (int i = 0; i < 20 && SP_ATOMIC_LOAD(&fx_lock_waiters, __ATOMIC_RELAXED) >= w; i++) sp_sleep(0.0001));\n}\n",
     "  FX_UNLOCKED(for (int i = 0; i < 20 && SP_ATOMIC_LOAD(&fx_lock_waiters, __ATOMIC_RELAXED) >= w; i++) sp_sleep(0.0001));\n}\n#endif\n"],
    ["fluxpinel/src/fx_tu.c",
     "  if (SP_UNLIKELY(SP_ATOMIC_LOAD(&fx_lock_waiters, __ATOMIC_RELAXED))) fx_lock_slice();\n",
     "#ifdef SP_THREADS\n  if (SP_UNLIKELY(SP_ATOMIC_LOAD(&fx_lock_waiters, __ATOMIC_RELAXED))) fx_lock_slice();\n#endif\n"],
    ["fluxpinel/src/walk.c",
     "#ifndef FX_KERNEL\n/* SIGINT and SIGTERM with no trap, in a program with a thread.",
     "#if !defined(FX_KERNEL) && defined(SP_THREADS)\n/* SIGINT and SIGTERM with no trap, in a program with a thread."]
  ].freeze

  # force-included into main.c: POSIX constants wasi-libc does not define
  # (the calls that take them answer ENOSYS or EINVAL there)
  FX_PAGE_H = <<~C
    /* tools/build_fluxpinel.rb: what Fluxpinel needs on wasm32-wasi beyond wasi-libc */
    #ifndef FX_PAGE_H
    #define FX_PAGE_H
    #include <fcntl.h>
    #ifndef F_DUPFD
    #define F_DUPFD 0
    #endif
    #ifndef F_GETLK
    #define F_GETLK 5
    #define F_SETLK 6
    #define F_SETLKW 7
    #endif
    #ifndef F_RDLCK
    #define F_RDLCK 0
    #define F_WRLCK 1
    #define F_UNLCK 2
    #endif
    #ifndef O_NDELAY
    #define O_NDELAY O_NONBLOCK
    #endif
    #ifndef _IOC_SIZE
    #define _IOC_SIZE(nr) (((nr) >> 16) & 0x3fff)
    #endif
    #endif
  C

  # WASI has no terminals: <termios.h> for io/console's methods, which fail
  TERMIOS_H = <<~C
    /* tools/build_fluxpinel.rb: <termios.h> on wasm32-wasi (no terminals: ENOTTY) */
    #ifndef FX_PAGE_TERMIOS_H
    #define FX_PAGE_TERMIOS_H
    typedef unsigned int tcflag_t;
    typedef unsigned char cc_t;
    typedef unsigned int speed_t;
    #define NCCS 32
    struct termios { tcflag_t c_iflag, c_oflag, c_cflag, c_lflag; cc_t c_line; cc_t c_cc[NCCS]; speed_t c_ispeed, c_ospeed; };
    #define VINTR 0
    #define VQUIT 1
    #define VERASE 2
    #define VKILL 3
    #define VEOF 4
    #define VTIME 5
    #define VMIN 6
    #define ISIG 0000001
    #define ICANON 0000002
    #define ECHO 0000010
    #define ECHOE 0000020
    #define ECHOK 0000040
    #define ECHONL 0000100
    #define BRKINT 0000002
    #define OPOST 0000001
    #define ICRNL 0000400
    #define IXON 0002000
    #define ISTRIP 0000040
    #define INLCR 0000100
    #define IGNCR 0000200
    #define CSIZE 0000060
    #define CS8 0000060
    #define PARENB 0000400
    #define IEXTEN 0100000
    #define TCSANOW 0
    #define TCSADRAIN 1
    #define TCSAFLUSH 2
    int tcgetattr(int, struct termios *);
    int tcsetattr(int, int, const struct termios *);
    void cfmakeraw(struct termios *);
    #endif
  C

  # what wasi-libc does not have: terminals, crypt(3), process groups and
  # sessions, pause - each fails as on a system without it
  STUBS_C = <<~C
    /* tools/build_fluxpinel.rb: calls Fluxpinel makes that wasi-libc lacks */
    #include <errno.h>
    #include <stddef.h>
    #include <sys/types.h>
    #include <termios.h>
    int tcgetattr(int fd, struct termios *t) { (void)fd; (void)t; errno = ENOTTY; return -1; }
    int tcsetattr(int fd, int a, const struct termios *t) { (void)fd; (void)a; (void)t; errno = ENOTTY; return -1; }
    void cfmakeraw(struct termios *t) { (void)t; }
    char *crypt(const char *key, const char *salt) { (void)key; (void)salt; errno = ENOSYS; return NULL; }
    pid_t getpgid(pid_t p) { (void)p; errno = ENOSYS; return -1; }
    pid_t getpgrp(void) { return 1; }
    pid_t getsid(pid_t p) { (void)p; errno = ENOSYS; return -1; }
    pid_t setsid(void) { errno = ENOSYS; return -1; }
    int pause(void) { errno = ENOSYS; return -1; }
  C

  # the files of the native build that main.c includes (-Ifx/build)
  GENERATED = %w[bop_gen_out.c prelude.inc responds.inc gem_dirs.h off.flags].freeze

  module_function

  def sh(dir, *command)
    out = IO.popen(command, chdir: dir, err: %i[child out], &:read)
    raise "#{command.join(" ")} (in #{dir}) failed:\n#{out.lines.last(30).join}" unless $?.success?

    out
  end

  # Spinel's tree at the commit, with fluxpinel/ in it: a git checkout
  def checkout(spinel, dir)
    have = File.directory?(File.join(dir, ".git")) && IO.popen(%w[git rev-parse HEAD], chdir: dir, err: File::NULL, &:read).strip
    return if have == spinel["commit"]

    FileUtils.rm_rf(dir)
    FileUtils.mkdir_p(dir)
    puts "fetching #{spinel["repo"]} #{spinel["commit"][0, 7]} with git (the tarball has no fluxpinel/)"
    sh(dir, "git", "init", "-q")
    sh(dir, "git", "fetch", "-q", "--depth", "1", "https://github.com/#{spinel["repo"]}", spinel["commit"])
    sh(dir, "git", "checkout", "-q", "FETCH_HEAD")
  end

  def patch(dir)
    PATCHES.each do |path, text, replacement|
      file = File.join(dir, path)
      body = File.read(file)
      next if body.include?(replacement)
      raise "build_fluxpinel.rb: the patch for #{path} no longer applies - Fluxpinel changed there, look again" unless body.include?(text)

      File.write(file, body.sub(text, replacement))
    end
  end

  # 1. the native build: the files Fluxpinel's Makefile generates, and the
  # flags of Spinel's engine constants (RUBY_VERSION ...)
  def native(spinel, jobs)
    dir = File.join(BuildSpinel::CACHE, "fluxpinel", "spinel")
    checkout(spinel, dir)
    patch(dir)
    build = File.join(dir, "fluxpinel", "build")
    key = Digest::SHA256.hexdigest(JSON.generate([spinel["commit"], PATCHES]))
    marker = File.join(build, "page.key")
    unless File.exist?(marker) && File.read(marker) == key && GENERATED.all? { |f| File.exist?(File.join(build, f)) }
      puts "native build: Spinel's runtime archive, then Fluxpinel's generated C (cc, make, Ruby)"
      sh(dir, "make", "-j#{jobs}", "lib/libspinel_rt.a")
      sh(File.join(dir, "fluxpinel"), "make", "FFI=0", "THREADS=0", *GENERATED.map { |f| "build/#{f}" })
      File.write(marker, key)
    end
    engine = sh(File.join(dir, "fluxpinel"), RbConfig.ruby, "tools/engine_flags.rb", dir).strip
    { "dir" => dir, "engine" => engine.scan(/-D(\w+)='"(.*?)"'/).map { |name, value| %(-D#{name}="#{value}") },
      "off" => File.read(File.join(build, "off.flags")).split,
      "version" => File.read(File.join(dir, "fluxpinel", "VERSION")).strip }
  end

  # 2. the wasm build. root: the tree the Spinel build's clang sees as "/",
  # with libspinel_rt.a and prism's sources in it. Answers the jobs (to be
  # run, cached like Spinel's) and the link, and the tar's entries.
  def jobs(pins, native, root, cache_key)
    dir = native["dir"]
    fx = File.join(root, "fx")
    FileUtils.rm_rf(fx)
    files = {}
    Dir[File.join(dir, "fluxpinel", "src", "*")].sort.each do |path|
      files["fx/src/#{File.basename(path)}"] = File.binread(path) if File.file?(path)
    end
    (GENERATED - %w[off.flags]).each { |name| files["fx/build/#{name}"] = File.binread(File.join(dir, "fluxpinel", "build", name)) }
    files["fx/shim/fx_page.h"] = FX_PAGE_H
    files["fx/shim/termios.h"] = TERMIOS_H
    files["fx/page_stubs.c"] = STUBS_C
    files.each { |path, body| BuildSpinel.write_file(File.join(root, path), body) }
    FileUtils.mkdir_p([File.join(fx, "prism")])

    commit = pins["spinel"]["commit"]
    # the Makefile's BASE_CFLAGS with FFI=0 THREADS=0, INT_OVERFLOW=PROMOTE
    # (an Integer that overflows becomes a Bignum, as in CRuby), the
    # library directories at /flux, no build kit (no FX_KIT_CONF: xpin says
    # so; there is no cc in the page)
    defines = ["-DSP_ONE_STRING", %(-DFX_PACKAGES_DIR="#{MOUNT}/packages"), %(-DFX_BUILTINS_DIR="#{MOUNT}/builtins"),
               %(-DFX_LIB_DIR="#{MOUNT}/lib"), "-DFX_FFI=0", %(-DFX_VERSION="#{native["version"]}"),
               %(-DFX_SPINEL_REV="#{commit[0, 9]}"), "-DSP_INT_OVERFLOW_MODE_PROMOTE"] + native["engine"]
    spinel_rt_h = File.read(File.join(root, "lib", "spinel_rt.h"))
    defines << "-DFX_HOOK_LIB" if spinel_rt_h.include?("sp_user_coerce_hook_lib")
    defines << "-DFX_EXT_KW" if File.read(File.join(dir, "src", "codegen.c")).include?("sp_ext_send_kw")
    defines += native["off"]
    w = BuildSpinel::WASI
    units = [
      ["fx/src/main.c", "fx/main.o",
       %w[-O2 -std=gnu11 -Wno-all -Wno-unknown-warning-option] + BuildSpinel::FP + BuildSpinel::PAGE_INCLUDE +
         %w[-include fx/shim/fx_page.h -Wno-int-conversion] + defines +
         %w[-Ifx/shim -Ifx/src -Ifx/build -Ilib/wasi -Ilib -Ilib/regexp -Ilib/regexp/shim -Ivendor/prism/include]],
      ["fx/page_stubs.c", "fx/page_stubs.o", %w[-O2 -Ifx/shim]]
    ]
    # all of prism: Fluxpinel uses parts the page's Spinel leaves out
    prism = Dir[File.join(root, "vendor/prism/src/{,util/}*.c")].sort.map do |src|
      rel = src.delete_prefix("#{root}/")
      obj = "fx/prism/#{rel.delete_prefix("vendor/prism/src/").tr("/", "_").sub(/\.c\z/, ".o")}"
      units << [rel, obj, %w[-O2] + BuildSpinel::FP + %w[-Ivendor/prism/include -Ivendor/prism/src]]
      obj
    end
    # main.c includes every file of fx/: its object depends on all of them
    tu = Digest::SHA256.new
    files.sort.each { |path, body| tu << path << "\0" << body.b }
    tu << spinel_rt_h
    jobs = units.map do |src, obj, flags|
      args = ["clang"] + w + flags + ["-c", src, "-o", obj]
      digest = Digest::SHA256.new << JSON.generate([cache_key, args, BuildSpinel::PAGE_H, FX_PAGE_H, TERMIOS_H])
      digest << (src == "fx/src/main.c" ? tu.hexdigest : File.binread(File.join(root, src)))
      { "label" => src, "tool" => "clang", "args" => args, "object" => obj,
        "cache" => File.join(BuildSpinel::CACHE, "objects", "fx-#{digest.hexdigest[0, 24]}.o") }
    end
    link = { "label" => "link fluxpinel.wasm", "tool" => "clang",
             "args" => ["clang"] + w + %w[fx/main.o fx/page_stubs.o libspinel_rt.a] + prism + %w[-lm] + BuildSpinel::WASI_LIBS +
                       %w[-Wl,-z,stack-size=8388608 -Wl,--strip-all -Wl,--fatal-warnings -o fx/fluxpinel.wasm] }
    [jobs, link]
  end

  # what fluxpinel.wasm reads at /flux/: Fluxpinel's lib/, Spinel's
  # builtins/ and the Ruby of its packages (no tests; a package that needs
  # its C - json, openssl, sqlite3 ... - fails to load: no FFI here)
  def tar_entries(native)
    dir = native["dir"]
    entries = []
    Dir.chdir(dir) do
      Dir["fluxpinel/lib/**/*.rb"].sort.each { |path| entries << [path.delete_prefix("fluxpinel/"), File.binread(path)] }
      Dir["builtins/*.rb"].sort.each { |path| entries << [path, File.binread(path)] }
      Dir["packages/*/**/*.rb"].sort.each do |path|
        entries << [path, File.binread(path)] unless path.match?(%r{\Apackages/[^/]+/test/})
      end
      entries << ["LICENSE-fluxpinel", File.binread("fluxpinel/LICENSE")]
    end
    entries
  end
end
