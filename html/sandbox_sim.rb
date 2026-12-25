# SandboxSim: teaching simulations for things the wasm sandbox cannot do
# for real - a virtual filesystem behind the File/Dir API and simulated
# time/threads. Environment-agnostic (browser + offline test harness);
# only the Thread replacement is browser-only.

# ---------------------------------------------------------------------------
# Virtual filesystem. Relative paths ("notizen.txt", "projekte/a.csv") live
# in an in-memory store; absolute paths ("/...") pass through to the real
# File/Dir so the host application and gems keep working.
module SandboxFS
  DEMO_FILES = {
    "notizen.txt" => "Speck kaufen! / buy bacon!\nKoans üben / practice koans\n",
    "beispiel.csv" => "projekt,stunden\nProjectX,3.5\nIntern,2.0\n",
    "projekte/readme.txt" => "Ein Ordner! Dateien mit / im Namen liegen in Unterordnern.\nA folder! Files with / in the name live in subfolders.\n"
  }.freeze

  class << self
    def store
      @store ||= {}
    end

    def reset!
      store.clear
      DEMO_FILES.each { |k, v| store[k] = v.dup }
    end

    # "C:/..." counts as absolute too, for the offline harness on Windows
    def virtual?(path)
      !(path.to_s.start_with?("/") || File.absolute_path?(path.to_s))
    end

    # "./notizen.txt" is "notizen.txt", as on a disk - File.join(__dir__, name)
    # makes the first, since __dir__ of a cell is "."
    def key(path)
      path.to_s.sub(%r{\A(?:\./)+}, "")
    end

    def write(path, content)
      store[key(path)] = content.to_s
      FileWatch.written_virtual << key(path) if defined?(FileWatch)
      content.to_s.bytesize
    end

    def read(path)
      store.fetch(key(path)) { raise Errno::ENOENT.new(path.to_s) }
    end

    def exist?(path)
      store.key?(key(path))
    end

    def delete(path)
      store.delete(key(path)) { raise Errno::ENOENT.new(path.to_s) }
      1
    end

    # "./*.txt" finds "x.txt" and answers "./x.txt", as Dir.glob on a disk
    def glob(pattern)
      prefix = pattern.to_s[%r{\A(?:\./)+}].to_s
      bare = key(pattern)
      store.keys.select { |k| File.fnmatch(bare, k, File::FNM_PATHNAME) }.sort.map { |k| prefix + k }
    end
  end
end

class File
  class << self
    alias_method :sandbox_orig_read, :read
    alias_method :sandbox_orig_write, :write
    alias_method :sandbox_orig_exist?, :exist?
    alias_method :sandbox_orig_delete, :delete
    alias_method :sandbox_orig_readlines, :readlines
    alias_method :sandbox_orig_foreach, :foreach

    # A relative path is the virtual store's - unless only the real working
    # directory has it: File.binwrite and File.open, what gems write with,
    # land there, and a gem may ask File.exist? before File.binread
    # (PureJPEG.read does).
    def read(path, *args, **kw)
      sandboxed?(path) ? SandboxFS.read(path) : sandbox_orig_read(path, *args, **kw)
    end

    def write(path, content, *args, **kw)
      return sandbox_orig_write(path, content, *args, **kw) unless SandboxFS.virtual?(path)

      # mode: "a" appends, as on a disk (File::APPEND as an Integer too)
      mode = kw[:mode]
      append = mode.is_a?(Integer) ? mode.anybits?(File::APPEND) : mode.to_s.start_with?("a")
      if append && SandboxFS.exist?(path)
        SandboxFS.write(path, SandboxFS.read(path) + content.to_s)
        content.to_s.bytesize
      else
        SandboxFS.write(path, content)
      end
    end

    def readlines(path, *args, **kw)
      return sandbox_orig_readlines(path, *args, **kw) unless path.is_a?(String) && sandboxed?(path)

      SandboxFS.read(path).each_line(*args, chomp: kw.fetch(:chomp, false)).to_a
    end

    def foreach(path, *args, **kw, &block)
      return sandbox_orig_foreach(path, *args, **kw, &block) unless path.is_a?(String) && sandboxed?(path)
      return enum_for(:foreach, path, *args, **kw) unless block

      SandboxFS.read(path).each_line(*args, chomp: kw.fetch(:chomp, false), &block)
      nil
    end

    def exist?(path)
      sandboxed?(path) ? SandboxFS.exist?(path) : sandbox_orig_exist?(path)
    end

    def delete(*paths)
      return sandbox_orig_delete(*paths) unless paths.all? { |p| sandboxed?(p) }
      paths.each { |p| SandboxFS.delete(p) }
      paths.length
    end

    private

    def sandboxed?(path)
      SandboxFS.virtual?(path) && (SandboxFS.exist?(path) || !sandbox_orig_exist?(path))
    end
  end
end

# Kernel#open reads what File.write put in the store: Daru's from_csv opens
# its file this way (lesson 30), after a cell wrote it with File.write. Only
# for reading, and only a relative path the store has and the disk does not.
module Kernel
  alias_method :sandbox_orig_open, :open
  private :sandbox_orig_open

  private

  def open(path, *args, **kw, &block)
    mode = kw.fetch(:mode) { args.first || "r" }
    unless path.is_a?(String) && mode.is_a?(String) && mode.start_with?("r") && File.send(:sandboxed?, path)
      return sandbox_orig_open(path, *args, **kw, &block)
    end

    io = StringIO.new(SandboxFS.read(path))
    block ? yield(io) : io
  end
end

class Dir
  class << self
    alias_method :sandbox_orig_glob, :glob

    def glob(pattern, *args, **kw, &block)
      # only bare relative globs are virtual; calls with base:/flags (e.g.
      # rubygems' Dir.glob("*.gemspec", base: dir)) go to the real Dir
      if pattern.is_a?(String) && SandboxFS.virtual?(pattern) && args.empty? && kw.empty? && block.nil?
        SandboxFS.glob(pattern)
      else
        sandbox_orig_glob(pattern, *args, **kw, &block)
      end
    end
  end
end

# ---------------------------------------------------------------------------
# Which files a cell run wrote, so they can be offered as downloads. They end
# up in two places: File.write with a relative path goes to the virtual store
# above, while File.open/File.binwrite - what gems such as rubyzip use -
# reach the real in-memory filesystem under the working directory ("/").
module FileWatch
  class << self
    # [virtual, real] path => content fingerprint, before the run
    def snapshot
      written.clear
      written_virtual.clear
      [SandboxFS.store.transform_values(&:hash), real_files.transform_values(&:hash)]
    end

    # [[path, bytes], ...] for every file new or changed since +snapshot+ -
    # or written to: a run that writes the same bytes again (Prawn's PDFs are
    # deterministic, a program writes its data file again) still offers it
    def changes_since(snapshot)
      virtual, real = snapshot
      changed = SandboxFS.store.filter_map do |path, data|
        [path, data] if virtual[path] != data.hash || written_virtual.include?(path)
      end
      changed + real_files.filter_map { |path, data| [path, data] if real[path] != data.hash || written.include?(path) }
    end

    # names (relative, as real_files has them) File.open opened for writing
    def written
      @written ||= []
    end

    # virtual files SandboxFS.write wrote since the snapshot
    def written_virtual
      @written_virtual ||= []
    end

    def note_open(path, mode)
      # "rb:ascii-8bit" only reads: what follows the colon is an encoding
      writing = mode.is_a?(Integer) ? (mode & (File::WRONLY | File::RDWR)) != 0 : mode.to_s[/\A[^:]*/].match?(/[wa+]/)
      return unless writing && (path.is_a?(String) || path.respond_to?(:to_path))

      # "./a", "/a" and "a" are one file; not expand_path, for which "~" is special
      written << File.absolute_path(path).delete_prefix("#{Dir.pwd.chomp("/")}/")
    end

    private

    # Files under the working directory - gem code (BrowserGems.root) and
    # temp files aside.
    def real_files(dir = Dir.pwd, prefix = "", found = {})
      Dir.children(dir).each do |name|
        full = File.join(dir, name)
        next if defined?(BrowserGems) && full == BrowserGems.root
        next if full == "/tmp"
        if File.directory?(full)
          real_files(full, "#{prefix}#{name}/", found)
        elsif File.file?(full)
          found["#{prefix}#{name}"] = File.binread(full)
        end
      end
      found
    rescue SystemCallError
      found
    end
  end
end

class File
  class << self
    alias_method :filewatch_orig_open, :open

    def open(path, *args, **kw, &block)
      FileWatch.note_open(path, kw.fetch(:mode) { args.first || "r" })
      filewatch_orig_open(path, *args, **kw, &block)
    end

    # File.new goes past open, too; File.open calls initialize, not this
    alias_method :filewatch_orig_new, :new

    def new(path, *args, **kw)
      file = filewatch_orig_new(path, *args, **kw)   # first: a refused "wx" wrote nothing
      FileWatch.note_open(path, kw.fetch(:mode) { args.first || "r" })
      file
    end

    # binwrite does not go through open (PureJPEG's write: the same bytes
    # on every run of a cell, still a download every time)
    alias_method :filewatch_orig_binwrite, :binwrite

    def binwrite(path, *args, **kw)
      FileWatch.note_open(path, "w")
      filewatch_orig_binwrite(path, *args, **kw)
    end
  end
end

# ---------------------------------------------------------------------------
# Virtual time: sleep advances a clock instead of blocking (real sleep would
# crash the wasm VM - and makes tests slow everywhere else).
module SandboxTime
  class << self
    attr_accessor :clock
  end
  self.clock = 0.0
end

module Kernel
  def sleep(seconds = 0)
    if defined?(SimThread) && SimThread.in_sim_thread?
      Fiber.yield([:sleep, seconds.to_f])
    else
      SandboxTime.clock += seconds.to_f
    end
    seconds
  end
end

# ---------------------------------------------------------------------------
# A cell's output is a StringIO, which is not a terminal - like a program's
# output piped into a file. A real IO says so when asked for the window size
# (ENOTTY); StringIO has no ioctl at all, and tty-screen, which checks for
# ioctl on the real $stderr at load time and then asks $stdout, would stop
# with a NoMethodError instead of falling back to 80 columns.
require "stringio"
class StringIO
  def ioctl(*)
    raise Errno::ENOTTY
  end
end

# ---------------------------------------------------------------------------
# Simulated threads (browser only - the harness keeps real ones): each
# SimThread is a Fiber; a tiny cooperative scheduler interleaves them at
# their (virtual) sleep points, so "parallel downloads" and interleaved
# output genuinely show up in lesson cells.
if defined?(JS)
  class SimThread
    class << self
      attr_accessor :scheduler_current, :abort_on_exception, :report_on_exception

      def registry
        @registry ||= []
      end

      # Runs the other threads until done says so. A thread waiting for a
      # Mutex or a Queue (wait_until) is passed over until what it waits
      # for is true; when every thread left waits, nothing can wake them:
      # the deadlock a real Ruby reports too.
      def run_scheduler(&done)
        until done.call
          runnable = registry.reject(&:finished?)
          break if runnable.empty?
          runnable = runnable.reject { |t| t.equal?(scheduler_current) || t.waiting? }
          raise ThreadError, "No live threads left. Deadlock?" if runnable.empty?
          nxt = runnable.min_by(&:wake_at)
          SandboxTime.clock = nxt.wake_at if nxt.wake_at > SandboxTime.clock
          nxt.resume_once
        end
      end

      # Waits until the block is true: a simulated thread gives up its turn
      # until then (the scheduler resumes it once the block holds), the
      # main program runs the threads until then.
      def wait_until(&ready)
        return if ready.call

        if in_sim_thread?
          Fiber.yield([:wait, ready]) until ready.call
        else
          run_scheduler(&ready)
          raise ThreadError, "No live threads left. Deadlock?" unless ready.call
        end
      end
    end

    MAIN = allocate

    def self.new(*args, &block)
      thread = allocate
      thread.send(:setup, args, block)
      thread
    end

    attr_reader :wake_at

    def setup(args, block)
      @finished = false
      @wake_at = SandboxTime.clock
      @fiber = Fiber.new do
        begin
          @value = block.call(*args)
        rescue Exception => e
          @error = e
        ensure
          @finished = true
        end
      end
      SimThread.registry << self
    end
    private :setup

    def finished? = @finished
    def alive? = !@finished

    # as Thread#status: "run" for the one running now, "sleep" for one
    # waiting its turn, false once done, nil if it ended with an exception
    # (Sequel asks Thread.current.status before it commits a transaction)
    def status
      return(@error ? nil : false) if @finished

      equal?(SimThread.current) ? "run" : "sleep"
    end

    def resume_once
      previous = SimThread.scheduler_current
      SimThread.scheduler_current = self
      yielded = @fiber.resume
      @waiting_for = nil
      if yielded.is_a?(Array)
        @wake_at = SandboxTime.clock + yielded[1] if yielded[0] == :sleep
        @waiting_for = yielded[1] if yielded[0] == :wait
      end
    ensure
      SimThread.scheduler_current = previous
    end

    # true while it waits for something that has not happened yet
    def waiting?
      return false unless @waiting_for

      @waiting_for = nil if @waiting_for.call
      !@waiting_for.nil?
    end

    def join(_limit = nil)
      SimThread.wait_until { @finished }
      raise @error if @error
      self
    end

    def value
      join
      @value
    end

    # thread-locals, used by some gems via Thread.current[:key]
    def [](key) = (@locals ||= {})[key]
    def []=(key, val)
      (@locals ||= {})[key] = val
    end
    def key?(key) = (@locals ||= {}).key?(key)
    def keys = (@locals ||= {}).keys
    # thread variables (Thread#thread_variable_get/set): kept apart from the
    # fiber-locals above, as on a real Thread
    def thread_variable_get(key) = (@thread_variables ||= {})[key]
    def thread_variable_set(key, val)
      (@thread_variables ||= {})[key] = val
    end
    def thread_variable?(key) = (@thread_variables ||= {}).key?(key)
    attr_accessor :name, :report_on_exception, :abort_on_exception

    def self.current
      scheduler_current || MAIN
    end

    def self.in_sim_thread?
      !scheduler_current.nil?
    end
  end

  # A Mutex is owned by a fiber, so a simulated thread that finds it locked
  # by another one would raise "deadlock; lock already owned by another
  # fiber": it waits its turn instead. synchronize is C that locks without
  # calling lock, so it gets the same in Ruby. Uncontended - the main
  # program, every gem - it is the real Mutex unchanged.
  module SimMutexWait
    def lock
      SimThread.wait_until { !locked? } if locked? && !owned?
      super
    end

    def synchronize
      lock
      begin
        yield
      ensure
        unlock
      end
    end
  end
  ::Thread::Mutex.prepend(SimMutexWait)

  # Queue#pop on an empty queue waits for a push (or close) by another
  # thread; a real wait would stop the only native thread there is.
  module SimQueueWait
    def pop(non_block = false, timeout: nil)
      SimThread.wait_until { !empty? || closed? } unless non_block || timeout || !empty? || closed?
      super
    end

    def shift(*args, **kw) = pop(*args, **kw)
    def deq(*args, **kw) = pop(*args, **kw)
  end
  ::Thread::Queue.prepend(SimQueueWait)

  # constants and class methods other code expects to find on Thread
  # (Singleton uses Thread::Mutex; the real Mutex/Queue work fine in wasm -
  # only thread CREATION was broken)
  SimThread::Mutex = ::Mutex if defined?(::Mutex)
  SimThread::Queue = ::Queue if defined?(::Queue)
  SimThread::ConditionVariable = ::ConditionVariable if defined?(::ConditionVariable)
  # Thread::Backtrace::Location is what ActiveSupport's SyntaxErrorProxy names
  SimThread::Backtrace = ::Thread::Backtrace if defined?(::Thread::Backtrace)
  def SimThread.pass; end
  def SimThread.main = SimThread::MAIN
  def SimThread.handle_interrupt(_config) = yield
  def SimThread.list = registry.select(&:alive?)
  # Thread.each_caller_location (Ruby 3.2): ActiveSupport's BacktraceCleaner
  # takes its method object when it loads
  def SimThread.each_caller_location(&block) = caller_locations(2).each(&block)

  Object.send(:remove_const, :Thread) if defined?(Thread)
  Thread = SimThread
end

# STDOUT: the cell that runs now. A cell's output is caught by swapping
# $stdout for a StringIO per run, so an object that keeps the stream it was
# given - a Logger (Rails' config.logger = Logger.new(STDOUT), as in its own
# production.rb), a TTY writer - would go on writing into a buffer that was
# read long ago. STDOUT is a stand-in that writes to whatever $stdout is at
# the time of the write: the running cell's buffer, or the real stdout
# between runs. Everything else is forwarded there too (tty?, sync=, ...).
class CellStdout
  ORIGINAL = STDOUT

  def write(*args) = target.write(*args)
  def close; end

  def target
    out = $stdout
    out.equal?(self) ? ORIGINAL : out
  end

  def respond_to_missing?(name, include_private = false) = target.respond_to?(name, include_private)
  def method_missing(name, *args, &block) = target.public_send(name, *args, &block)
  def inspect = "#<CellStdout>"
end

Object.send(:remove_const, :STDOUT)
STDOUT = CellStdout.new

SandboxFS.reset!
