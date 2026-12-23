# Live runs: a cell (or the workshop's program) runs by itself a moment after
# the learner stops typing (the shell decides when; shell/app.rb). Such a run
# is a rehearsal, so half-typed code cannot do harm:
#
# - it starts only for code that parses, and not for the loops the time
#   limit cannot see because they make no TracePoint events at all: a
#   while/until whose body is empty or only comments, a while/until on one
#   line (`while true do x = 1 end` - an assignment makes no event), and a
#   one-line modifier loop (`x += 1 while true`, `begin ... end while`)
# - it keeps nothing: files it writes are taken back, the workshop writes
#   nothing into the project; gems are installed only from the cache and
#   nothing is fetched from the web
# - it stops after LIMIT seconds of the learner's own code; gem code and the
#   page's own code are never cut off (a half-loaded gem would break every
#   later run), and installing a cached gem or loading a library (require)
#   does not count towards the LIMIT
#
# A run with the Run button is the real thing and none of this applies -
# except a far longer time limit (with_run_limit, RUN_LIMIT seconds, raising
# TooLong): the page runs Ruby on its only thread, so a loop that never ends
# would freeze it for good. That limit watches only the learner's own
# compiled code (a TracePoint per piece of it, enable(target:)), so a gem or
# the page's code runs at full speed and the learner's at about a quarter
# of it; a loop whose round makes no line event (`i += 1 while i < 9`)
# switches on the slower watch of every call. A loop that makes no event at
# all (silent_loop?) could not be stopped, so ▶ does not start one
# (SilentLoop).
module AutoRun
  LIMIT = 1.0
  # seconds of the learner's own code a ▶ run, or an exercise's check, may take
  RUN_LIMIT = 10

  # Exceptions, not StandardErrors: a `rescue => e` in the learner's code
  # must not swallow them.
  class Stopped < Exception; end
  class NeedsRun < Exception; end
  # the cells above, rehearsed first (main.rb's run_earlier), took up the
  # second: ▶ runs them
  class NeedsEarlier < NeedsRun; end
  # a ▶ run (or a check) that ran longer than RUN_LIMIT
  class TooLong < Stopped; end
  # code with a loop that ▶ could not stop, not started
  class SilentLoop < Stopped; end

  # "while x < 3\nend", "until done; end", "while true do end",
  # "while x\n  # wait\nend"
  EMPTY_LOOP = /\b(?:while|until)\b[^\n;]*?(?:;|\n|\bdo\b)(?:\s|;|#[^\n]*)*end\b/
  # "x += 1 while true", "end until done" - a loop keyword after something
  # else on its line (not after a `;`, not in a comment)
  MODIFIER_LOOP = /^[^#\n]*[^\s;#][ \t]+(?:while|until)\b/
  # "while true do x = 1 end", "until done; y = [] end" - a whole loop on
  # one line; its body may make no event either (a multi-line one makes
  # :line events)
  ONE_LINE_LOOP = /\b(?:while|until)\b[^\n#]*?(?:;|\bdo\b)[^\n#]*\bend\b/

  class << self
    # +locals+: the binding's local variables - `x /2` parses differently
    # when x is one
    def runnable?(code, locals = [])
      return false if code.strip.empty? || code.include?("show_irb")
      return false if [EMPTY_LOOP, MODIFIER_LOOP, ONE_LINE_LOOP].any? { |loop| code.match?(loop) }

      RubyVM::InstructionSequence.compile(locals.map { |name| "#{name} = nil\n" }.join + code)
      true
    rescue SyntaxError
      false
    end

    # Instructions that make a TracePoint event (:c_call, :b_call): a call
    # of any kind - `i < 10` and `i += 1` are calls too (opt_lt, opt_plus).
    # Not these: a constant read (`String`), a frozen literal (`"a".freeze`,
    # `-"a"`, `[1].freeze`, `{}.freeze`, `[1, 2].include?(x)`) and `"#{s}"`
    # with a String in it make no event, so a loop of only those is silent.
    NO_CALL = %w[case_dispatch getconstant_path str_freeze str_uminus ary_freeze hash_freeze duparray_send].freeze
    CALLS = /\A(?:send|opt_(?!(?:#{NO_CALL.join('|')})\z)|invoke|yield|sendforward)/
    LOOP_JUMPS = %i[jump branchif branchunless branchnil].freeze

    # true when the code has a loop the time limit could never stop: one
    # whose round makes no event - no line of its own and no call
    # (`while true do x = 1 end`, `x = 1 while true`, an empty `until`).
    # The compiled code tells: a jump back to an earlier label with neither
    # a line event nor a call in between. Such a loop may also end (`while f
    # do f = false end`); written over several lines, it runs.
    def silent_loop?(code, locals = [])
      iseq = RubyVM::InstructionSequence.compile(locals.map { |name| "#{name} = nil\n" }.join + code)
      loop_kind(iseq.to_a) == :silent
    rescue SyntaxError, ArgumentError, NotImplementedError
      false   # eval says what is wrong with it
    end

    # Runs the block, raising TooLong once the learner's own code (compiled
    # from one of +paths+) has run longer than +seconds+: ▶ and an
    # exercise's check (main.rb's run_limited). Code compiled before (a
    # method from a cell above) is watched too.
    def with_run_limit(paths, seconds = RUN_LIMIT)
      @deadline = clock + seconds
      @late = false
      @limited = true
      events = 0
      tick = lambda do |_tp|
        next if @untraced   # page code (untraced): off the clock

        events += 1
        @late = clock > @deadline if (events & 127).zero?
        raise TooLong if @late
      end
      hooks = []
      # a loop that makes no line event: from now on every call is watched
      # (the slower way of with_time_limit)
      every_call = lambda do |*|
        next if @trace || @untraced

        # :call too: an empty Ruby method makes no other event
        @trace = TracePoint.new(:line, :call, :b_call, :c_call) do |tp|
          events += 1
          @late = clock > @deadline if (events & 127).zero?
          raise TooLong if @late && stoppable?(tp.path, paths)
        end
        @trace.enable
      end
      watch = lambda do |iseq, events_of, &hook_block|
        hook = TracePoint.new(*events_of, &hook_block)
        hook.enable(target: iseq)
        hooks << hook
      rescue ArgumentError, RuntimeError
        nil   # a piece with nothing to watch
      end
      # code from earlier runs: its lines are watched; one with
      # such a loop switches every_call on once it runs at all
      learned.each do |iseq, calls|
        watch.(iseq, %i[line], &tick)
        watch.(iseq, %i[call b_call line], &every_call) if calls
      end
      # a method whose piece was let go (HARD_MAX) may still be called
      every_call.() if @lost_methods
      compiled = TracePoint.new(:script_compiled) do |tp|
        iseq = tp.instruction_sequence
        next unless iseq && own?(iseq.path, paths)

        data = iseq.to_a
        kind = loop_kind(data)
        # code compiled while it runs (eval, load): checked here, as ▶ checks
        # a cell before it starts - raising stops it before its first line
        raise SilentLoop if kind == :silent

        learn(iseq, kind == :calls, callable?(data))
        watch.(iseq, %i[line], &tick)
        next unless kind == :calls

        every_call.()
        # compiled inside untraced (every_call waits): it switches the watch
        # on once it runs
        watch.(iseq, %i[call b_call line], &every_call)
      end
      compiled.enable { yield }
    ensure
      hooks&.each(&:disable)
      @trace&.disable
      @trace = nil
      @limited = false
    end

    # the learner's code compiled so far (its methods stay after the lesson's
    # binding is replaced). Past MAX_LEARNED pieces the oldest go, but only
    # ones with nothing in them that could be called later (no method, block
    # or class: `y = 1`). The others stay up to HARD_MAX; past it the oldest
    # go too, and from then on every run watches all calls (the slower way),
    # so a method of theirs - under its own name, an alias or a stored
    # lambda - is still stopped.
    MAX_LEARNED = 300
    HARD_MAX = 2000

    def learned = (@learned ||= [])

    def learn(iseq, calls, callable = true)
      learned << [iseq, calls, callable]
      return if learned.size <= MAX_LEARNED

      drop = learned.size - MAX_LEARNED
      learned.reject! do |_, _, keeps|
        next false if drop.zero? || keeps

        drop -= 1
        true
      end
      return if learned.size <= HARD_MAX

      learned.shift(learned.size - HARD_MAX)
      @lost_methods = true
    end

    # Runs the block, raising +error+ (Stopped) once the learner's own code
    # (lines in +paths+) has run longer than +seconds+.
    def with_time_limit(paths, seconds = LIMIT, error: Stopped, &block)
      # a silent loop compiled while the run runs (eval) is not started
      # A method it defines is learned too: a check after the live run may
      # call it under with_run_limit
      compiled = TracePoint.new(:script_compiled) do |tp|
        iseq = tp.instruction_sequence
        next unless iseq && own?(iseq.path, paths)

        data = iseq.to_a
        kind = loop_kind(data)
        raise SilentLoop if kind == :silent

        learn(iseq, kind == :calls, callable?(data))
      end
      compiled.enable { time_limited(paths, seconds, error, &block) }
    end

    def time_limited(paths, seconds, error)
      @deadline = clock + seconds
      @limited = true
      events = 0
      @late = false
      # c_call too: a one-line `while true do x += 1 end` makes no line
      # events, but its Integer#+ does. The clock is read every 128 events
      # of any code, the stop waits for the next one in the learner's own:
      # `loop { }` makes two events a round, one in <internal:kernel>, and
      # sampling both at once (every 128th, in chunky.rb) could miss forever
      # :call too: a loop that calls an empty Ruby method makes only those
      @trace = TracePoint.new(:line, :call, :b_call, :c_call) do |tp|
        events += 1
        @late = clock > @deadline if (events & 127).zero?
        raise error if @late && stoppable?(tp.path, paths)
      end
      @trace.enable { yield }
    ensure
      @trace = nil
      @limited = false
    end

    # where a late run may be stopped: in the learner's own code, or in a
    # method of Ruby's own (<internal:kernel>, like `then` or `frozen?`)
    # that the learner's code called - `while true do 1.then end` makes no
    # other event. Page code calling such a method (the oracle) is not
    # stopped. Only asked once the time is up, so caller_locations is cheap.
    def stoppable?(path, paths)
      return true if own?(path, paths)
      return false unless path.to_s.start_with?("<internal:")

      caller_locations(2, 8).to_a.find { |loc| !loc.path.to_s.start_with?("<internal:") }
                            &.then { |loc| own?(loc.path, paths) } || false
    end

    # a line of the learner's own: in one of +paths+, or in code an `eval`
    # without a file name started from there - Ruby names that
    # "(eval at chunky.rb:2)", nested "(eval at (eval at chunky.rb:2):1)"
    def own?(path, paths)
      return true if paths.include?(path)

      path.to_s.start_with?("(eval at ") && paths.any? { |own| path.include?("(eval at #{own}:") }
    end

    # Page code that must not be cut off (installing a gem, loading a
    # library), off the clock: the deadline moves by its time. Live or not,
    # that time adds up in library_time - a cell is not slow because its
    # first run installed and loaded a gem (main.rb, finish_cell_run).
    def untraced
      return yield if @untraced

      @untraced = true
      started = clock
      begin
        @trace ? @trace.disable { yield } : yield
      ensure
        spent = clock - started
        @deadline += spent if @limited
        @late = false   # the next sample decides against the moved deadline
        @library_time = library_time + spent
        @untraced = false
      end
    end

    # true when +object+ is a plain instance of the first of the page's own
    # +classes+ and the learner changed no method of them: only then may its
    # work run untraced. A subclass, a reopened class, a prepended module or a
    # method of the object's own may hold a loop only the time limit ends -
    # and so may a value the learner put into it (a duration with a to_f).
    # Asked untraced itself (it looks at every step of a drawing), so it calls
    # no method the learner could have written: Object's own, by bind_call.
    def unchanged?(object, *classes) = untraced { as_made?(object, classes) }

    CLASS_OF = Kernel.instance_method(:class)
    METHODS_OF = Kernel.instance_method(:singleton_methods)

    def as_made?(object, classes)
      return false unless CLASS_OF.bind_call(object) == classes.first && METHODS_OF.bind_call(object).empty?

      classes.all? do |klass|
        file = Object.const_source_location(klass.name).first
        own = klass.instance_methods(false) + klass.private_instance_methods(false)
        methods = own.map { |name| klass.instance_method(name) } +
                  klass.singleton_methods(false).map { |name| klass.method(name) }
        klass.ancestors.first.equal?(klass) &&
          methods.all? { |method| [nil, file].include?(method.source_location&.first) }
      end && object.instance_variables.all? { |name| plain?(object.instance_variable_get(name), classes) }
    end

    # Ruby's own numbers, texts and the like, or an Array or a Struct (of
    # +structs+) of them
    def plain?(value, structs)
      case value
      when Float, Integer, nil, true, false then true
      when String, Array, Struct
        kind = CLASS_OF.bind_call(value)
        return false unless METHODS_OF.bind_call(value).empty?
        return true if kind == String
        return false unless kind == Array || structs.include?(kind)

        value.to_a.all? { |part| plain?(part, structs) }
      else false
      end
    end

    attr_writer :library_time

    def library_time = @library_time || 0.0

    # Files a rehearsal created on the real filesystem (File.binwrite,
    # ChunkyPNG#save) go again; virtual ones come back with SandboxFS.store.
    def take_back(changes, watch)
      _virtual, real = watch
      changes.each do |path, _bytes|
        full = File.join(Dir.pwd, path)
        File.delete(full) if !real.key?(path) && File.file?(full)
      rescue SystemCallError
        nil
      end
    end

    private

    # The loops in one compiled piece of code (InstructionSequence#to_a)
    # and the blocks and methods inside it: :silent when a round of one makes
    # no event at all, :calls when one makes no line event but calls, or a
    # block has no line (only with_time_limit's watch of every call and
    # block sees those), else nil
    def loop_kind(data)
      body = data.last
      return nil unless body.is_a?(Array)

      # a block with no line of its own (`loop { }`): only :b_call sees it run
      kind = data[9] == :block && !body.include?(:RUBY_EVENT_LINE) ? :calls : nil
      # a `rescue`/`ensure` body lives in the catch table, not in an operand
      children = Array(data[12]).filter_map { |entry| entry[1] if entry.is_a?(Array) && nested?(entry[1]) }
      children.each do |child|
        inner = loop_kind(child)
        return :silent if inner == :silent

        kind ||= inner
      end
      labels = {}
      steps = []   # [instruction name or :line, labels it may jump to]
      body.each do |item|
        case item
        when :RUBY_EVENT_LINE then steps << [:line, []]
        when Symbol then labels[item] = steps.size
        when Array
          steps << [item.first, item.flatten.grep(Symbol).select { |sym| sym.start_with?("label_") }]
          item.each do |arg|
            next unless nested?(arg)

            inner = loop_kind(arg)
            return :silent if inner == :silent

            kind ||= inner
          end
          next unless LOOP_JUMPS.include?(item.first) && labels.key?(item[1])

          round = round_kind(steps, labels, labels[item[1]], steps.size - 1)
          return :silent if round == :silent

          kind ||= round
        end
      end
      kind
    end

    # One round of a loop: steps from +from+ to the jump back at +back+.
    # Every way through it (a branch may skip a call: `flag && puts(1)`)
    # must make an event: :silent when one way makes none, :calls when one
    # way makes no line event but a call, else nil
    def round_kind(steps, labels, from, back)
      worst = nil
      seen = {}
      todo = [[from, false]]
      until todo.empty?
        at, called = todo.pop
        next if seen[[at, called]]

        seen[[at, called]] = true
        next if at < from || at > back   # left the loop

        name, targets = steps[at]
        next if name == :line   # this way makes a line event
        return :silent if at == back && !called

        if at == back
          worst = :calls
          next
        end
        called ||= name.to_s.match?(CALLS)
        next if %i[leave throw].include?(name)

        targets.each { |label| todo << [labels.fetch(label, back + 1), called] }
        todo << [at + 1, called] unless name == :jump
      end
      worst
    end

    # true when a piece of code leaves something that can run later: a
    # method, a block (a stored lambda) or a class body
    def callable?(data)
      body = data.last
      return true if body.is_a?(Array) && body.any? { |item| item.is_a?(Array) && item.any? { |arg| nested?(arg) } }

      # a method defined in a rescue or ensure body (the catch table)
      Array(data[12]).any? { |entry| entry.is_a?(Array) && nested?(entry[1]) && callable?(entry[1]) }
    end

    def nested?(arg) = arg.is_a?(Array) && arg.first == "YARVInstructionSequence/SimpleDataFormat"

    def clock = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end

# a library loads off the clock, and whole (as in BrowserGems, the hook
# stays public)
module Kernel
  alias_method :autorun_original_require, :require
  def require(path)
    AutoRun.untraced { autorun_original_require(path) }
  end
end
