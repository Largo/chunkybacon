# frozen_string_literal: true

# Wrong answers for the feedback of the lessons mikro-parser to mikro-gc.
# Each starts from the exercise's code, with the learner's part filled in.

# parser: super alone, and a misspelt name; the count set to 1, and `=+`; no
# super; right, but shown with puts or not called at all
MIKRO_PARSER = lambda do |body, last = %(count_calls("puts [1, 2].map { |x| x * 2 }.sum"))|
  %(require "prism"\n\nObject.send(:remove_const, :CallCounter) if defined?(CallCounter)\nclass CallCounter < Prism::Visitor\n  attr_reader :calls\n\n  def initialize\n    @calls = 0\n  end\n\n#{body}\nend\n\ndef count_calls(code)\n  counter = CallCounter.new\n  Prism.parse(code).value.accept(counter)\n  counter.calls\nend\n\n#{last})
end
MIKRO_VISIT = ->(lines, name = "visit_call_node") { "  def #{name}(node)\n#{lines.map { |line| "    #{line}\n" }.join}  end" }
MIKRO_PARSER_FEEDBACK = [
  [MIKRO_PARSER.(MIKRO_VISIT.(["super"])), 0], [MIKRO_PARSER.(MIKRO_VISIT.(["@calls += 1", "super"], "visit_call")), 0],
  [MIKRO_PARSER.(MIKRO_VISIT.(["@calls = 1", "super"])), 1], [MIKRO_PARSER.(MIKRO_VISIT.(["@calls =+ 1", "super"])), 1],
  [MIKRO_PARSER.(MIKRO_VISIT.(["@calls += 1"])), 2], [MIKRO_PARSER.(MIKRO_VISIT.(["@calls += 1", "# super"])), 2],
  [MIKRO_PARSER.(MIKRO_VISIT.(["@calls += 1", "super"]), %(puts count_calls("puts [1, 2].map { |x| x * 2 }.sum"))), 3]
].freeze
MIKRO_PARSER_DE = { CallCounter: "AufrufZaehler", calls: "aufrufe", count_calls: "aufrufe_zaehlen", counter: "zaehler" }.freeze

# yarv: the chain in place of the comment, `body` still last; map alone with
# an if; select alone, and each; first on the list; puts
MIKRO_YARV = ->(*lines, last: %(insn_names("a = 1 + 2"))) { "def insn_names(code)\n  body = RubyVM::InstructionSequence.compile(code).to_a.last\n#{lines.map { |line| "  #{line}\n" }.join}end\n\n#{last}" }
MIKRO_YARV_FEEDBACK = [
  [MIKRO_YARV.("body.select { |item| item.is_a?(Array) }.map(&:first)", "body"), 0], [MIKRO_YARV.("body.each { |item| item.first if item.is_a?(Array) }"), 0],
  [MIKRO_YARV.("body.map { |item| item.first if item.is_a?(Array) }"), 1],
  [MIKRO_YARV.("body.select { |item| item.is_a?(Array) }"), 2], [MIKRO_YARV.("body.grep(Array).each(&:first)"), 2],
  [MIKRO_YARV.("body.grep(Array).first"), 3], [MIKRO_YARV.("body.grep(Array).first.first"), 3],
  [MIKRO_YARV.("body.grep(Array).map(&:first)", last: %(puts insn_names("a = 1 + 2"))), 4]
].freeze
MIKRO_YARV_DE = { insn_names: "instruktionen", body: "rumpf", item: "teil" }.freeze

# stack: one of the two forgotten, or a String for a Symbol; + for both, and
# the two swapped; the operands looked at but left there; puts
MIKRO_RUN = "run([[:putobject, 2], [:putobject, 3], [:opt_mult], [:putobject, 4], [:opt_plus], [:leave]])"
MIKRO_STACK = ->(whens, last = MIKRO_RUN) { "def run(program)\n  stack = []\n  program.each do |name, operand|\n    case name\n    when :putobject then stack.push(operand)\n#{whens.map { |w| "    #{w}\n" }.join}    when :leave then return stack.pop\n    end\n  end\nend\n\n#{last}" }
MIKRO_PLUS = "when :opt_plus then stack.push(stack.pop + stack.pop)"
MIKRO_MULT = "when :opt_mult then stack.push(stack.pop * stack.pop)"
MIKRO_STACK_FEEDBACK = [
  [MIKRO_STACK.([MIKRO_PLUS]), 0], [MIKRO_STACK.([MIKRO_MULT]), 0], [MIKRO_STACK.([MIKRO_PLUS.sub(":opt_plus", '"opt_plus"'), MIKRO_MULT]), 0],
  [MIKRO_STACK.([MIKRO_PLUS.sub(" then", ", :opt_mult then")]), 1], [MIKRO_STACK.([MIKRO_PLUS.sub("+", "*"), MIKRO_MULT.sub("* ", "+ ")]), 1],
  [MIKRO_STACK.(["when :opt_plus then stack.push(stack[-2] + stack[-1])", "when :opt_mult then stack.push(stack[-2] * stack[-1])"]), 2],
  [MIKRO_STACK.([MIKRO_PLUS, MIKRO_MULT], "puts #{MIKRO_RUN}"), 3]
].freeze
MIKRO_STACK_DE = { run: "ausfuehren", program: "programm" }.freeze

# closures: the binding itself; the names; shown, not given back; typed in
MIKRO_CLOSURES = ->(line, last = "secret_of(locked)") { %(def secret_of(pr)\n  #{line}\nend\n\nlocked = ->(secret) { -> { raise "don't call me!" } }.("bacon")\n#{last}) }
MIKRO_CLOSURES_FEEDBACK = [
  [MIKRO_CLOSURES.("pr.binding"), 0],
  [MIKRO_CLOSURES.("pr.binding.local_variables"), 1], [MIKRO_CLOSURES.("pr.binding.local_variables.first"), 1],
  [MIKRO_CLOSURES.("puts pr.binding.local_variable_get(:secret)"), 2], [MIKRO_CLOSURES.("pr.binding.local_variable_get(:secret)", "puts secret_of(locked)"), 2],
  [MIKRO_CLOSURES.('"bacon"'), 3]
].freeze
MIKRO_CLOSURES_DE = { secret_of: "geheimnis_von", locked: "verschlossen", secret: "geheimnis", bacon: "Speck" }.freeze

# values: the first that no longer fits; until for while; if for while, a
# range that ends too early; the right number typed in (it depends on the
# Ruby: 367 on the page), also with the solution in a comment
require "objspace"
MIKRO_LIMIT = (0..5000).find { |n| !ObjectSpace.dump("a" * n).include?('"embedded":true') } - 1
MIKRO_VALUES = ->(*lines) { %(require "json"\nrequire "objspace"\n\ndef embedded?(string)\n  JSON.parse(ObjectSpace.dump(string))["embedded"] == true\nend\n\ndef longest_embedded\n#{lines.map { |line| "  #{line}\n" }.join}end\n\nlongest_embedded) }
MIKRO_VALUES_FEEDBACK = [
  [MIKRO_VALUES.("n = 0", 'n += 1 while embedded?("a" * n)', "n"), 0], [MIKRO_VALUES.('(0..5000).find { |n| !embedded?("a" * n) }'), 0],
  [MIKRO_VALUES.("n = 0", 'n += 1 until embedded?("a" * (n + 1))', "n"), 1],
  [MIKRO_VALUES.("n = 0", 'n += 1 if embedded?("a" * (n + 1))', "n"), 2], [MIKRO_VALUES.('(0..200).select { |n| embedded?("a" * n) }.last'), 2],
  [MIKRO_VALUES.(MIKRO_LIMIT.to_s), 3], [MIKRO_VALUES.("n = #{MIKRO_LIMIT}", '# n += 1 while embedded?("a" * (n + 1))', "n"), 3]
].freeze
MIKRO_VALUES_DE = { longest_embedded: "laengster_eingebetteter", "embedded?(": "eingebettet?(" }.freeze

# shapes: never stored; stored, never looked up, and `||=` with the new node
# last; index_of still nil, and for the last variable alone; the node for its
# index; no stop at the root, and the root's -1
MIKRO_SHAPES = lambda do |transition, index_of|
  "class ShapeNode\n  attr_reader :id, :parent, :ivar, :index, :edges\n\n  def initialize(id, parent, ivar)\n    @id = id\n    @parent = parent\n    @ivar = ivar\n    @index = parent ? parent.index + 1 : -1\n    @edges = {}\n  end\nend\n\n" \
    "class ShapeTree\n  attr_reader :root\n\n  def initialize\n    @root = ShapeNode.new(0, nil, nil)\n    @next_id = 1\n  end\n\n  def shape_for(ivars)\n    ivars.reduce(root) { |shape, ivar| transition(shape, ivar) }\n  end\n\n" \
    "  def transition(shape, ivar)\n#{transition.map { |line| "    #{line}\n" }.join}  end\n\n  def index_of(shape, ivar)\n#{index_of.map { |line| "    #{line}\n" }.join}  end\nend\n\n" \
    "tree = ShapeTree.new\nxy = tree.shape_for([:@x, :@y])\n[xy.equal?(tree.shape_for([:@x, :@y])), tree.index_of(xy, :@y)]"
end
MIKRO_NODE = ["node = ShapeNode.new(@next_id, shape, ivar)", "@next_id += 1"].freeze
MIKRO_EDGE = ["return shape.edges[ivar] if shape.edges.key?(ivar)", *MIKRO_NODE, "shape.edges[ivar] = node"].freeze
MIKRO_CLIMB = ["shape = shape.parent until shape.nil? || shape.ivar == ivar", "shape&.index"].freeze
MIKRO_SHAPES_FEEDBACK = [
  [MIKRO_SHAPES.([*MIKRO_NODE, "node"], MIKRO_CLIMB), 0], [MIKRO_SHAPES.([MIKRO_EDGE[0], *MIKRO_NODE, "node"], MIKRO_CLIMB), 0],
  [MIKRO_SHAPES.([*MIKRO_NODE, "shape.edges[ivar] = node"], MIKRO_CLIMB), 1], [MIKRO_SHAPES.([*MIKRO_NODE, "shape.edges[ivar] ||= node", "node"], MIKRO_CLIMB), 1],
  [MIKRO_SHAPES.(MIKRO_EDGE, ["nil"]), 2], [MIKRO_SHAPES.(MIKRO_EDGE, ["shape.index if shape.ivar == ivar"]), 2],
  [MIKRO_SHAPES.(MIKRO_EDGE, [MIKRO_CLIMB[0], "shape"]), 3],
  [MIKRO_SHAPES.(MIKRO_EDGE, ["shape = shape.parent until shape.ivar == ivar", "shape.index"]), 4],
  [MIKRO_SHAPES.(MIKRO_EDGE, ["shape = shape.parent until shape.parent.nil? || shape.ivar == ivar", "shape.index"]), 4]
].freeze
MIKRO_SHAPES_DE = { ShapeNode: "ShapeKnoten", ShapeTree: "ShapeBaum", parent: "eltern", edges: "kanten", root: "wurzel", next_id: "naechste_id", shape_for: "shape_fuer",
                    transition: "uebergang", index_of: "index_von", node: "knoten", tree: "baum" }.freeze

# lookup: no return; Ruby's own answer; no `false`, and respond_to?; the
# class's ancestors; public methods only
MIKRO_LOOKUP = ->(line, chain = "obj.singleton_class.ancestors") { "def find_owner(obj, name)\n  #{chain}.each do |mod|\n    #{line}\n  end\n  nil\nend\n\nfind_owner(kit, :greet)" }
MIKRO_OWN = "return mod if mod.method_defined?(name, false) || mod.private_method_defined?(name, false)"
MIKRO_LOOKUP_FEEDBACK = [
  [MIKRO_LOOKUP.(MIKRO_OWN.delete_prefix("return ")), 0],
  ["def find_owner(obj, name)\n  obj.method(name).owner\nend\n\nfind_owner(kit, :greet)", 1],
  ["def find_owner(obj, name)\n  # return mod if mod.method_defined?(name, false)\n  obj.singleton_class.ancestors.find { |mod| mod == obj.method(name).owner }\nend\n\nfind_owner(kit, :greet)", 1],
  [MIKRO_LOOKUP.(MIKRO_OWN.gsub(", false", "")), 2], [MIKRO_LOOKUP.("return mod if obj.respond_to?(name, true)"), 2],
  [MIKRO_LOOKUP.(MIKRO_OWN, "obj.class.ancestors"), 3],
  [MIKRO_LOOKUP.("return mod if mod.method_defined?(name, false)"), 4]
].freeze
MIKRO_LOOKUP_DE = { find_owner: "besitzer_finden", kit: "jung", greet: "gruss" }.freeze

# yjit: the limit one too late, and none at all; one too early, and always
# generic; the limit before the look at what exists, and compiled every time; only the
# generic version compiled every time
MIKRO_YJIT = ->(*lines) { "def drift(n)\n  a = 0\n  b = 0\n  c = 0\n  while n > 0\n    c = b\n    b = a\n    a = a + 0.5\n    n -= 1\n  end\n  c\nend\n\nclass CappedYjit < TinyYjit\n  def version_for(pc, ctx)\n    max_versions = 4\n    versions = @versions[pc]\n#{lines.map { |line| "    #{line}\n" }.join}  end\nend\n\njit = CappedYjit.new(method(:drift))\np jit.call(6)\nputs jit.log" }
MIKRO_KNOWN = "return versions[ctx] if versions[ctx]"
MIKRO_CAP = "ctx = {} if versions.size + 1 >= max_versions"
MIKRO_COMPILE = "versions[ctx] ||= compile(pc, ctx)"
MIKRO_YJIT_FEEDBACK = [
  [MIKRO_YJIT.(MIKRO_KNOWN, MIKRO_CAP.sub(" + 1", ""), MIKRO_COMPILE), 0], [MIKRO_YJIT.(MIKRO_KNOWN, "super"), 0],
  [MIKRO_YJIT.(MIKRO_KNOWN, MIKRO_CAP.sub("+ 1", "+ 2"), MIKRO_COMPILE), 1], [MIKRO_YJIT.("ctx = {}", MIKRO_COMPILE), 1],
  [MIKRO_YJIT.(MIKRO_CAP, MIKRO_COMPILE), 2], [MIKRO_YJIT.(MIKRO_CAP, "versions[ctx] = compile(pc, ctx)"), 2],
  [MIKRO_YJIT.(MIKRO_KNOWN, MIKRO_CAP, "versions[ctx] = compile(pc, ctx)"), 3]
].freeze
MIKRO_YJIT_DE = { drift: "wandern", CappedYjit: "GedeckelterYjit", TinyYjit: "MiniYjit", version_for: "version_fuer", ctx: "kontext", versions: "versionen", compile: "kompiliere", log: "protokoll" }.freeze

# zjit: one instruction without its list; known by the parameter's name, and
# no next; include? for ==; a guard for :sure too; the result not remembered,
# and the constant not
MIKRO_ZJIT = lambda do |param: "known[dst] = :param if op == :Param && profile[left] == [Integer]", const: "known[dst] = :sure if op == :Const && left.is_a?(Integer)",
                        guards: "[left, right].uniq.select { |v| known[v] == :param }", sure: "known[dst] = :sure", list: "next guards.map { |v| [nil, :GuardType, v, :Fixnum] } + [[dst, fixnum_op(name), left, right]]"|
  "def specialize(hir, profile)\n  known = {}\n  hir.flat_map do |dst, op, *args|\n    left, name, right = args\n    #{param}\n    #{const}\n    if op == :SendWithoutBlock && fixnum_op(name) && known[left] && known[right]\n" \
    "      guards = #{guards}\n      #{sure}\n      #{list}\n    end\n    [[dst, op, *args]]\n  end\nend\n\nshow_hir specialize(to_hir(method(:area)), { w: [Integer], h: [Integer] })"
end
MIKRO_ZJIT_FEEDBACK = [
  [MIKRO_ZJIT.(list: "next guards.map { |v| [nil, :GuardType, v, :Fixnum] } + [dst, fixnum_op(name), left, right]"), 0],
  [MIKRO_ZJIT.(param: "known[left] = :param if op == :Param && profile[left] == [Integer]"), 1], [MIKRO_ZJIT.(list: "guards.map { |v| [nil, :GuardType, v, :Fixnum] } + [[dst, fixnum_op(name), left, right]]"), 1],
  [MIKRO_ZJIT.(param: "known[dst] = :param if op == :Param && profile[left].include?(Integer)"), 2],
  [MIKRO_ZJIT.(guards: "[left, right].uniq"), 3], [MIKRO_ZJIT.(const: "known[dst] = :param if op == :Const && left.is_a?(Integer)"), 3],
  [MIKRO_ZJIT.(sure: "# known[dst] = :sure"), 4], [MIKRO_ZJIT.(const: ""), 4]
].freeze
MIKRO_ZJIT_DE = { specialize: "spezialisiere", hir: "hir", profile: "profil", known: "bekannt", dst: "ziel", left: "links", right: "rechts", guards: "waechter", ":param": ":vermutet", ":sure": ":sicher",
                  show_hir: "zeige_hir", to_hir: "zu_hir", area: "flaeche", "w: [": "breite: [", "h: [": "hoehe: [" }.freeze

# gc: return for next; the references never followed, and only
# root's; true at the end, and for everything seen
MIKRO_GC = ->(*lines, last: "false") { %(require "objspace"\n\ndef reachable?(root, target)\n  marked = []\n  grey = [root]\n  until grey.empty?\n    obj = grey.shift\n#{lines.map { |line| "    #{line}\n" }.join}  end\n  #{last}\nend\n\nbox = ["Chunky", ["bacon"]]\nbox << box\nreachable?(box, box[1][0])) }
MIKRO_FOUND = "return true if obj.equal?(target)"
MIKRO_SKIP = "next if obj.is_a?(Module) || marked.any? { |m| m.equal?(obj) }"
MIKRO_FOLLOW = "grey.concat(Array(ObjectSpace.reachable_objects_from(obj)))"
MIKRO_GC_FEEDBACK = [
  [MIKRO_GC.(MIKRO_FOUND, MIKRO_SKIP.sub("next", "return false"), "marked << obj", MIKRO_FOLLOW), 0],
  [MIKRO_GC.(MIKRO_FOUND, MIKRO_SKIP, "marked << obj"), 1], [%(require "objspace"\n\ndef reachable?(root, target)\n  ObjectSpace.reachable_objects_from(root).any? { |obj| obj.equal?(target) }\nend\n\nbox = ["Chunky", ["bacon"]]\nbox << box\nreachable?(box, box[1][0])), 1],
  [MIKRO_GC.(MIKRO_FOUND, MIKRO_SKIP, "marked << obj", MIKRO_FOLLOW, last: "true"), 2], [MIKRO_GC.("return true if obj", MIKRO_FOLLOW), 2]
].freeze
MIKRO_GC_DE = { "reachable?(": "erreichbar?(", root: "wurzel", target: "ziel", marked: "markiert", grey: "grau", box: "kiste", bacon: "Speck" }.freeze

# as IN_GERMAN, for keys too that do not end in a letter ("embedded?(", "w: [")
MIKRO_GERMAN = ->(samples, words) { samples.map { |code, k| [code.gsub(/(?<!\w)(?:#{words.keys.map { |w| Regexp.escape(w.to_s) }.sort_by { |w| -w.length }.join("|")})(?:(?<=\W)|(?!\w))/) { |w| words[w.to_sym] }, k] }.freeze }

{ "mikro-parser" => [MIKRO_PARSER_FEEDBACK, MIKRO_PARSER_DE], "mikro-yarv" => [MIKRO_YARV_FEEDBACK, MIKRO_YARV_DE], "mikro-stack" => [MIKRO_STACK_FEEDBACK, MIKRO_STACK_DE],
  "mikro-closures" => [MIKRO_CLOSURES_FEEDBACK, MIKRO_CLOSURES_DE], "mikro-values" => [MIKRO_VALUES_FEEDBACK, MIKRO_VALUES_DE], "mikro-shapes" => [MIKRO_SHAPES_FEEDBACK, MIKRO_SHAPES_DE],
  "mikro-lookup" => [MIKRO_LOOKUP_FEEDBACK, MIKRO_LOOKUP_DE], "mikro-yjit" => [MIKRO_YJIT_FEEDBACK, MIKRO_YJIT_DE], "mikro-zjit" => [MIKRO_ZJIT_FEEDBACK, MIKRO_ZJIT_DE],
  "mikro-gc" => [MIKRO_GC_FEEDBACK, MIKRO_GC_DE] }.each do |id, (samples, words)|
  FEEDBACK_WRONG[id] = { "en" => samples, "de" => MIKRO_GERMAN.(samples, words) }
end
