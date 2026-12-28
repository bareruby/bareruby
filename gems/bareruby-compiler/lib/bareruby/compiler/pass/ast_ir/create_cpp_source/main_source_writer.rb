# frozen_string_literal: true

require_relative "block_binding"
require_relative "cpp_types"
require_relative "element_binding"
require_relative "ensure_paths"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          class MainSourceWriter # rubocop:disable Metrics/ClassLength -- one class writes every kind of node into main.cpp
            include CppTypes

            DECLARATIONS = [
              Compiler::ASTIR::BareRubyAST::VariableDefinitionNode, Compiler::ASTIR::BareRubyAST::ExceptionRegionNode,
              Compiler::ASTIR::BareRubyAST::EnvironmentNode
            ].freeze
            LOOPS = [Compiler::ASTIR::BareRubyAST::WhileNode, Compiler::ASTIR::BareRubyAST::UntilNode].freeze
            NAMED_DEFINITIONS = [
              Compiler::ASTIR::BareRubyAST::ClassNode, Compiler::ASTIR::BareRubyAST::ModuleNode
            ].freeze
            CLASS_DEFINITIONS = [*NAMED_DEFINITIONS, Compiler::ASTIR::BareRubyAST::SingletonClassNode].freeze
            COMPOUNDS = [
              *LOOPS, *CLASS_DEFINITIONS, Compiler::ASTIR::BareRubyAST::IfNode, Compiler::ASTIR::BareRubyAST::CaseNode,
              Compiler::ASTIR::BareRubyAST::AndNode, Compiler::ASTIR::BareRubyAST::OrNode,
              Compiler::ASTIR::BareRubyAST::StatementsNode, Compiler::ASTIR::BareRubyAST::AndWriteNode,
              Compiler::ASTIR::BareRubyAST::OrWriteNode, Compiler::ASTIR::BareRubyAST::BeginNode
            ].freeze
            STEPS = [
              *LOOPS, *CLASS_DEFINITIONS, Compiler::ASTIR::BareRubyAST::ReturnNode, Compiler::ASTIR::BareRubyAST::BreakNode,
              Compiler::ASTIR::BareRubyAST::NextNode, Compiler::ASTIR::BareRubyAST::NewInstanceNode,
              Compiler::ASTIR::BareRubyAST::BeginNode, Compiler::ASTIR::BareRubyAST::InterpolatedStringNode
            ].freeze
            CALLS = [
              Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode,
              Compiler::ASTIR::BareRubyAST::NewInstanceNode, Compiler::ASTIR::BareRubyAST::YieldNode,
              Compiler::ASTIR::BareRubyAST::ProcCallNode
            ].freeze
            LITERALS = [Compiler::ASTIR::BareRubyAST::ArrayNode, Compiler::ASTIR::BareRubyAST::RangeNode].freeze
            CREATIONS = [
              *LITERALS, Compiler::ASTIR::BareRubyAST::NewInstanceNode, Compiler::ASTIR::BareRubyAST::RaiseExceptionNode,
              Compiler::ASTIR::BareRubyAST::InterpolatedStringNode
            ].freeze
            CONSTANT_NODES = [
              Compiler::ASTIR::BareRubyAST::IntegerNode, Compiler::ASTIR::BareRubyAST::FloatNode,
              Compiler::ASTIR::BareRubyAST::TrueNode, Compiler::ASTIR::BareRubyAST::FalseNode,
              Compiler::ASTIR::BareRubyAST::NilNode, Compiler::ASTIR::BareRubyAST::SymbolNode,
              Compiler::ASTIR::BareRubyAST::StringNode
            ].freeze
            OPERATIONS = [*CALLS, *LITERALS, Compiler::ASTIR::BareRubyAST::PrimitiveCallNode].freeze
            BLOCK_LITERALS = [Compiler::ASTIR::BareRubyAST::BlockNode, Compiler::ASTIR::BareRubyAST::LambdaNode].freeze
            # The bodies of these nodes are written in functions of their own.
            CALLABLES = [Compiler::ASTIR::BareRubyAST::MethodDefinitionNode, *BLOCK_LITERALS].freeze
            BLOCK_CALLS = [Compiler::ASTIR::BareRubyAST::YieldNode, Compiler::ASTIR::BareRubyAST::ProcCallNode].freeze
            FUNCTION_KINDS = %i[def attr_reader attr_writer].freeze
            INSTANCE_VARIABLES = [
              Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode,
              Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode
            ].freeze
            STORAGE_TARGETS = [
              Compiler::ASTIR::BareRubyAST::GlobalVariableTargetNode, Compiler::ASTIR::BareRubyAST::ConstantTargetNode,
              Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode,
              Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode
            ].freeze
            OWNED_READS = [
              Compiler::ASTIR::BareRubyAST::ConstantReadNode, Compiler::ASTIR::BareRubyAST::ClassVariableReadNode
            ].freeze
            STATEFUL_TARGETS = [
              Compiler::ASTIR::BareRubyAST::ConstantTargetNode, Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode
            ].freeze
            # g++ compiles C++ with the GNU extensions by default, which also reserve typeof.
            KEYWORDS = %w[
              alignas alignof and and_eq asm auto bitand bitor bool break case catch char char8_t char16_t char32_t
              class co_await co_return co_yield compl concept const const_cast consteval constexpr constinit continue
              decltype default delete do double dynamic_cast else enum explicit export extern false float for friend
              goto if inline int long mutable namespace new noexcept not not_eq nullptr operator or or_eq private
              protected public register reinterpret_cast requires return short signed sizeof static static_assert
              static_cast struct switch template this thread_local throw true try typedef typeid typename typeof union
              unsigned using virtual void volatile wchar_t while xor xor_eq
            ].freeze
            # The names that the C functions of these methods have in CRuby.
            OPERATORS = {
              :[] => "aref", :[]= => "aset", :== => "eq", :=== => "eqq", :!= => "not_equal", :! => "not",
              :=~ => "match", :!~ => "not_match", :<=> => "cmp", :< => "lt", :<= => "le", :> => "gt", :>= => "ge",
              :+ => "plus", :- => "minus", :* => "mul", :/ => "div", :% => "modulo", :** => "pow", :<< => "lshift",
              :>> => "rshift", :& => "and", :| => "or", :^ => "xor", :~ => "comp", :+@ => "uplus", :-@ => "uminus"
            }.freeze
            # The chains with these names are written as statements of their own, so each one gives back the regions
            # that it takes. Any other chain is a part of a statement, which takes the regions for it.
            STATEMENT_CHAINS = %i[statements subsequent else_clause body right rescue_clauses ensure_clause].freeze
            # The run that the jump on its way goes to.
            WAITING_RUN = "::BareRuby::jump.running"
            Logical = Data.define(:and_node, :prefix, :left, :type, :right, :code, :pure)
            Storage = Data.define(:name, :type, :initialized)

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one line makes each state that the writer reads
            def initialize(root, reachable_code, native_headers, object_moves, raising_code)
              @root = root
              @reachable_code = reachable_code
              @native_headers = native_headers
              @object_moves = object_moves
              @raising_code = raising_code
              @leaving_code = LeavingCode.new(root, reachable_code)
              @jump_values = {}
              @empty_values = {}
              @running_names = {}.compare_by_identity
              @clause_runs = {}.compare_by_identity
              @program = nil
              @names = {}.compare_by_identity
              @members = {}.compare_by_identity
              @region_pointers = {}.compare_by_identity
              @name_count = 0
              @storages = {}
              @strings = {}
              @destinations = {}.compare_by_identity
              @labels = {}.compare_by_identity
              @choices = {}.compare_by_identity
              @method = nil
              @function = nil
              @rooms = []
              @contents = {}.compare_by_identity
              @declared = {}.compare_by_identity
              @guarded = {}.compare_by_identity
              @tops = {}.compare_by_identity
              @frame_regions = nil
              @loops = []
              @areas = []
              @ensures = []
              @retries = {}.compare_by_identity
              collect_nodes
            end

            def source
              @terminates = false
              namespace = namespace_lines
              regions = region_lines(@root.programs, "  ")
              main = ["int main() {", "  ::BareRuby::aot::Object main_object{};", *regions, *program_block_lines, "}"]
              "#{[*include_lines, "", *symbol_table_lines, *string_lines, *namespace, "", *main].join("\n")}\n"
            end

            def arrays? = capacities.any?

            # The functions written by hand read the names, and the generated code uses the IDs alone.
            def symbols? = symbol_names.any? || @native_headers.symbols?

            def strings?
              nodes = [Compiler::ASTIR::BareRubyAST::StringNode, Compiler::ASTIR::BareRubyAST::InterpolatedStringNode]
              descendants(@root.programs).any? { any_kind?(it, nodes) } || @native_headers.strings?
            end

            def procs? = @literals.any?

            def jumps? = @leaving_code.any?

            # The functions written by hand read and write the data members of these structs.
            def objects_header
              members = instance_variables
              types = definition_order(@native_headers.exposed_types, members)
              definitions = types.flat_map { struct_definition(it, members) }
              includes = [*("array.hpp" if arrays?), *("string.hpp" if strings?),
                          *("moving.hpp" if types.any? { @object_moves.movable?(it) })]
              lines = ["namespace BareRuby::aot {", *pointed_declarations(types, members), *definitions, "}"]
              header_text([*includes.map { "#include \"#{it}\"" }, "", *lines])
            end

            private

            def symbol_names
              @symbol_names ||= begin
                symbols = descendants(@root.programs).grep(Compiler::ASTIR::BareRubyAST::SymbolNode)
                symbols.to_h { [it.id, it.value.name] }.sort.map(&:last)
              end
            end

            # The ID of a symbol is the index of its name. ID 0 stands for nil and has no name.
            def symbol_table_lines
              return [] unless symbols?

              entries = ["", *symbol_names].map { "  {#{string_literal(it)}, #{it.bytesize}}," }
              ["const ::BareRuby::SymbolName BareRuby::symbol_names[] = {", *entries, "};", ""]
            end

            # These objects have no writer, so a chip can keep them in its read-only memory.
            def string_lines
              return [] if @strings.empty?

              definitions = @strings.map do |(_path, _offset, bytes), name|
                "const ::BareRuby::String #{name}{#{string_literal(bytes)}, #{bytes.bytesize}};"
              end
              ["namespace BareRuby::aot {", *definitions, "}", ""]
            end

            # Each evaluation of one literal gives the same object, also where a method is written once for each type of
            # its arguments, and another literal with the same content gives another object.
            def string_address(node)
              span = node.span
              "&::BareRuby::aot::#{@strings[[span.path, span.start_offset, node.value]] ||= numbered("string")}"
            end

            # The region of an array has room for the elements of its literal, which a method may write into a region
            # that its callers pass.
            def capacities = @capacities ||= pass_capacities(literal_capacities, region_arguments)

            def literal_capacities
              arrays = descendants(@root.programs).grep(Compiler::ASTIR::BareRubyAST::ArrayNode).select(&:region)
              arrays.to_h { [it.region, chain(it.elements).size] }.compare_by_identity
            end

            def region_arguments
              passing = [*CALLS, Compiler::ASTIR::BareRubyAST::RaiseExceptionNode,
                         Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode, Compiler::ASTIR::BareRubyAST::FailureNode]
              nodes = [*descendants(@root.programs), *descendants(@root.failures)]
              nodes.select { any_kind?(it, passing) }.flat_map { chain(it.region_arguments) }
            end

            def pass_capacities(capacities, arguments)
              passed, waiting = arguments.partition { capacities.key?(it.parameter) }
              return capacities if passed.empty?

              passed.each { capacities[it.region] = capacities[it.parameter] }
              pass_capacities(capacities, waiting)
            end

            def collect_nodes
              collect_blocks
              @structs = struct_names
              @failures = chain(@root.failures).reject { it.body.after.body.before.failure_class }
              @used_regions = identities(used_regions)
              @moved_strings = identities(moved_strings)
              @passed_variables = identities(passed_variables(@root))
            end

            def moved_strings
              owners = descendants(@root.programs).select { it.sub_code_blocks[:moved_regions] }
              owners.flat_map { moved_regions(it) }.select { it.type == :String }
            end

            def identities(nodes) = nodes.to_h { [it, true] }.compare_by_identity

            def collect_blocks
              @environments = program_environments
              @literals = numbered_literals
              @block_parameters = method_block_parameters
              @assigned_blocks = assigned_blocks
            end

            def program_environments
              terminals = descendants(@root.programs).flat_map { it.sub_code_blocks.values }
              [@root.programs, *terminals].flat_map { environments(it) }.to_h { [environment_type(it), it] }
            end

            def method_block_parameters
              methods = descendants(@root.programs).grep(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              methods.flat_map { chain(it.block_parameter) }.to_h { [it.variable, it] }.compare_by_identity
            end

            # The parameters of the block variables that a method assigns.
            def assigned_blocks
              targets = descendants(@root.programs).grep(Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode)
              variables = targets.map(&:variable).select { @block_parameters.key?(it) }
              variables.to_h { [it, @block_parameters[it]] }.compare_by_identity
            end

            # The number 0 is the one of nil.
            def numbered_literals
              literals = descendants(@root.programs).select { any_kind?(it, BLOCK_LITERALS) }
              literals.select { @reachable_code.visited?(it) }.each.with_index(1).to_h.compare_by_identity
            end

            def include_lines
              exceptions = raises?
              provided = ["nilable.hpp", *("exception.hpp" if exceptions), *optional_headers]
              names = [*provided, *@native_headers.names]
              standard = ["#include <cstdint>", *("#include <exception>" if @terminates && !exceptions)]
              [*standard, *names.map { "#include \"#{it}\"" }]
            end

            def optional_headers
              headers = { "array.hpp" => arrays?, "string.hpp" => strings?, "symbol_table.hpp" => symbols?,
                          "proc.hpp" => procs?, "moving.hpp" => @object_moves.any?, "jump.hpp" => jumps? }
              headers.select { |_name, used| used }.keys
            end

            # C++ may stop the program without leaving the functions an exception goes through, so main takes every
            # exception that the program does not.
            def program_block_lines
              lines = evaluated(@root.programs).flat_map { program_lines(it) }
              return lines unless raises?

              ["  try {", *lines.map { "  #{it}" }, "  } catch (...) {", "    std::terminate();", "  }"]
            end

            def raises?
              @failures.any? || descendants(@root.programs).any? { raising?(it) }
            end

            # A C++ function raises the exceptions that its native_def names.
            def raising?(node)
              case node
              in Compiler::ASTIR::BareRubyAST::RaiseExceptionNode | Compiler::ASTIR::BareRubyAST::RescueNode
                @reachable_code.visited?(node)
              in Compiler::ASTIR::BareRubyAST::MethodDefinitionNode
                @reachable_code.method?(node) && chain(node.raises).any?
              else false
              end
            end

            # A declaration in a chain is not one of the statements or elements of the chain.
            def chain(terminal)
              nodes(terminal).reject { any_kind?(it, DECLARATIONS) }
            end

            def environments(terminal) = nodes(terminal).grep(Compiler::ASTIR::BareRubyAST::EnvironmentNode)

            def variables(terminal) = nodes(terminal).grep(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)

            def nodes(terminal)
              nodes = []
              node = terminal.after
              until node.terminal?
                nodes << node
                node = node.after
              end
              nodes
            end

            # Nothing runs after a node that does not complete, so it is the last one written.
            def evaluated(terminal)
              nodes = chain(terminal)
              nodes.take((nodes.index { !@reachable_code.completes?(it) } || nodes.size) + 1)
            end

            def skipped?(terminal) = @reachable_code.skipped?(terminal)

            def completes?(terminal) = chain(terminal).all? { @reachable_code.completes?(it) }

            # The evaluation of a value that nothing uses is written only for its side effects.
            def effects(terminal) = evaluated(terminal).reject { pure?(it) }

            def effect_lines(terminal, indent) = effects(terminal).flat_map { statement_lines(it, nil, indent) }

            # Only one side of a branch runs when the condition always turns out the same, and a call in
            # the other side may have no callee, so the side that runs is written without a C++ if.
            def one_sided?(node) = [node.statements, node.subsequent].any? { skipped?(it) }

            def running_side(node) = skipped?(node.statements) ? node.subsequent : node.statements

            def passed_variables(node)
              passed = case node
                       in Compiler::ASTIR::BareRubyAST::ArgumentNode then [node.parameter].compact
                       in Compiler::ASTIR::BareRubyAST::CallNode then [*nil_path(node)&.last]
                       else []
                       end
              children = node.sub_code_blocks.each_value.flat_map { chain(it) }
              [*passed, *children.flat_map { passed_variables(it) }]
            end

            def function_definitions
              descendants(@root.programs).select { function?(it) && @reachable_code.method?(it) }
            end

            def any_kind?(node, classes) = classes.any? { node.is_a?(it) }

            def class_definition?(node) = any_kind?(node, CLASS_DEFINITIONS)

            def function?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode) && FUNCTION_KINDS.include?(node.kind) &&
                !self_variable(node.body.after).type.nil?
            end

            # An expanded call adds its own self to the scope around it, after the variables that the scope had.
            def self_variable(scope)
              variable = scope.variables.after
              variable if variable in { name: :self }
            end

            def function_name(name)
              OPERATORS.fetch(name) { name.to_s.sub(/\?\z/, "_p").sub(/!\z/, "_bang").sub(/=\z/, "_set") }
            end

            def namespace_lines
              failures = named_failures
              functions = named_functions
              blocks = named_block_functions
              add_storages
              lines = [*struct_lines, *storage_lines, *jump_value_lines_of_program, *visit_lines]
              lines.concat(callable_lines(failures, functions, blocks))
              qualify_storages
              ["namespace BareRuby::aot {", *lines, "}", *holder_lines, *block_visit_lines]
            end

            # A jump waits for its target here, and only one jump waits at a time.
            def jump_value_lines_of_program
              return [] unless jumps?

              values = @leaving_code.all_targets.filter_map { jump_value(it) }.uniq
              values.flat_map { |_, name, type| [declaration(name.delete_prefix("::BareRuby::aot::"), type), *empty_line(type)] }
            end

            def empty_line(type)
              return unless visited?(type)

              @empty_values[type] = numbered("empty_value")
              declaration(@empty_values.fetch(type), type)
            end

            def holder_lines
              types = @object_moves.holders.map { struct_type(it) }
              return [] if types.empty?

              steps = %w[drop detach].map do |step|
                "void #{step}_holders() { #{types.map { "#{step}<#{it}>();" }.join(" ")} }"
              end
              ["namespace BareRuby::moving {", *steps, "}"]
            end

            # The number of its literal tells the environment that a Proc refers to.
            def block_visit_lines
              environments = @object_moves.movable_environments
              return [] if environments.empty?

              cases = environments.flat_map { block_visit_cases(it) }
              ["namespace BareRuby::moving {", "void visit(Proc& block) {", "  switch (block.literal) {", *cases, "  }",
               "}", "}"]
            end

            def block_visit_cases(environment)
              numbers = @literals.select { |literal, _number| literal.environment.equal?(environment) }.values
              return [] if numbers.empty?

              type = struct_type(environment_type(environment))
              [*numbers.map { "    case #{it}:" }, "      return visit_environment<#{type}>(block);"]
            end

            # A move follows the references in every object that it reaches.
            def visit_lines
              members = instance_variables
              types = @structs.keys.select { @object_moves.movable?(it) }
              functions = types.flat_map { visit_function(@structs.fetch(it), visited_members(it, members), "object.") }
              copies = @object_moves.movable_environments.flat_map { ended_copy_lines(it) }
              [*functions, *copies, *(stored_visit_lines if @object_moves.stored?), *raised_visit_lines]
            end

            # An environment moves when the place that its jumps go to ends. A return copies it before the C++ object
            # that tells the end of the place does its work.
            def ended_copy_lines(environment)
              return [] unless jumps?

              variables = environment.variables.select { @leaving_code.ending?(it) }
              return [] if variables.empty?

              name = @structs.fetch(environment_type(environment))
              ["void* copy_object(const #{name}& object, void* place) {",
               "  auto* copy = static_cast<#{name}*>(std::memcpy(place, &object, sizeof(object)));",
               *variables.map { "  copy->#{@members.fetch(it)} = false;" }, "  return copy;", "}"]
            end

            # A C++ catch clause for every class does not tell the class, so this function raises the exception again.
            def raised_visit_lines
              classes = raised_classes.select { @structs.key?(it) && visited?(it) }
              return [] if classes.empty?

              @raised_visit = numbered("visit_raised")
              clauses = classes.sort_by { -@native_headers.exposed_ancestors(it).size }.flat_map do |type|
                ["  } catch (#{struct_type(type)}* exception) {", "    ::BareRuby::moving::visit_exception(exception);"]
              end
              ["void #{@raised_visit}() {", "  try {", "    throw;", *clauses, "  } catch (...) {}", "}"]
            end

            def raised_classes
              nodes = [*descendants(@root.programs), *descendants(@root.failures)]
              kinds = [Compiler::ASTIR::BareRubyAST::RaiseExceptionNode, Compiler::ASTIR::BareRubyAST::RescueNode]
              nodes.select { any_kind?(it, kinds) }.filter_map(&:exception_class).uniq
            end

            # One object stands for every variable that lasts until the program ends.
            def stored_visit_lines
              @stored_root = numbered("storages")
              names = @storages.each_value.select { it.name && visited?(it.type) }.map(&:name)
              struct = "Storages_#{@stored_root[/\d+\z/]}"
              definition = "struct #{struct} : ::BareRuby::moving::Movable {} #{@stored_root}{};"
              [definition, *visit_function(struct, names, "")]
            end

            def visit_function(struct, members, prefix)
              parameter = "#{struct}&#{" object" unless prefix.empty? || members.empty?}"
              visits = members.map { "  ::BareRuby::moving::visit(#{prefix}#{it});" }
              ["void visit_references(#{parameter}) {", *visits, "}"]
            end

            def visited_members(type, members)
              types = if range?(type) then %w[begin end].zip(end_types(type))
                      elsif @environments.key?(type) then environment_members(@environments.fetch(type))
                      else object_members(type, members)
                      end
              types.select { visited?(it.last) }.map(&:first)
            end

            def object_members(type, members)
              owners = [type, *@native_headers.exposed_ancestors(type)]
              members.values_at(*owners).compact.flatten.map { [field_name(it.name), it.type] }.uniq
            end

            def environment_members(environment)
              keys = environment_keys(environment).select { @members.key?(it) && !region?(it) }
              members = keys.map { [@members.fetch(it), key_type(it)] }
              environment.outer ? [*members, ["outer", environment_type(environment.outer)]] : members
            end

            def visited?(type)
              !valueless?(type) && (instance?(type) || proc?(type)) && @object_moves.movable?(type)
            end

            def callable_lines(failures, functions, blocks)
              declarations = [*failures.map { failure_declaration(it) }, *functions.map { function_declaration(it) },
                              *blocks.map { block_function_declaration(*it) }]
              [*declarations, *failures.flat_map { failure_lines(it) }, *functions.flat_map { function_lines(it) },
               *blocks.flat_map { block_function_lines(*it) }]
            end

            # Each class whose instances the program creates has its own struct, and so does each pair of types of the
            # ends of a range, since the value of a variable is never an instance of one class at one time and of
            # another class at another time.
            def struct_names
              names = [:Object, *@native_headers.exposed_types].to_h { [it, it.to_s] }
              [*descendants(@root.programs), *descendants(@root.failures)].each do |node|
                type = created_type(node)
                names[type] ||= numbered(struct_name(type)) if type
              end
              @environments.each_key { names[it] = numbered("Environment") }
              names
            end

            # A C++ function may raise an exception that no Ruby code creates.
            def created_type(node)
              case node
              in Compiler::ASTIR::BareRubyAST::NewInstanceNode | Compiler::ASTIR::BareRubyAST::RangeNode
                instance_type(node) if node.region
              in Compiler::ASTIR::BareRubyAST::RaiseExceptionNode |
                 Compiler::ASTIR::BareRubyAST::RescueNode then node.exception_class
              else nil
              end
            end

            def struct_name(type) = range?(type) ? "Range" : type[/[^:]+\z/]

            # A method that creates an instance only on some of its ways may return nil, but its region never holds nil.
            def instance_type(node) = non_nil_type(node.region.type)

            # A data member may point to a struct that is defined after it.
            def struct_lines
              members = instance_variables
              types = @structs.keys.reject { @native_headers.exposed?(it) }
              names = @structs.values_at(*types - [:Object])
              [*names.map { "struct #{it};" }, *types.flat_map { struct_definition(it, members) }]
            end

            def struct_definition(type, members)
              nested = @native_headers.exposed_types.select { enclosing_types(it).last == type }
              lines = [*nested.map { "  struct #{it.to_s.split("::").last};" }, *data_members(type, members)]
              name = @structs.fetch(type)
              bases = base_types(type)
              name += " : #{bases.join(", ")}" if bases.any?
              lines.empty? ? ["struct #{name} {};"] : ["struct #{name} {", *lines, "};"]
            end

            # The struct of an ancestor that is movable already gives the data member for moves.
            def base_types(type)
              ancestors = @native_headers.exposed_ancestors(type)
              bases = ancestors.last(1).map { struct_type(it) }
              movable = @object_moves.movable?(type) && ancestors.none? { @object_moves.movable?(it) }
              movable ? [*bases, "::BareRuby::moving::Movable"] : bases
            end

            def pointed_declarations(types, members)
              pointed = types.flat_map { members.fetch(it, []) }.map { pointed_type(it.type) } & @structs.keys
              @structs.values_at(*pointed).grep_v(/::/).map { "struct #{it};" }
            end

            # C++ names a nested struct only after the definition of the struct around it.
            def definition_order(types, members, visited = [])
              types.flat_map do |type|
                next [] if visited.include?(type)

                visited << type
                pointed = members.fetch(type, []).map { pointed_type(it.type) }.select { @native_headers.exposed?(it) }
                outer = [*@native_headers.exposed_ancestors(type), *[type, *pointed].flat_map { enclosing_types(it) }]
                [*definition_order(outer, members, visited), type]
              end
            end

            def data_members(type, members)
              return range_fields(type) if range?(type)
              return environment_fields(@environments.fetch(type)) if @environments.key?(type)

              fields(members.fetch(type, []))
            end

            # The variables of the scopes that one environment serves may have the same name. A key is a variable, or
            # the parameter of a block variable that is assigned, which stands for the block that the call passed.
            def environment_fields(environment)
              fields = named_members(environment).map { "  #{member_declaration(it)}" }
              fields << "  #{struct_type(environment_type(environment.outer))}* outer{};" if environment.outer
              fields
            end

            def named_members(environment)
              keys = environment_keys(environment).reject { valueless?(key_type(it)) }
              keys.each { @members[it] = numbered(it == key_variable(it) ? variable_name(it) : "block") }
            end

            # The objects that a block stores in the variables outside of it live in regions outside of it.
            def member_declaration(key)
              return "#{region_type(key)}* #{@members.fetch(key)}{};" if region?(key)

              declaration(@members.fetch(key), key_type(key))
            end

            def region?(key)
              key.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode) && key.sub_code_block_name != :variables
            end

            def environment_keys(environment) = environment.variables.flat_map { [it, *@assigned_blocks[it]] }

            def key_variable(key) = key.is_a?(Compiler::ASTIR::BareRubyAST::ParameterNode) ? key.variable : key

            def key_type(key) = key_variable(key).type

            # An end that is always nil has no C++ value, so it has no data member.
            def range_fields(type)
              members = %w[begin end exclude_end].zip([*end_types(type), :Bool])
              members.filter_map { |name, member| "  #{declaration(name, member)}" unless valueless?(member) }
            end

            def fields(nodes)
              types = nodes.to_h { [field_name(it.name), it.type] }
              types.map { |name, type| "  #{declaration(name, type)}" }
            end

            def instance_variables
              nodes = stored_variables
              places = nodes.select { in_method?(it) }.to_h { [[lexical_class(it), it.name], true] }
              nodes.group_by { member_owner(enclosing_self(it).type, it.name, places) }.each_value { check_types(it) }
            end

            # A variable whose type holds no C++ value has no data member.
            def stored_variables
              nodes = descendants(@root.programs).select { any_kind?(it, INSTANCE_VARIABLES) }
              nodes.reject { it.type.nil? || valueless?(it.type) }
            end

            # The statements of the top level run on one object only, so the subclasses do not have their variables.
            def in_method?(node)
              enclosing_self(node).parent.parent.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
            end

            # A function that takes an instance of an ancestor reads the variables that the methods of the ancestor use.
            def member_owner(type, name, places)
              @native_headers.exposed_ancestors(type).find do |ancestor|
                @native_headers.ancestors(ancestor).any? { places.key?([it, name]) }
              end || type
            end

            # One struct has one type for each data member, whatever subclass the instance is of.
            def check_types(nodes)
              nodes.group_by(&:name).each do |name, same|
                types = same.map(&:type).uniq
                next if types.one?

                span = same.find { it.type != types.first }.span
                raise Compiler::Error, "#{span.path}:#{span.start_line}: #{name} has the types #{types.join(", ")}"
              end
            end

            # The self of the default value of a parameter is the self of the method, whose scope is not around it.
            def enclosing_self(node)
              parent = node.parent
              scope = parent.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode) ? parent.body.after : parent
              variable = self_variable(scope) if scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode)
              variable || enclosing_self(parent)
            end

            # C++ rejects a data member named after a keyword. A name that is a keyword followed by underscores
            # takes one more underscore too, so that no two names meet.
            def field_name(name)
              name = name.to_s.delete_prefix("@")
              KEYWORDS.include?(name.sub(/_*\z/, "")) ? "#{name}_" : name
            end

            # A variable that was never assigned is nil, which is 2 for a Bool that may be nil.
            def declaration(name, type) = "#{cpp_type(type)} #{name}{#{"2" if type == :Bool?}};"

            # A node may take a second name, so the names are counted apart from the nodes that have one.
            def numbered(name) = "#{name}_#{@name_count += 1}"

            def named_failures
              @failures.each { @names[it] = numbered("fail_#{it.name[/[^:]+\z/]}") }
            end

            def failure_declaration(failure)
              "#{function_header(failure, variables(failure.region_parameters).map { parameter_type(it) })};"
            end

            # Every operation that fails with one class calls one function, which creates the exception.
            def failure_lines(failure)
              regions = name_variables(variables(failure.region_parameters))
              parameters = regions.map { "#{parameter_type(it)} #{@names[it]}" }
              @method = failure
              lines = framed_lines(failure, []) { failure_body_lines(failure.body.after.body) }
              ["#{function_header(failure, parameters)} {", *lines, "}"]
            end

            def failure_body_lines(body)
              regions = name_regions(nodes(body).select { exception_kind?(it) && it.type })
              lines = run_lines(@method, [body], "  ") { creation_lines(body.before, {}, "  ") }
              [*region_lines(body, "  "), *regions.map { "  #{allocation(it)}" }, *lines]
            end

            def failure_code(class_name, node)
              call = nodes(node.failures).find { it.callee.name == class_name && @names.key?(it.callee) }
              return "::BareRuby::aot::#{@names.fetch(call.callee)}(#{failure_arguments(call).join(", ")})" if call

              @terminates = true
              "std::terminate()"
            end

            def failure_arguments(call)
              codes = region_codes(call, (unused_code(call) if @object_moves.candidates(call).any?))
              codes.values_at(*variables(call.callee.region_parameters))
            end

            def failing_value(class_name, type, node)
              code = failure_code(class_name, node)
              valueless?(type) ? code : default_after(code, type)
            end

            # Gives a value to a C++ expression that never completes, since its place needs one.
            def default_after(code, type) = "(#{code}, #{instance?(type) ? "nullptr" : "#{cpp_type(type)}{}"})"

            def check_code(passes, class_name, node)
              "(#{passes} ? static_cast<void>(0) : #{failure_code(class_name, node)})"
            end

            def check_line(fails, class_name, indent, node)
              "#{indent}if (#{fails}) #{failure_code(class_name, node)};"
            end

            def named_functions
              function_definitions.each { @names[it] = numbered(function_name(it.name)) }
            end

            # Each call passes a block its own number of arguments, so the calls of one block may reach several
            # C++ functions, one for each set of the parameters that take a value.
            def named_block_functions
              @block_names = {}.compare_by_identity
              block_functions.each do |literal, binding|
                (@block_names[literal] ||= {})[binding.variant] = numbered("block")
              end
            end

            def block_functions
              calls = descendants(@root.programs).select { any_kind?(it, BLOCK_CALLS) }
              reached = calls.select { @reachable_code.visited?(it) }
              bindings = reached.flat_map { |node| called_literals(node).map { [it, BlockBinding.new(node, it)] } }
              bindings.uniq { |literal, binding| [literal, binding.variant] }
            end

            def called_literals(node) = reached_literals(node).select { accepts?(it, node) }

            # InferTypes may leave the blocks of copies that are no longer in the tree among the callees.
            def reached_literals(node) = node.callees.select { @literals.key?(it) }

            def accepts?(literal, node) = @reachable_code.accepts?(literal, chain(node.arguments).map(&:name))

            def add_storages
              nodes = descendants(@root.programs)
              nodes.select { any_kind?(it, NAMED_DEFINITIONS) }.each { add_class(it) }
              nodes.select { any_kind?(it, STORAGE_TARGETS) && defines_storage?(it) }.each { name_storage(it) }
            end

            def descendants(terminal)
              chain(terminal).flat_map { [it, *it.sub_code_blocks.each_value.flat_map { |block| descendants(block) }] }
            end

            # A constant that names a class always has a value, since its class exists from the start of the program.
            # It has no storage until name_storage finds an assignment that may give it nil.
            #
            # The path of a definition has no types, so the full name of the class tells which class has the constant.
            # A class in a branch has no name, because InferTypes does not define it.
            def add_class(node)
              type = self_variable(node.body.after).type
              return unless type

              owner = class_name(type)[/\A(.+)::/, 1]&.to_sym || :Object
              @storages[[owner, node.constant_path.after.name]] = Storage.new(nil, type, "true")
            end

            # The type of an assignment to a class variable covers every class it may write to, so the storage of
            # a class takes its type from the assignments whose search starts at that class. An instance variable
            # belongs to its self, so it is a storage of the program only where self is a class or module.
            def defines_storage?(target)
              return false if target.type.nil?

              case target
              in Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode
                target.owners.first == lexical_class(target, NAMED_DEFINITIONS)
              in Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode then class_value?(enclosing_self(target).type)
              else true
              end
            end

            # A global or instance variable that was never assigned is nil, so it has no variable that tells whether
            # it was.
            # rubocop:disable-next Metrics/AbcSize -- one method decides which variables have a storage and a state
            def name_storage(target)
              key = storage_key(target)
              type = target.type
              known = @storages[key]
              stateful = known.nil? && any_kind?(target, STATEFUL_TARGETS)
              return if known&.name || (!stateful && valueless?(type))

              name = @names[target] = numbered(target.name.to_s.delete("$@"))
              @storages[key] = Storage.new(name, type, stateful ? "#{name}_initialized" : known&.initialized)
            end

            def storage_key(target)
              case target
              in Compiler::ASTIR::BareRubyAST::GlobalVariableTargetNode[name:] then name
              in Compiler::ASTIR::BareRubyAST::ConstantTargetNode[name:] then [constant_owner(target), name]
              in Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode[name:, owners:] then [owners.first, name]
              in Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode[name:]
                [enclosing_self(target).type, name]
              end
            end

            def constant_owner(target)
              return lexical_class(target) unless target.qualified

              target.receiver.after.terminal? ? :Object : class_name(chain_type(target.receiver))
            end

            def lexical_class(node, definitions = CLASS_DEFINITIONS)
              node = node.parent
              node = node.parent until node.nil? || any_kind?(node, definitions)
              node ? class_name(self_variable(node.body.after).type) : :Object
            end

            def class_name(type) = non_nil_type(type).to_s.delete_prefix("#<Class:").delete_suffix(">").to_sym

            def storage_lines
              @storages.each_value.select(&:name).flat_map do |storage|
                next "bool #{storage.name}{true};" if storage.initialized == "true"

                type = storage.type
                value = declaration(storage.name, type) unless valueless?(type)
                [value, ("bool #{storage.initialized}{};" if storage.initialized)].compact
              end
            end

            def qualify_storages
              @storages.transform_values! do |storage|
                next storage unless storage.name

                name, initialized = [storage.name, storage.initialized].map { it && it != "true" ? "::BareRuby::aot::#{it}" : it }
                storage.with(name:, initialized:)
              end
            end

            def function_declaration(method)
              "#{function_header(method, parameter_variables(method).map { parameter_type(it) })};"
            end

            def parameters(method) = [*chain(method.positional_parameters), *chain(method.keyword_parameters)]

            # Calls that pass different parameters call different copies of a method, so a parameter that no
            # argument of the program passes is a local variable that always takes its default value.
            def bound_variables(method)
              return [self_variable(method.body.after), *parameters(method).map(&:variable)] if native?(method)

              passed = parameters(method).map(&:variable).select { @passed_variables.key?(it) }
              [self_variable(method.body.after), *variables(method.region_parameters), *passed, *block_variable(method)]
            end

            def block_variable(method) = chain(method.block_parameter).map(&:variable)

            def native?(method) = method.kind == :native_def

            def parameter_variables(method) = bound_variables(method).reject { valueless?(it.type) }

            def function_header(method, parameters, name = @names.fetch(method))
              attribute = "[[noreturn]] " if method.return_variable.type == :never && !@leaving_code.left?(method)
              "#{attribute}#{return_type(method)} #{name}(#{parameters.join(", ")})"
            end

            def block_function_declaration(literal, binding)
              "#{function_header(literal, block_parameter_types(literal, binding), block_name(literal, binding))};"
            end

            def environment_pointer(literal)
              "#{struct_type(environment_type(literal.environment))}*" if literal.environment
            end

            def block_parameters(binding) = binding.values.keys.reject { valueless?(it.type) }

            def block_parameter_types(literal, binding)
              values = binding.array_type ? [cpp_type(binding.array_type)] : []
              variables = [*variables(literal.region_parameters), *block_parameters(binding)]
              [*environment_pointer(literal), *variables.map { parameter_type(it) }, *values]
            end

            def block_name(literal, binding) = @block_names.fetch(literal).fetch(binding.variant)

            def block_function_lines(literal, binding)
              with_own_names do
                @areas = []
                @method = literal
                names = block_parameter_names(literal, binding)
                parameters = block_parameter_types(literal, binding).zip(names).map { it.join(" ") }
                lines = block_body_lines(literal, binding, names.last)
                ["#{function_header(literal, parameters, block_name(literal, binding))} {", *lines, "}"]
              end
            end

            # Each function of one block writes the same nodes, so the names that it gives them are forgotten after it.
            def with_own_names
              outer = [@names, @region_pointers, @contents, @declared, @tops]
              @names, @region_pointers, @contents, @declared, @tops = outer.map(&:dup)
              yield
            ensure
              @names, @region_pointers, @contents, @declared, @tops = outer
            end

            def block_parameter_names(literal, binding)
              environment = name_environments(literal) if literal.environment
              variables = name_variables([*variables(literal.region_parameters), *block_parameters(binding)])
              [*environment, *@names.values_at(*variables), *(numbered("values") if binding.array_type)]
            end

            # A block reaches the variables outside of it through its environment and the ones around that.
            def name_environments(literal)
              name = pointer = numbered("environment")
              environment = literal.environment
              while environment
                name_environment(environment, pointer, "#{pointer}->", environment_keys(environment))
                environment_keys(environment).select { region?(it) }.each { @region_pointers[it] = true }
                environment = environment.outer
                pointer = "#{pointer}->outer"
              end
              name
            end

            def name_environment(environment, pointer, access, variables)
              @names[environment] = pointer
              variables.each { @names[it] = "#{access}#{@members.fetch(it)}" if @members.key?(it) }
            end

            def block_body_lines(literal, binding, array)
              scope = literal.body.after
              variables = variables(scope.variables) - [*binding.values.keys, literal.return_variable]
              framed_lines(literal, variables) do |destination|
                callable_body_lines(scope.body, binding.omitted, destination) do
                  binding.array_type ? element_lines(literal, binding.array_type, array) : []
                end
              end
            end

            # A method without a value still moves its objects before it returns.
            def return_destination(definition)
              type = definition.return_variable.type
              [:return, type] unless valueless?(type) && @object_moves.moves(definition).empty?
            end

            def function_lines(method)
              @areas = []
              @method = method
              parameters = name_variables(parameter_variables(method)).map { "#{parameter_type(it)} #{@names[it]}" }
              declarations = passed_block_lines(method)
              lines = framed_lines(method, local_variables(method)) { method_lines(method, it) }
              ["#{function_header(method, parameters)} {", *declarations, *lines, "}"]
            end

            # A yield calls the block that the call passed, even after the method assigns its block variable.
            def passed_block_lines(method)
              taken_blocks(method).select { @assigned_blocks.key?(it) }.flat_map do |variable|
                name = @names[@assigned_blocks[variable]] = @names[variable]
                next [] if captured?(variable)

                @names[variable] = numbered(variable_name(variable))
                "  ::BareRuby::Proc #{@names[variable]}{#{name}};"
              end
            end

            # Memory from alloca lasts until the function returns, so the rooms that keep it are declared where no loop
            # declares them again.
            def roomed_lines(function, indent)
              outer = [@function, @rooms]
              @function = function
              @rooms = []
              lines = yield
              [*@rooms.map { "#{indent}::BareRuby::moving::Room #{it}{};" }, *lines]
            ensure
              @function, @rooms = outer
            end

            def framed_lines(definition, variables)
              outer = @frame_regions
              @frame_regions = []
              roomed_lines(definition, "  ") do
                scope_lines(definition.body.after, variables, "  ") do
                  lines = yield return_destination(definition)
                  [*owner_top_lines(definition, "  "), *frame_lines(definition), *lines]
                end
              end
            ensure
              @frame_regions = outer
            end

            # The objects of the function end with it, so the list of the objects that keep a moved one leaves them out.
            def frame_lines(definition)
              return [] unless framed?(definition)

              parts = [@frame_regions.map { @names.fetch(it) }, object_rooms]
              codes = parts.map { |names| "{#{names.map { "&#{it}" }.join(", ")}}" }
              ["  ::BareRuby::moving::Frame #{numbered("frame")}{#{codes.join(", ")}};"]
            end

            def framed?(definition)
              return false if @object_moves.holders.empty?
              return true if @frame_regions.any? || object_rooms.any?

              @object_moves.moves(definition).any?
            end

            # The bytes of strings keep no object.
            def object_rooms = @rooms - @contents.values

            def local_variables(method)
              variables(method.body.after.variables) - [*bound_variables(method), method.return_variable]
            end

            def method_lines(method, destination)
              # Ruby sets the keywords whose default values are literals before it evaluates any default value.
              literals = chain(method.keyword_parameters).select do |parameter|
                chain(parameter.value) in [node] and ReachableCode::LITERALS.include?(node.class)
              end
              omitted = (literals | parameters(method)).reject { @passed_variables.key?(it.variable) }
              callable_body_lines(method.body.after.body, omitted, destination)
            end

            # The block gives the lines that set the parameters before the default values run.
            def callable_body_lines(body, omitted, destination, &)
              return omitted_lines(omitted, body, &) unless omitted.all? { completes?(it.value) }

              area_lines(body, destination, completes?(body), "  ") do |held|
                run_lines(@method, [body], "  ") do
                  body_statement_lines(body, held, "  ") { parameter_lines(omitted, &) }
                end
              end
            end

            def parameter_lines(omitted)
              lines = block_given? ? yield : []
              [*lines, *omitted.flat_map { default_lines(it) }]
            end

            # A default value that does not complete keeps the body and the values after it from running.
            def omitted_lines(omitted, body, &)
              stop = omitted.index { !completes?(it.value) }
              area_lines(body, nil, false, "  ") do
                run_lines(@method, [body], "  ") do
                  [*opening_lines(body, "  "), *parameter_lines(omitted.take(stop + 1), &)]
                end
              end
            end

            def default_lines(parameter)
              body_lines(parameter.value, write_destination(variable_storage(parameter.variable)), "  ")
            end

            def element_lines(literal, type, array)
              parameters = chain(literal.positional_parameters)
              binding = ElementBinding.new(parameters, array, nilable?(type)) { numbered(it) }
              @temporaries.concat(binding.counts.keys.map { "int32_t #{it}{};" })
              [*binding.counts.map { |name, code| "  #{name} = #{code};" },
               *parameters.flat_map { element_line(it, binding, element_type(type)) }]
            end

            def element_line(parameter, binding, type)
              storage = variable_storage(parameter.variable)
              write = assignment(storage, binding.element(parameter), type) unless type == :never
              lines = ["  if (#{binding.condition(parameter)}) {", *("    #{write};" if write)]
              lines.concat(else_default_lines(parameter, binding)) unless parameter.value.after.terminal?
              [*lines, "  }"]
            end

            def else_default_lines(parameter, binding)
              condition = binding.default_condition(parameter)
              [condition ? "  } else if (#{condition}) {" : "  } else {", *default_lines(parameter).map { "  #{it}" }]
            end

            def write_destination(storage) = ([:assign, storage.name, storage.type] unless valueless?(storage.type))

            def variable_storage(variable) = Storage.new(@names[variable], variable.type, nil)

            def program_lines(program)
              @program = program
              scope = program.scope.after
              lines = roomed_lines(program, "    ") do
                scope_lines(scope, variables(scope.variables), "    ") { body_lines(scope.body, nil, "    ") }
              end
              ["  {", *lines, "  }", *label_lines(program, "  ")]
            end

            # The body of a class is written inside the scope around it, which goes on using its own self
            # and temporaries after the body. The block gives the lines of the body.
            def scope_lines(scope, variables, indent)
              outer = [@self_variable, @temporaries]
              @self_variable = self_variable(scope) || enclosing_self(scope.parent)
              @temporaries = []
              declarations = declaration_lines(variables, indent)
              statements = yield
              [*declarations, *@temporaries.map { "#{indent}#{it}" }, *statements]
            ensure
              @self_variable, @temporaries = outer
            end

            def class_lines(node, destination, indent)
              scope = node.body.after
              inner = "#{indent}  "
              lines = scope_lines(scope, variables(scope.variables), inner) do
                body_lines(scope.body, destination, inner)
              end
              lines.empty? ? [] : ["#{indent}{", *lines, "#{indent}}"]
            end

            # Branches take the destination of their value instead of becoming a conditional expression,
            # since a C++ conditional expression cannot hold a jump or a loop.
            def body_lines(terminal, destination, indent)
              area_lines(terminal, destination, completes?(terminal), indent) do |held|
                owner = retried_owner(terminal)
                next body_statement_lines(terminal, held, indent) unless owner

                begin_run_lines(owner, terminal, held, indent)
              end
            end

            # The begin that may run the chain again, when it moves objects at the end of a run.
            def retried_owner(terminal)
              owner = terminal.parent
              owner = owner.parent if rescue_clause?(owner) && terminal.sub_code_block_name == :statements
              return unless owner.is_a?(Compiler::ASTIR::BareRubyAST::BeginNode) && @object_moves.repeats?(owner)

              owner if %i[statements else_clause].include?(terminal.sub_code_block_name)
            end

            def begin_run_lines(owner, terminal, held, indent)
              regions = run_regions(owner, terminal)
              inside_loop(owner, regions, terminal) do
                run_lines(owner, [terminal], indent) do
                  lines = body_statement_lines(terminal, held, indent)
                  ended = completes?(terminal) && !return_destination?(held)
                  ended ? [*lines, *packing_lines(owner, regions, terminal, held, indent)] : lines
                end
              end
            end

            # The regions in the other parts of a begin have no object while one part runs.
            def run_regions(owner, chain)
              return moved_regions(owner) unless chain

              moved_regions(owner).reject { inside?(it, owner) && !inside_chain?(it, chain) }
            end

            # The regions of a chain are taken when the chain starts and given back on every way out of it other than an
            # exception, which still needs them. A chain that also puts a part of an outer object there keeps them.
            def area_lines(terminal, destination, completed, indent)
              regions = exception_regions(terminal)
              return leaving_lines(nil, destination, completed, indent) { yield it } if regions.empty?

              regions = name_regions(regions.select(&:type))
              area = terminal unless terminal.keeps_exception_region || packs_exceptions?(terminal)
              lines = within_area(area) { leaving_lines(area, destination, completed, indent) { yield it } }
              [*top_lines(terminal, indent), *regions.map { "#{indent}#{allocation(it)}" }, *lines]
            end

            # The end of a run first moves what the program still keeps, and then gives back the rest.
            def packs_exceptions?(terminal)
              owner = retried_owner(terminal) || terminal.parent
              @object_moves.repeats?(owner) && packs_raised?(owner)
            end

            def within_area(area)
              @areas.push(area) if area
              yield
            ensure
              @areas.pop if area
            end

            # The place where a begin starts, which the end of an exception that the begin takes gives back.
            def handling_area(begin_node)
              begin_node.rescue_clauses if begin_node.sub_code_blocks.each_value.none?(&:keeps_exception_region)
            end

            def top_lines(area, indent)
              @names.key?(area) ? ["#{indent}const std::size_t #{@names.fetch(area)} = ::BareRuby::exception_top;"] : []
            end

            def allocation(region)
              type = region_type(region)
              "#{type}* #{@names.fetch(region)} = ::BareRuby::allocate_exception<#{type}>();"
            end

            # The value may read an object in the regions that are given back, so a value to return is held before that.
            def leaving_lines(area, destination, completed, indent, &)
              returns = return_destination?(destination)
              return yield(destination) unless completed && (area || (returns && moving_method?))
              return returning_lines(area, destination.last, indent, &) if returns

              [*yield(destination), top_line(area, indent)]
            end

            def returning_lines(area, type, indent)
              held = [:assign, temporary([], type, "value"), type] unless valueless?(type)
              [*yield(held), *returned_move_lines(held, indent), *(top_line(area, indent) if area),
               "#{indent}return#{" #{held[1]}" if held};"]
            end

            def moving_method? = !@method.nil? && @object_moves.moves(@method).any?

            def returned_move_lines(held, indent, raised = nil)
              return [] unless moving_method?

              places = @loops.flat_map { |node, regions, chain| left_places(node, regions, chain) }
              places.concat(left_places(@method, moved_regions(@method), nil))
              roots = [*moved_roots(@method, held), *place_codes(passed_strings), *raised]
              ["#{indent}#{leaving_code(places.uniq, roots)};"]
            end

            # The memory that ends, or that the next run writes to. A string whose bytes move alone stays in its place.
            def left_places(owner, regions, chain)
              whole = regions.reject { exception_kind?(it) }.select { it.type.nil? || moves_whole?(owner, it) }
              places = [*place_codes(whole), *string_rooms(owner, chain)]
              places << string_room(owner) unless owner.equal?(@method)
              places << "::BareRuby::moving::raised_after(#{owner_top(owner)})" if packs_raised?(owner)
              places.uniq
            end

            # The owner moves objects that are in the area of the exceptions.
            def packs_raised?(owner) = moved_regions(owner).any? { exception_kind?(it) }

            def exception_kind?(region) = region.is_a?(Compiler::ASTIR::BareRubyAST::ExceptionRegionNode)

            def owner_top(owner) = @tops[owner] ||= numbered("top")

            def owner_top_lines(owner, indent)
              @tops.key?(owner) ? ["#{indent}const std::size_t #{@tops[owner]} = ::BareRuby::exception_top;"] : []
            end

            def moves_whole?(owner, region)
              owner.equal?(@method) ? region.sub_code_block_name != :region_parameters : inside?(region, owner)
            end

            def place_codes(regions) = regions.map { region_code(it) }

            # The caller gave the place of these strings, so only their bytes leave the method.
            def passed_strings = moved_regions(@method).reject { moves_whole?(@method, it) }

            def string_rooms(owner, chain)
              makers = @object_moves.string_makers(owner).select { @reachable_code.visited?(it) }
              makers.select! { inside_chain?(it, chain) } if chain
              makers.filter_map { string_room(it) }
            end

            def inside_chain?(node, terminal)
              return false if node.parent.nil?

              chain = node.parent.sub_code_blocks[node.sub_code_block_name]
              chain.equal?(terminal) || inside_chain?(node.parent, terminal)
            end

            # The room for the bytes that a node makes or receives.
            def string_room(node)
              if node.is_a?(Compiler::ASTIR::BareRubyAST::InterpolatedStringNode)
                return exception_kind?(node.region) ? nil : content_room(node)
              end

              receives_in_room?(node) ? region_code(node.received_region) : content_room(node)
            end

            def receives_in_room?(node) = !node.received_region.nil? && !exception_kind?(node.received_region)

            def content_room(node) = @contents[node] ||= new_room("contents")

            def new_room(prefix) = numbered(prefix).tap { @rooms << it }

            def root_codes(moves)
              moves.flat_map(&:destinations).uniq(&:object_id).flat_map { destination_codes(it) }
            end

            def destination_codes(destination)
              return ["&::BareRuby::aot::#{@stored_root}"] if destination.is_a?(Compiler::ASTIR::BareRubyAST::RootNode)

              visited?(destination.type) ? [@names.fetch(destination)] : []
            end

            # An exception that leaves the lines of the block first moves the objects that the owner still keeps. The
            # clause for it reads the regions of the terminals too, so C++ declares them before the lines.
            def run_lines(owner, terminals, indent)
              return yield unless owner && escapes?(owner)

              regions = terminals.flat_map { region_lines(it, indent) }
              terminals.flat_map { variables(it) }.each { @declared[it] = true }
              lines = yield
              leaving = escape_lines(owner, terminals, indent)
              [*regions, *(leaving.empty? ? lines : caught_lines(lines, leaving, indent))]
            end

            def escapes?(owner)
              @object_moves.moves(owner).any? && (@failures.include?(owner) || @raising_code.raises?(owner))
            end

            def escape_lines(owner, terminals, indent)
              return returned_move_lines(nil, indent, raised_root) if owner.equal?(@method)

              chain = terminals.first if owner.is_a?(Compiler::ASTIR::BareRubyAST::BeginNode)
              regions = run_regions(owner, chain)
              return [] unless packs?(owner, regions, chain)

              # The exception still needs its area, so this does not give the area back as packing_lines does.
              packed_lines(owner, regions, chain, [*moved_roots(owner, nil), *raised_root], indent)
            end

            def raised_root = ("::BareRuby::moving::Raised{::BareRuby::aot::#{@raised_visit}}" if @raised_visit)

            # The lines for the exception run before it goes on to the caller.
            def caught_lines(lines, leaving, indent)
              lines, leaving = [lines, leaving].map { |all| all.map { "  #{it}" } }
              ["#{indent}try {", *lines, "#{indent}} catch (...) {", *leaving, "#{indent}  throw;", "#{indent}}"]
            end

            def moved_roots(owner, held) = [*held_root(held), *root_codes(@object_moves.moves(owner))]

            # The call may end with a jump, whose value waits outside of the functions. Without a jump on its way, the
            # variable still has the value of an earlier jump, whose object may be gone.
            def waiting_roots(node)
              values = @leaving_code.targets(node).group_by { jump_value(it) }
              values.select { |value, _targets| value && visited?(value.last) }.map do |(_, name, type), targets|
                "(#{jump_test(targets)} ? #{name} : ::BareRuby::aot::#{@empty_values.fetch(type)})"
              end
            end

            def held_root(held) = (held[1] if held && visited?(held.last))

            def leaving_code(places, roots)
              "::BareRuby::moving::leave(#{["{#{places.join(", ")}}", *roots].join(", ")})"
            end

            def receiving_lines(node, roots, indent)
              name = receives_in_room?(node) ? region_code(node.received_region) : content_room(node)
              places = receiving_places(node)
              size = "::BareRuby::moving::received_size(#{places.join(", ")})" if places.any?
              ["#{indent}if (#{name}.small(#{size})) #{name}.start = __builtin_alloca(#{name}.grow());",
               "#{indent}#{"if (::BareRuby::moving::current.first != nullptr) " if @object_moves.maybe_empty?(node)}" \
               "::BareRuby::moving::receive#{"_all" if size}(#{[name, *places, *roots].join(", ")});"]
            end

            # Only a function that puts a string in the area of the exceptions tells its strings there from those of its
            # caller, so no other function keeps the top. The area is empty when the program starts.
            def receiving_places(node)
              return [] unless @object_moves.raised_string?(@function)

              [@function.equal?(@program) ? "0" : owner_top(@function), exception_kind?(node.received_region)]
            end

            # The callee moves its objects also when an exception leaves it.
            def received_lines(node, call, roots, indent)
              receiving = receiving_lines(node, [*roots, *waiting_roots(node)], indent)
              return [*call, *receiving] unless @raising_code.calls_raising?(node)

              [*caught_lines(call, receiving_lines(node, [*raised_root], indent), indent), *receiving]
            end

            def top_line(area, indent) = "#{indent}::BareRuby::exception_top = #{top_name(area)};"

            def top_name(area) = @names[area] ||= numbered("top")

            def name_regions(regions) = regions.each { @names[it] = numbered("region") }

            def exception_regions(terminal)
              return [] if skipped?(terminal)

              regions = nodes(terminal).select { exception_region?(it) && !@names.key?(it) }
              parts = chain(terminal).grep_v(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode).flat_map do |node|
                node.sub_code_blocks.except(*STATEMENT_CHAINS).values
              end
              [*regions, *parts.flat_map { exception_regions(it) }]
            end

            # The writer makes an environment with the other parts of its scope, so its region is always in use.
            def exception_region?(node)
              return false unless exception_kind?(node)

              node.type.nil? || @environments.key?(node.type) || @used_regions.key?(node)
            end

            def used_regions
              reached = descendants(@root.programs).select { @reachable_code.visited?(it) }
              reached.flat_map do |node|
                created = node.region if any_kind?(node, CREATIONS)
                failures = failures_of(node).select { @failures.include?(it.callee) }
                [created, *[node, *failures].flat_map { passed_regions(it) }].compact
              end
            end

            def failures_of(node) = (terminal = node.sub_code_blocks[:failures]) ? chain(terminal) : []

            def passed_regions(node)
              terminal = node.sub_code_blocks[:region_arguments]
              terminal ? chain(terminal).map(&:region) : []
            end

            # The block gives the lines of the default values, which may read the environment of the method.
            def body_statement_lines(terminal, destination, indent)
              *statements, last = evaluated(terminal)
              opening = opening_lines(terminal, indent)
              opening.concat(yield) if block_given?
              return [*opening, *value_lines(nil, :nil, destination, indent)] unless last

              destination = nil unless @reachable_code.completes?(last)
              lines = statements.flat_map { [*statement_lines(it, nil, indent), *receiver_check_lines(it, indent)] }
              return [*opening, *lines, *statement_lines(last, destination, indent)] unless checked_receiver(last)

              # A method with an empty body gives nil after the check of its receiver.
              [*opening, *lines, *statement_lines(last, nil, indent), *receiver_check_lines(last, indent),
               *value_lines(nil, :nil, destination, indent)]
            end

            def opening_lines(terminal, indent)
              [*region_lines(terminal, indent),
               *environments(terminal).flat_map { [*environment_lines(it, indent), *running_lines(it, indent)] }]
            end

            # The chain may run again with the same region, so the variables go back to nil. The variables that have a
            # name already are the ones that hold a value before the environment is made.
            def environment_lines(environment, indent)
              choice, region = environment_region(environment, indent)
              name = region.delete_prefix("&")
              object, access = region == name ? ["*#{name}", "#{name}->"] : [name, "#{name}."]
              values = kept_values(environment).map { |member, value| "#{access}#{member} = #{value}" }
              variables = environment.variables.reject { unchanging?(it) || region?(it) }
              name_environment(environment, region, access, variables)
              lines = ["#{object} = #{struct_type(environment_type(environment))}{}", *values,
                       *environment_holding_code(environment, region)]
              [*choice, *lines.map { "#{indent}#{it};" }]
            end

            # The choice reads the variables before the environment takes their values.
            def environment_region(environment, indent)
              return [[], region_code(environment.regions.first)] if @object_moves.candidates(environment).empty?

              choice = choice_line(environment, indent)
              name = numbered("environment")
              @temporaries << "#{struct_type(environment_type(environment))}* #{name}{};"
              regions = environment.regions.map { region_code(it) }.join(", ")
              chosen = "::BareRuby::moving::chosen({#{regions}}, #{@choices.fetch(environment)})"
              [[choice, "#{indent}#{name} = #{chosen};"], name]
            end

            # The place that a jump goes to runs until the scope of this C++ object ends.
            def running_lines(environment, indent)
              return [] unless jumps?

              variables = environment.variables.select { @leaving_code.ending?(it) }
              variables.map { "#{indent}::BareRuby::Running #{numbered("running")}{&#{@names.fetch(it)}};" }
            end

            def kept_values(environment)
              keys = environment_keys(environment).select { @members.key?(it) }
              held = keys.select { region?(it) || @names.key?(it) }
              values = held.map { [@members.fetch(it), region?(it) ? region_code(it) : @names.fetch(it)] }
              environment.outer ? [*values, ["outer", @names.fetch(environment.outer)]] : values
            end

            def unchanging?(variable) = variable.name == :self

            def region_lines(terminal, indent)
              regions = variables(terminal).reject { @object_moves.room?(it) || @declared.key?(it) || hoisted?(it) }
              regions.map { "#{indent}#{region_declaration(it)}" }
            end

            # An object that is still in the list of a function has to stay in its place until the function returns.
            def hoisted?(region)
              return false unless @frame_regions && @object_moves.holder?(region.type)

              @temporaries << region_declaration(region) unless @names.key?(region)
              true
            end

            def region_declaration(region)
              name_variables([region])
              @frame_regions << region if @frame_regions && @object_moves.holder?(region.type)
              "#{region_type(region)} #{@names[region]}{};"
            end

            def region_type(region)
              return struct_type(region.type) unless array?(region.type)

              "::BareRuby::ArrayRegion<#{element_cpp_type(region.type)}, #{capacities.fetch(region)}>"
            end

            # The function for a failure moves the objects that its exception stores, so the code that calls it takes
            # them.
            def statement_lines(node, destination, indent)
              return plain_statement_lines(node, destination, indent) unless unguarded?(node)

              @guarded[node] = true
              lines = plain_statement_lines(node, destination, indent).map { "  #{it}" }
              @guarded.delete(node)
              clauses = receiving_failures(node).flat_map { failure_clause_lines(it, indent) }
              ["#{indent}try {", *lines, *clauses, "#{indent}}"]
            end

            def failure_clause_lines(failure, indent)
              type = struct_type(failure.callee.body.after.body.before.exception_class)
              ["#{indent}} catch (#{type}*) {", *receiving_lines(failure, [*raised_root], "#{indent}  "),
               "#{indent}  throw;"]
            end

            def unguarded?(node) = receiving_failures(node).any? && !@guarded.key?(node)

            def receiving_failures(node)
              failures_of(node).select { @failures.include?(it.callee) && @object_moves.receives?(it) }
            end

            def plain_statement_lines(node, destination, indent)
              return compound_lines(node, destination, indent) if compound?(node)

              case node
              in Compiler::ASTIR::BareRubyAST::WriteNode if destination.nil? then write_lines(node, indent)
              in Compiler::ASTIR::BareRubyAST::ReturnNode then return_lines(node, indent)
              in Compiler::ASTIR::BareRubyAST::BreakNode | Compiler::ASTIR::BareRubyAST::NextNode
                jump_lines(node, indent)
              in Compiler::ASTIR::BareRubyAST::RetryNode then leave_lines(node, nil, indent)
              in Compiler::ASTIR::BareRubyAST::RaiseExceptionNode then raise_lines(node, indent)
              else delivery_lines(node, destination, indent)
              end
            end

            # A return at the top level ends only its file, so a C++ return, which would end the program, does not fit.
            def return_lines(node, indent)
              return departing_lines(node, indent) if @leaving_code.leaves?(node)
              return program_return_lines(node, indent) unless node.target

              destination = jump_destination(node)
              return ensured_jump_lines(node, destination, indent) if crossing(node)

              leaving_lines(@areas.first, destination, completes?(node.value), indent) do |held|
                body_lines(node.value, held, indent)
              end
            end

            def program_return_lines(node, indent)
              return ensured_jump_lines(node, nil, indent) if crossing(node)

              completed = completes?(node.value)
              lines = leaving_lines(@areas.first, nil, completed, indent) { effect_lines(node.value, indent) }
              return lines unless completed

              [*lines, *crossed_loop_lines(nil, nil, indent), "#{indent}#{leave_code(@program)};"]
            end

            def raise_lines(node, indent)
              values = evaluated_arguments(node)
              return values.flat_map { effect_lines(it, indent) } unless completes?(node.arguments)
              return creating_raise_lines(node, indent) if node.exception_class
              return existing_raise_lines(node, indent) if values.any?

              # The exception that a caller handles has no name here, and throw without an operand raises it again.
              checks = [check_line("::BareRuby::current == nullptr", :RuntimeError, indent, node)] unless handler?(node)
              [*checks, "#{indent}throw;"]
            end

            def evaluated_arguments(node) = evaluated(node.arguments).map(&:value)

            def handler?(node)
              name = node.sub_code_block_name
              node = node.parent
              return name == :statements if node.is_a?(Compiler::ASTIR::BareRubyAST::RescueNode)

              limits = [Compiler::ASTIR::BareRubyAST::MethodDefinitionNode, Compiler::ASTIR::BareRubyAST::BlockNode,
                        Compiler::ASTIR::BareRubyAST::LambdaNode]
              !node.nil? && !any_kind?(node, limits) && handler?(node)
            end

            def creating_raise_lines(node, indent)
              source = chain(node.arguments).first if node.nil_failure_class
              operands = raise_operands(node, source)
              lines, codes, evaluations = lowered_operands(operands, indent, [*tested_message(node, source)])
              lines += evaluations.map { "#{indent}#{it};" }
              lines << nil_source_line(node, source, codes, indent) if source
              [*lines, *creation_lines(node, codes, indent)]
            end

            # A test and the call of initialize both read a message that may be nil, so a temporary holds it.
            def tested_message(node, source)
              chain(node.arguments).last.value.before if source&.parameter || nil_paths?(node)
            end

            # The value that is checked keeps its own type, since the type of the parameter has no value for a branch
            # that gives nil.
            def raise_operands(node, source)
              return argument_operands(node) if nil_paths?(node)

              chain(node.arguments).map do |argument|
                value = argument.value.before
                type = argument.equal?(source) ? expression_type(value) : argument.parameter&.type
                [argument.parameter || value, value, type]
              end
            end

            def nil_source_line(node, source, codes, indent)
              value = source.value.before
              test = present_code(codes.fetch(source.parameter || value), expression_type(value))
              check_line("!(#{test})", node.nil_failure_class, indent, node)
            end

            def creation_lines(node, codes, indent)
              region = region_code(node.region)
              lines = ["if (::BareRuby::handled != nullptr) std::terminate();",
                       *("*#{region} = #{struct_type(node.region.type)}{};" if reused_region?(node.region))]
              calls = node.callee ? initialize_lines(node, codes, indent) : []
              [*lines.map { "#{indent}#{it}" }, *calls, "#{indent}throw #{region};"]
            end

            def initialize_lines(node, codes, indent)
              call = ["#{indent}#{initialize_code(node, codes)};"]
              call = received_lines(node, call, [], indent) if @object_moves.receives?(node)
              left?(node) ? [*call, *jumped_lines(node, nil, indent)] : call
            end

            # A region outside the exception area may still hold the exception that the same code created before.
            def reused_region?(region) = !region.is_a?(Compiler::ASTIR::BareRubyAST::ExceptionRegionNode)

            def existing_raise_lines(node, indent)
              value = chain(node.arguments).first.value
              type = chain_type(value)
              name = temporary([], type, "exception")
              handled = "::BareRuby::handled"
              failure = node.nil_failure_class
              checks = [check_line("#{name} == nullptr", failure, indent, node)] if failure
              [*body_lines(value, [:assign, name, type], indent), *checks,
               "#{indent}if (#{handled} != nullptr && #{handled} != #{name}) std::terminate();",
               "#{indent}throw #{name};"]
            end

            # rubocop:disable-next Metrics/CyclomaticComplexity, Metrics/MethodLength -- one case writes every kind of compound node
            def compound_lines(node, destination, indent)
              case node
              in _ if loop?(node) then loop_lines(node, destination, indent)
              in _ if class_definition?(node) then class_lines(node, destination, indent)
              in Compiler::ASTIR::BareRubyAST::StatementsNode then block_lines(node, destination, indent)
              in Compiler::ASTIR::BareRubyAST::BeginNode then begin_lines(node, destination, indent)
              in Compiler::ASTIR::BareRubyAST::IfNode then if_lines(node, destination, indent)
              in Compiler::ASTIR::BareRubyAST::CaseNode then case_lines(node, destination, indent)
              in Compiler::ASTIR::BareRubyAST::AndWriteNode | Compiler::ASTIR::BareRubyAST::OrWriteNode
                logical_write_lines(node, destination, indent)
              in Compiler::ASTIR::BareRubyAST::CallNode then branching_call_lines(node, destination, indent)
              else logical_lines(node, destination, indent)
              end
            end

            # A break or a next to an expanded call or block leaves by a goto, since a C++ break or continue
            # would act on the loop around it.
            def block_lines(node, destination, indent)
              @destinations[node] = destination
              lines = ["#{indent}{", *body_lines(node.body, destination, "#{indent}  "), "#{indent}}"]
              [*lines, *label_lines(node, indent)]
            end

            def begin_lines(node, destination, indent)
              inner = "#{indent}  "
              lines = ensured_lines(node, node.ensure_clause, destination, inner) do |held, paths|
                tried_lines(node, paths, [held, destination], inner)
              end
              retried = ["#{inner}#{@retries.fetch(node)}:;"] if @retries.key?(node)
              tops = [*owner_top_lines(node, inner), *top_lines(node.rescue_clauses, inner)]
              ["#{indent}{", *tops, *retried, *lines, "#{indent}}"]
            end

            # The value is held while the ensure clause runs, since the clause may read the variable that takes it.
            def ensured_lines(owner, terminal, destination, indent)
              paths = EnsurePaths.new(owner, chain(terminal).select { @reachable_code.visited?(it) })
              normal = paths.normal
              held = normal ? held_destination(destination, normal.statements) : destination
              @ensures.push(paths)
              lines = yield(held, paths)
              @ensures.pop
              lines += normal_lines(paths, held, destination, indent) if normal
              [*lines, *paths.exits.flat_map { exit_lines(it, indent) }, *label_lines(owner, indent)]
            end

            def label_lines(node, indent) = @labels.key?(node) ? ["#{indent}#{@labels.fetch(node)}:;"] : []

            # Nothing takes the value of a way that ends in the statements of the terminal.
            def held_destination(destination, terminal)
              return if destination.nil? || valueless?(destination.last) || !completes?(terminal)

              [:assign, temporary([], destination.last, "value"), destination.last]
            end

            def normal_lines(paths, held, destination, indent)
              lines = settled_clause_lines(paths.normal, "#{indent}  ")
              lines = ["#{indent}{", *lines, "#{indent}}"] if lines.any?
              return lines unless completes?(paths.normal.statements)

              lines += held_value_lines(held, destination, indent)
              return lines if paths.exits.empty? || return_destination?(destination)

              [*lines, "#{indent}#{leave_code(paths.owner)};"]
            end

            def exit_lines((clause, label, jump, held), indent)
              lines = settled_clause_lines(clause, "#{indent}  ")
              lines += leave_lines(jump, held, "#{indent}  ") if completes?(clause.statements)
              ["#{indent}#{label}: {", *lines, "#{indent}}"]
            end

            # In Ruby, $! is nil in an ensure clause after its rescue clause ends without an exception, so a raise
            # without arguments does not raise the rescued exception, whose handling ends after the ensure clause.
            def settled_clause_lines(clause, indent)
              lines = clause_lines(clause, indent)
              return lines if lines.empty? || !rescue_clause?(clause.parent)

              ["#{indent}::BareRuby::Rescued #{numbered("rescued")}{};", *lines]
            end

            def clause_lines(clause, indent)
              [*declaration_lines(variables(clause.variables), indent), *body_lines(clause.statements, nil, indent)]
            end

            # The catch clause runs the ensure clause for the exceptions of one class and raises them again. No
            # exception has a class that the program does not define.
            def raised_lines(clause, indent)
              type = clause.exception_class
              return [] unless type == :current || @structs.key?(type)

              inner = "#{indent}  "
              lines = ending_clause_lines(clause, inner)
              return [] if lines.empty?

              lines << "#{inner}throw;" if completes?(clause.statements)
              [*catch_lines(clause, indent), *lines]
            end

            # A jump out of the ensure clause ends the exception. A rescue clause is already in the area to give back.
            def ending_clause_lines(clause, indent)
              return clause_lines(clause, indent) if rescue_clause?(clause.parent)

              within_area(handling_area(clause.parent)) { clause_lines(clause, indent) }
            end

            # The exception that a rescue clause raises again is already the one being handled.
            def catch_lines(clause, indent)
              return ["#{indent}} catch (...) {"] if clause.exception_class == :current

              type = struct_type(clause.exception_class)
              return ["#{indent}} catch (#{type}*) {"] if rescue_clause?(clause.parent)

              caught = numbered("exception")
              [*moved_catch_lines(clause.exception_class, caught, indent),
               "#{indent}  ::BareRuby::Handling #{numbered("handling")}{#{caught}};"]
            end

            def rescue_clause?(node) = node.is_a?(Compiler::ASTIR::BareRubyAST::RescueNode)

            # The else clause is outside of the C++ try, since the rescue clauses do not take its exceptions.
            # rubocop:disable-next Metrics/AbcSize -- the else clause depends on what the lines before it can go past
            def tried_lines(node, paths, (held, destination), indent)
              clauses = chain(node.rescue_clauses).reject { skipped?(it.statements) }
              continued = node.else_clause && completes?(node.statements)
              body = body_lines(node.statements, continued ? nil : held, "#{indent}  ")
              followed = continued || paths.normal || paths.exits.any?
              handlers = clauses.flat_map { rescue_lines(it, destination, followed, indent) }
              handlers += paths.raised(:statements).flat_map { raised_lines(it, indent) }
              lines = protected_lines(body, handlers, paths.exits.any?, indent)
              continued ? [*lines, *part_lines(node.else_clause, paths, held, clauses.any?, indent)] : lines
            end

            # A C++ goto cannot enter the scope of a declaration, so the lines that one may go past have a block.
            def protected_lines(lines, handlers, passed, indent)
              return ["#{indent}try {", *lines, *handlers, "#{indent}}"] if handlers.any?

              passed ? ["#{indent}{", *lines, "#{indent}}"] : lines.map { it.delete_prefix("  ") }
            end

            def rescue_lines(clause, destination, followed, indent)
              inner = "#{indent}  "
              caught = caught_name(clause)
              handling = numbered("handling")
              lines = [*moved_catch_lines(clause.exception_class, caught, indent),
                       "#{inner}::BareRuby::Handling #{handling}{#{caught}};",
                       *exception_lines(clause, caught, inner), *handler_lines(clause, destination, inner)]
              leaves = followed && @reachable_code.completes?(clause) && !return_destination?(destination)
              leaves ? [*lines, "#{inner}#{leave_code(clause.parent)};"] : lines
            end

            # C++ gives the place where the exception was when the program raised it.
            def moved_catch_lines(type, name, indent)
              code = struct_type(type)
              return ["#{indent}} catch (#{code}* #{name}) {"] unless @object_moves.moved?(type)

              raised = numbered("raised")
              ["#{indent}} catch (#{code}* #{raised}) {",
               "#{indent}  #{code}* #{name} = ::BareRuby::moved_exception(#{raised});"]
            end

            def caught_name(clause)
              return numbered("exception") unless own_variable?(clause)

              name_variables([clause.variable])
              @names.fetch(clause.variable)
            end

            def own_variable?(clause) = !clause.variable.nil? && clause.variable.parent.equal?(clause)

            def exception_lines(clause, caught, indent)
              lines = declaration_lines(variables(clause.variables) - [clause.variable], indent)
              return lines if clause.variable.nil? || own_variable?(clause)

              [*lines, "#{indent}#{@names.fetch(clause.variable)} = #{caught};"]
            end

            def handler_lines(clause, destination, indent)
              area = handling_area(clause.parent)
              within_area(area) do
                leaving_lines(area, destination, @reachable_code.completes?(clause), indent) do |held|
                  ensured_lines(clause, clause.ensure_clauses, held, indent) do |value, paths|
                    part_lines(clause.statements, paths, value, false, indent)
                  end
                end
              end
            end

            # One of the chains whose exceptions run the ensure clause and no rescue clause.
            def part_lines(terminal, paths, destination, passed, indent)
              lines = body_lines(terminal, destination, "#{indent}  ")
              handlers = paths.raised(terminal.sub_code_block_name).flat_map { raised_lines(it, indent) }
              protected_lines(lines, handlers, passed || paths.exits.any?, indent)
            end

            def compound?(node) = any_kind?(node, COMPOUNDS) || branching_call?(node)

            def loop?(node) = any_kind?(node, LOOPS)

            # A loop whose value is used tests its condition inside the body, since the value of a loop that
            # its condition ends is nil and has to be written before the loop is left. A condition that needs
            # statements is also tested there, since those statements run again before every test.
            def loop_lines(node, destination, indent)
              @destinations[node] = destination
              lines = looping_lines(node, destination, indent)
              [*owner_top_lines(node, indent), *lines]
            end

            def looping_lines(node, destination, indent)
              return endless_loop_lines(node, indent) unless completes?(node.predicate)
              return idle_loop_lines(node, destination, indent) if idle_loop?(node)

              tested_loop_lines(node, destination, indent)
            end

            # A condition that does not complete leaves the loop only by a jump in it.
            def endless_loop_lines(node, indent)
              lines = run_lines(node, [node.predicate], "#{indent}  ") do
                inside_loop(node, tested_regions(node), node.predicate) do
                  body_lines(node.predicate, nil, "#{indent}  ")
                end
              end
              ["#{indent}while (true) {", *lines, "#{indent}}"]
            end

            def tested_loop_lines(node, destination, indent)
              condition = nil
              lines = run_lines(node, [node.predicate, node.statements], "#{indent}  ") do
                condition, *lines = tested_run(node, destination, "#{indent}  ")
                lines
              end
              ["#{indent}while (#{condition}) {", *lines, "#{indent}}"]
            end

            # The condition of the C++ loop and the lines that it runs.
            def tested_run(node, destination, indent)
              regions = tested_regions(node)
              prelude, stay, leave = inside_loop(node, regions, node.predicate) { loop_conditions(node, indent) }
              body = loop_body_lines(node, indent)
              packing = packing_lines(node, regions, node.predicate, nil, "#{indent}  ")
              return [stay, *body] if [*prelude, *packing, *destination].empty?

              ["true", *prelude, *loop_exit_lines(leave, packing, destination, indent), *body]
            end

            def loop_body_lines(node, indent)
              return [] if skipped?(node.statements)

              regions = moved_regions(node)
              lines = inside_loop(node, regions, nil) { body_lines(node.statements, nil, indent) }
              completes?(node.statements) ? [*lines, *packing_lines(node, regions, nil, nil, indent)] : lines
            end

            # The chain is the predicate while the regions of the body have no object.
            def inside_loop(node, regions, chain)
              @loops.push([node, regions, chain])
              yield
            ensure
              @loops.pop
            end

            def moved_regions(owner) = @object_moves.moves(owner).map(&:region)

            # The run before the condition ended with a move out of the regions of the body.
            def tested_regions(node)
              body = nodes(node.statements)
              moved_regions(node).reject { |region| body.any? { it.equal?(region) } }
            end

            # A return of the program has no target and leaves every loop.
            def crossed_loop_lines(target, held, indent)
              crossed = @loops.select { |node, _regions, _chain| target.nil? || inside?(node, target) }
              crossed.reverse.flat_map { |node, regions, chain| packing_lines(node, regions, chain, held, indent) }
            end

            # The next run writes new objects into the regions of the loop, so the objects that are still read move to a
            # room before that.
            def packing_lines(node, regions, chain, held, indent)
              return [] unless packs?(node, regions, chain)

              freeing = "#{indent}::BareRuby::exception_top = #{owner_top(node)};" if packs_raised?(node)
              leaving, *receiving = packed_lines(node, regions, chain, moved_roots(node, held), indent)
              [leaving, *freeing, *receiving]
            end

            def packs?(node, regions, chain)
              return true if regions.any? { inside?(it, node) && !it.equal?(node.received_region) }

              string_rooms(node, chain).any? || ends_exception?(node, chain)
            end

            # The run that raised the exception left its objects in the area of the exceptions.
            def ends_exception?(node, chain) = !chain.nil? && rescue_clause?(chain.parent) && packs_raised?(node)

            def packed_lines(node, regions, chain, roots, indent)
              ["#{indent}#{leaving_code(left_places(node, regions, chain), roots)};",
               *receiving_lines(node, roots, indent), *forgetting_lines(node, regions, indent)]
            end

            # The next run makes a new object in the same place, which is not in the list.
            def forgetting_lines(node, regions, indent)
              left = regions.select { inside?(it, node) && !exception_kind?(it) && @object_moves.holder?(it.type) }
              left.map { "#{indent}::BareRuby::moving::forget(#{region_code(it)}#{".array" if array?(it.type)});" }
            end

            # A break in the condition still needs the C++ loop to leave.
            def idle_loop?(node) = skipped?(node.statements) && !stepwise_in?(node.predicate)

            def idle_loop_lines(node, destination, indent)
              packing = packing_lines(node, tested_regions(node), node.predicate, nil, indent)
              [*effect_lines(node.predicate, indent), *packing, *value_lines(nil, :nil, destination, indent)]
            end

            def loop_conditions(node, indent)
              prelude, code = predicate_parts(node.predicate, indent)
              conditions = [code, "!(#{code})"]
              conditions.reverse! if node.is_a?(Compiler::ASTIR::BareRubyAST::UntilNode)
              [prelude, *conditions]
            end

            def loop_exit_lines(condition, packing, destination, indent)
              lines = [*packing, *value_lines(nil, :nil, destination, "#{indent}  ")]
              lines << "#{indent}  break;" unless return_destination?(destination)
              ["#{indent}if (#{condition}) {", *lines, "#{indent}}"]
            end

            # The jump goes to another function, so the value waits outside of the functions that return on the way.
            def departing_lines(node, indent)
              return effect_lines(node.value, indent) unless completes?(node.value)

              destination = jump_value(@leaving_code.target(node))
              held = crossing(node) ? held_destination(destination, node.value) : destination
              lines = held ? body_lines(node.value, held, indent) : effect_lines(node.value, indent)
              [*lines, *ended_target_lines(node, indent), *gone_lines(node, held, indent)]
            end

            def gone_lines(jump, held, indent)
              return leave_lines(jump, held, indent) if crossing(jump)

              departure_lines(jump, running_code(jump), held, indent)
            end

            def running_code(jump) = "&#{@names.fetch(jump.running_variable)}"

            def ended_target_lines(node, indent)
              return [] unless @leaving_code.ending?(node.running_variable)

              [check_line("!#{@names.fetch(node.running_variable)}", :LocalJumpError, indent, node)]
            end

            def jump_value(target)
              type = @leaving_code.breaks?(target) ? expression_type(target.parent) : value_type(target)
              return if type.nil? || valueless?(type)

              [:assign, @jump_values[type] ||= "::BareRuby::aot::#{numbered("jump_value")}", type]
            end

            def value_type(target)
              target.return_variable.type unless target.is_a?(Compiler::ASTIR::BareRubyAST::ProgramNode)
            end

            def departure_lines(jump, running, held, indent)
              number = @leaving_code.number(@leaving_code.target(jump))
              ["#{indent}::BareRuby::jump = {#{number}, #{running}};", *passing_lines(held, indent)]
            end

            # The function returns without a value of its own, and its caller goes on with the jump.
            def passing_lines(held, indent)
              area = @areas.first
              type = @function.return_variable.type unless @function.equal?(@program)
              [*returned_move_lines(held, indent), *(top_line(area, indent) if area),
               "#{indent}return#{" {}" unless type.nil? || valueless?(type)};"]
            end

            # The lines after a call that a jump out of a block may end. The targets with the same lines share a branch.
            # rubocop:disable-next Metrics/AbcSize -- one method writes the branches from the first to the last
            def jumped_lines(node, result, indent)
              ways = @leaving_code.targets(node).group_by { left_target_lines(node, it, result, "#{indent}  ") }
              *others, last = ways.keys
              # A call that never returns by itself always ends with a jump.
              always = any_kind?(node, CALLS) && expression_type(node) == :never
              return last.map { it.delete_prefix("  ") } if always && others.empty?

              lines = others.flat_map { ["} else if (#{jump_test(ways.fetch(it))}) {", *it] }
              lines += [always ? "} else {" : "} else if (::BareRuby::jump.target != 0) {", *last, "#{indent}}"]
              ["#{indent}#{lines.first.delete_prefix("} else ")}", *lines.drop(1).map { it.sub(/\A}/, "#{indent}}") }]
            end

            def jump_test(targets)
              targets.map { "::BareRuby::jump.target == #{@leaving_code.number(it)}" }.join(" || ")
            end

            def left_target_lines(node, target, result, indent)
              breaks = @leaving_code.breaks?(target)
              return broken_lines(target, result, indent) if breaks && @leaving_code.arrives?(node, target)

              jump = PassingJump.new(node, breaks ? :break : :return, target)
              _, clause = crossing(jump)
              return arriving_lines(jump, jump_value(target), WAITING_RUN, indent) unless clause

              held_jump_lines(jump, clause, indent)
            end

            # The statements of an ensure clause may jump too, so the value and the run of the jump wait in variables.
            def held_jump_lines(jump, clause, indent)
              value = jump_value(jump.target)
              held = held_destination(value, clause.statements)
              lines = held ? value_lines(value[1], value.last, held, indent) : []
              if compared?(jump)
                @running_names[jump] = @clause_runs[clause] ||= pointer_temporary
                lines << "#{indent}#{@running_names.fetch(jump)} = #{WAITING_RUN};"
              end
              [*lines, "#{indent}::BareRuby::jump = {};", *leave_lines(jump, held, indent)]
            end

            def pointer_temporary
              name = numbered("running")
              @temporaries << "const bool* #{name}{};"
              name
            end

            # A jump that ends the function of the call and may also be for an earlier run of it, or that goes on.
            def compared?(jump) = !ends_function?(jump) || @leaving_code.repeated?(jump.target)

            def ends_function?(jump) = jump.kind == :return && jump.target.equal?(@function)

            def broken_lines(target, result, indent)
              value = jump_value(target)
              lines = ["#{indent}::BareRuby::jump = {};"]
              lines += value_lines(value[1], value.last, result, indent) if value && result
              return lines unless @leaving_code.repeated?(target)

              run_choice_lines(target, WAITING_RUN, lines, passing_lines(value, "  #{indent}"), indent)
            end

            def run_choice_lines(target, running, lines, others, indent)
              test = "#{running} == &#{@names.fetch(@leaving_code.variable(target))}"
              ["#{indent}if (#{test}) {", *lines.map { "  #{it}" }, "#{indent}} else {", *others, "#{indent}}"]
            end

            # After the last ensure clause of the function, or when the function has none on the way.
            def arriving_lines(jump, value, running, indent)
              waiting = running == WAITING_RUN
              inner = "  #{indent}"
              repeated = @leaving_code.repeated?(jump.target)
              return onward_lines(jump, value, running, indent) unless ends_function?(jump)
              return ended_function_lines(value, waiting, indent) unless repeated

              lines = ended_function_lines(value, waiting, indent)
              run_choice_lines(jump.target, running, lines, onward_lines(jump, value, running, inner), indent)
            end

            def onward_lines(jump, value, running, indent)
              running == WAITING_RUN ? passing_lines(value, indent) : resumed_lines(jump, value, running, indent)
            end

            def resumed_lines(jump, held, running, indent)
              value = jump_value(@leaving_code.target(jump))
              lines = value ? value_lines(held[1], held.last, value, indent) : []
              [*lines, *departure_lines(jump, running, value, indent)]
            end

            def ended_function_lines(value, waiting, indent)
              area = @areas.first
              lines = waiting ? ["#{indent}::BareRuby::jump = {};"] : []
              top = area ? [top_line(area, indent)] : []
              if @function.equal?(@program)
                return [*lines, *crossed_loop_lines(nil, nil, indent), *top, "#{indent}#{leave_code(@program)};"]
              end

              destination = return_destination(@function) || %i[return nil]
              [*lines, *returned_move_lines(value, indent), *top, *held_value_lines(value, destination, indent)]
            end

            def jump_lines(node, indent)
              return departing_lines(node, indent) if @leaving_code.leaves?(node)

              destination = jump_destination(node)
              return ensured_jump_lines(node, destination, indent) if crossing(node)

              lines = jump_value_lines(node, destination, indent)
              return lines if return_destination?(destination) || !completes?(node.value)

              [*lines, *crossed_loop_lines(node.target, destination, indent), "#{indent}#{jump_code(node)};"]
            end

            def jump_destination(jump)
              target = jump.target
              return if target.nil? || repeats?(jump)
              return @destinations.fetch(target) unless any_kind?(target, CALLABLES)

              [:return, target.return_variable.type]
            end

            def repeats?(jump) = jump.is_a?(Compiler::ASTIR::BareRubyAST::NextNode) && loop?(jump.target)

            def jump_code(jump) = repeats?(jump) ? "continue" : leave_code(jump.target || @program)

            # The ensure clauses that a jump runs are written after the C++ try, whose catch clauses would otherwise
            # take the exceptions of the ensure clauses. The jump goes to them with its value held.
            def ensured_jump_lines(jump, destination, indent)
              held = held_destination(destination, jump.value)
              lines = held ? body_lines(jump.value, held, indent) : effect_lines(jump.value, indent)
              completes?(jump.value) ? [*lines, *leave_lines(jump, held, indent)] : lines
            end

            def crossing(jump)
              @ensures.reverse_each do |paths|
                clause = paths.crossed_by(jump)
                return [paths, clause] if clause
              end
              nil
            end

            def leave_lines(jump, held, indent)
              paths, clause = crossing(jump)
              return arrival_lines(jump, held, indent) unless paths

              _, label, _, destination =
                paths.exits.assoc(clause) || paths.add_exit(clause, numbered("leave"), jump, held)
              lines = held_value_lines(held, destination, indent) unless destination.equal?(held)
              lines = [*lines, *crossed_loop_lines(paths.owner, destination, indent)]
              [*lines, *area_exit_lines(paths.owner, indent), "#{indent}goto #{label};"]
            end

            def arrival_lines(jump, held, indent)
              return retry_lines(jump, indent) if jump.is_a?(Compiler::ASTIR::BareRubyAST::RetryNode)
              return left_arrival_lines(jump, held, indent) if jump.is_a?(PassingJump) || @leaving_code.leaves?(jump)

              destination = jump_destination(jump)
              lines = [*area_exit_lines(jump.target, indent), *held_value_lines(held, destination, indent)]
              return [*returned_move_lines(held, indent), *lines] if return_destination?(destination)

              [*lines, *crossed_loop_lines(jump.target, destination, indent), "#{indent}#{jump_code(jump)};"]
            end

            def left_arrival_lines(jump, held, indent)
              return resumed_lines(jump, held, running_code(jump), indent) unless jump.is_a?(PassingJump)

              arriving_lines(jump, held, @running_names[jump], indent)
            end

            def retry_lines(node, indent)
              @retries[node.target] ||= numbered("retry")
              lines = [*crossed_loop_lines(node.target, nil, indent), *area_exit_lines(node.target, indent)]
              [*lines, "#{indent}goto #{@retries.fetch(node.target)};"]
            end

            # A return of the program has no target and leaves every area.
            def area_exit_lines(target, indent)
              area = @areas.find { target.nil? || inside?(it, target) }
              area ? [top_line(area, indent)] : []
            end

            def held_value_lines(held, destination, indent)
              value_lines(held&.fetch(1), held ? held.last : :nil, destination, indent)
            end

            def jump_value_lines(node, destination, indent)
              area = @areas.find { inside?(it, node.target) }
              leaving_lines(area, destination, completes?(node.value), indent) { body_lines(node.value, it, indent) }
            end

            def inside?(node, ancestor)
              node = node.parent until node.nil? || node.equal?(ancestor)
              !node.nil?
            end

            def leave_code(target)
              return "break" if loop?(target)

              "goto #{@labels[target] ||= "end_#{@labels.size + 1}"}"
            end

            # The return statement that writes the value also leaves the loop, so no jump follows it.
            def return_destination?(destination) = destination&.first == :return

            def delivery_lines(node, destination, indent)
              return discarded_lines(node, indent) if destination.nil? && discardable?(node)

              lines, code = destination || stepwise?(node) ? lowered(node, indent) : [[], expression(node)]
              [*lines, *value_lines(code, (expression_type(node) if destination), destination, indent)]
            end

            # A call or an interpolated string whose value nothing uses does not make that value.
            def discardable?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::InterpolatedStringNode) ||
                (any_kind?(node, CALLS) && @reachable_code.completes?(node))
            end

            def discarded_lines(node, indent)
              return text_operands(node, indent).first unless any_kind?(node, CALLS)

              lines, code = lowered_call(node, indent, value_used: false)
              [*lines, *code_lines(code, indent)]
            end

            def value_lines(code, type, destination, indent)
              line = case destination
                     in nil then code
                     in [:assign, name, target_type] then "#{name} = #{convert(code, type, target_type)}"
                     in [:return, return_type] if valueless?(return_type) then "return #{code}".rstrip
                     in [:return, return_type] then "return #{convert(code, type, return_type)}"
                     end
              code_lines(line, indent)
            end

            def if_lines(node, destination, indent)
              return effect_lines(node.predicate, indent) unless completes?(node.predicate)
              return one_sided_lines(node, destination, indent) if one_sided?(node)

              arms = [node, *elsif_nodes(node)]
              arm_lines(arms.map { if_arm(it) }, arms.last.subsequent, destination, indent)
            end

            def elsif_nodes(node)
              return [] unless chain(node.subsequent) in [Compiler::ASTIR::BareRubyAST::IfNode => elsif_node]
              return [] if one_sided?(elsif_node) || !completes?(elsif_node.predicate)

              [elsif_node, *elsif_nodes(elsif_node)]
            end

            def one_sided_lines(node, destination, indent)
              [*effect_lines(node.predicate, indent), *body_lines(running_side(node), destination, indent)]
            end

            def if_arm(node)
              [->(indent) { predicate_parts(node.predicate, indent) }, stepwise_in?(node.predicate), node.statements]
            end

            def case_lines(node, destination, indent)
              tried = chain(node.conditions).take_while { completes?(it.conditions) }
              stopped = chain(node.conditions)[tried.size]
              return stopped_when_lines(stopped, destination, indent) if stopped && tried.empty?

              arm_lines(tried.map { when_arm(it) }, stopped || node.else_clause, destination, indent)
            end

            # A condition that does not complete runs only while the ones before it are false, so what follows it
            # runs only after one of them matched.
            def stopped_when_lines(when_node, destination, indent)
              *conditions, last = evaluated(when_node.conditions)
              return statement_lines(last, nil, indent) if conditions.empty?

              prelude, code = when_parts(when_node, indent)
              [*prelude, "#{indent}if (!(#{code})) {", *statement_lines(last, nil, "#{indent}  "), "#{indent}}",
               *body_lines(when_node.statements, destination, indent)]
            end

            def when_arm(when_node)
              [->(indent) { when_parts(when_node, indent) }, stepwise_in?(when_node.conditions), when_node.statements]
            end

            def when_condition(when_node)
              chain(when_node.conditions).map { condition_code(it) }.join(" || ")
            end

            # Ruby tries the conditions after the first true one no more, so a later condition that jumps or loops
            # runs only while the ones before it were false.
            def when_parts(when_node, indent)
              first, *rest = chain(when_node.conditions).take_while { @reachable_code.completes?(it) }
              lines, code = condition_parts(first, indent)
              return [lines, [code, *rest.map { condition_code(it) }].join(" || ")] unless rest.any? { stepwise?(it) }

              match = temporary(when_node, :Bool, "match")
              lines << "#{indent}#{match} = #{code};"
              [[*lines, *rest.flat_map { rest_condition_lines(it, match, indent) }], match]
            end

            def rest_condition_lines(condition, match, indent)
              held, test = condition_parts(condition, "#{indent}  ")
              ["#{indent}if (!#{match}) {", *held, "#{indent}  #{match} = #{test};", "#{indent}}"]
            end

            # An elsif or a when whose condition returns is nested in the else of the arms before it,
            # since its condition must not run before theirs turn out false.
            def arm_lines(arms, otherwise, destination, indent)
              split = (1...arms.size).find { arms[it][1] } || arms.size
              lines = arm_heads(arms.first(split), destination, indent)
              return [*lines, *nested_arm_lines(arms.drop(split), otherwise, destination, indent)] if split < arms.size

              [*lines, *otherwise_lines(otherwise, destination, indent)]
            end

            def arm_heads(arms, destination, indent)
              arms.each_with_index.flat_map { |arm, index| arm_head_lines(arm, index, destination, indent) }
            end

            def otherwise_lines(otherwise, destination, indent)
              stopped = otherwise.is_a?(Compiler::ASTIR::BareRubyAST::WhenNode)
              return ["#{indent}}"] if !stopped && destination.nil? && chain(otherwise).empty?

              arguments = [otherwise, destination, "#{indent}  "]
              ["#{indent}} else {", *(stopped ? stopped_when_lines(*arguments) : body_lines(*arguments)), "#{indent}}"]
            end

            def arm_head_lines((condition, _returning, terminal), index, destination, indent)
              prelude, code = condition.call(indent)
              [*prelude, "#{indent}#{"} else " unless index.zero?}if (#{code}) {",
               *body_lines(terminal, destination, "#{indent}  ")]
            end

            def nested_arm_lines(arms, otherwise, destination, indent)
              ["#{indent}} else {", *arm_lines(arms, otherwise, destination, "#{indent}  "), "#{indent}}"]
            end

            # A one-way && or || runs its sides in sequence instead of in an if,
            # since its other way has no value to write.
            def logical_lines(node, destination, indent)
              return left_lines(node.left, destination, indent) if left_only?(node)

              parts = logical_parts(node)
              lines = parts.prefix.flat_map { statement_lines(it, nil, indent) }
              return [*lines, *one_way_lines(parts, destination, indent)] if one_way?(parts)

              [*lines, *choice_lines(parts, destination, indent)]
            end

            def choice_lines(parts, destination, indent)
              held, parts = held_left(parts, indent)
              condition, value = logical_condition(parts, !destination.nil?)
              return [*held, *guard_lines(parts, condition, indent)] if destination.nil?

              [*held, *logical_branch_lines(parts, [condition, value], destination, indent)]
            end

            def left_only?(node) = skipped?(node.right) || !completes?(node.left)

            def left_lines(terminal, destination, indent)
              destination ? body_lines(terminal, destination, indent) : effect_lines(terminal, indent)
            end

            def logical_parts(node)
              *prefix, left = chain(node.left)
              type = left ? expression_type(left) : :nil
              and_node = node.is_a?(Compiler::ASTIR::BareRubyAST::AndNode)
              Logical.new(and_node, prefix, left, type, node.right, nil, left.nil? || pure?(left))
            end

            # A left side that jumps or loops runs as statements before the if, which then tests what they left.
            def held_left(parts, indent)
              return [[], parts] unless parts.left && stepwise?(parts.left)

              lines, code = lowered(parts.left, indent)
              [lines, parts.with(left: (parts.left if code), code:, pure: compound?(parts.left))]
            end

            def one_way_lines(parts, destination, indent)
              left_lines = parts.left ? statement_lines(parts.left, nil, indent) : []
              [*left_lines, *body_lines(parts.right, destination, indent)]
            end

            def logical_condition(parts, value_used)
              left_code, value = left_value(parts, value_used && value_needed?(parts))
              [truth_code(left_code, parts.type, parts.pure), value]
            end

            def guard_lines(parts, condition, indent)
              condition = "!(#{condition})" unless parts.and_node
              ["#{indent}if (#{condition}) {", *body_lines(parts.right, nil, "#{indent}  "), "#{indent}}"]
            end

            def logical_branch_lines(parts, (condition, value), destination, indent)
              other = value_lines(*other_value(parts, value), destination, "#{indent}  ")
              right = body_lines(parts.right, destination, "#{indent}  ")
              first, second = parts.and_node ? [right, other] : [other, right]
              ["#{indent}if (#{condition}) {", *first, "#{indent}} else {", *second, "#{indent}}"]
            end

            def logical_expression(node)
              return branch_value(node.left, node.type) if skipped?(node.right)

              parts = logical_parts(node)
              comma_code([*parts.prefix.map { expression(it) }, *logical_values(parts, node.type)])
            end

            def logical_values(parts, type)
              right = branch_value(parts.right, type)
              one_way?(parts) ? [one_way_left(parts), right] : [choice_expression(parts, right, type)]
            end

            def one_way_left(parts) = (value_code(parts.left) if parts.left && !pure?(parts.left))

            def choice_expression(parts, right, type)
              condition, value = logical_condition(parts, true)
              other = typed_value(*other_value(parts, value), type)
              "(#{condition} ? #{parts.and_node ? right : other} : #{parts.and_node ? other : right})"
            end

            def other_value(parts, value)
              parts.and_node ? falsy_value(value, parts.type) : truthy_value(value, parts.type)
            end

            def one_way?(parts) = parts.and_node ? never_false?(parts.type) : parts.type == :nil

            def never_false?(type) = !%i[Bool Bool? nil].include?(type) && !nilable?(type)

            def value_needed?(parts)
              return parts.type == :Bool? if parts.and_node

              !%i[Bool Bool?].include?(parts.type) && !class_value?(non_nil_type(parts.type))
            end

            def left_value(parts, needed)
              code = parts.code || (parts.left && value_code(parts.left))
              return [code, code] unless needed && !parts.pure

              name = temporary(parts.left, parts.type, "left")
              ["#{name} = #{code}", name]
            end

            def falsy_value(value, type)
              case type
              in :Bool then ["false", :Bool]
              in :Bool? then [value, :Bool?]
              else [nil, :nil]
              end
            end

            def truthy_value(value, type)
              return ["true", :Bool] if %i[Bool Bool?].include?(type)
              return [nil, non_nil_type(type)] if class_value?(non_nil_type(type))
              return [value, non_nil_type(type)] if nil_inside?(type)
              return ["#{operand(value)}.value", non_nil_type(type)] if nilable?(type)

              [value, type]
            end

            def typed_value(code, type, target)
              valueless?(target) ? "static_cast<void>(#{code || 0})" : convert(code, type, target)
            end

            def predicate_code(terminal)
              *statements, last = chain(terminal)
              return "false" unless last

              code = condition_code(last)
              comma_code([*statements.map { expression(it) }, code])
            end

            def predicate_parts(terminal, indent)
              *statements, last = chain(terminal)
              return [[], predicate_code(terminal)] unless stepwise_in?(terminal)

              lines = statements.flat_map { statement_lines(it, nil, indent) }
              held, code = condition_parts(last, indent)
              [[*lines, *held], code]
            end

            def condition_parts(node, indent)
              return [[], condition_code(node)] unless stepwise?(node)

              lines, code = lowered(node, indent)
              [lines, truth_code(code, expression_type(node), pure?(node) || compound?(node))]
            end

            def condition_code(node) = truth_code(value_code(node), expression_type(node), pure?(node))

            def truth_code(code, type, pure)
              return code if type == :Bool || nilable_class?(type)
              return "#{operand(code)} == 1" if type == :Bool?
              return presence_code(code, type) if nilable?(type)

              constant = (type != :nil).to_s
              code.nil? || pure ? constant : "(#{code}, #{constant})"
            end

            def presence_code(code, type)
              return "#{operand(code)} != 0" if type == :Symbol?

              "#{operand(code)}#{if instance?(type) then " != nullptr"
                                 elsif proc?(type) then ".literal != 0"
                                 else ".present"
                                 end}"
            end

            def if_expression(node)
              return one_sided_expression(node) if one_sided?(node)

              "(#{predicate_code(node.predicate)} ? #{branch_value(node.statements, node.type)} : " \
                "#{branch_value(node.subsequent, node.type)})"
            end

            def one_sided_expression(node)
              comma_code([*effects(node.predicate).map { expression(it) }, branch_value(running_side(node), node.type)])
            end

            def case_expression(node)
              arms = chain(node.conditions).map { [when_condition(it), branch_value(it.statements, node.type)] }
              arms.reverse.reduce(branch_value(node.else_clause, node.type)) do |otherwise, (condition, value)|
                "(#{condition} ? #{value} : #{otherwise})"
              end
            end

            def branch_value(terminal, type)
              *statements, last = chain(terminal)
              code = last ? typed_value(value_code(last), expression_type(last), type) : typed_value(nil, :nil, type)
              comma_code([*statements.map { expression(it) }, code])
            end

            def operand(code) = code.match?(/\A[\w:]+(->\w+)?\z|\A[a-z]\w*((->|\.)\w+)+\z/) ? code : "(#{code})"

            def pure?(node)
              case node
              in Compiler::ASTIR::BareRubyAST::LocalVariableReadNode |
                 Compiler::ASTIR::BareRubyAST::GlobalVariableReadNode |
                 Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode then true
              in Compiler::ASTIR::BareRubyAST::ConstantReadNode
                always_initialized?(node) && chain(node.receiver).all? { pure?(it) }
              else constant?(node)
              end
            end

            def name_variables(variables)
              variables.each { @names[it] = numbered(variable_name(it)) }
            end

            def variable_name(variable)
              return variable.name if variable.name
              return "region" unless variable.sub_code_block_name == :variables

              proc?(variable.type) ? "block" : "forwarded"
            end

            # A variable that only unreachable statements assign may have no type.
            def declaration_lines(variables, indent)
              held = variables.reject { it.type.nil? || valueless?(it.type) || captured?(it) }
              name_variables(held).map do |variable|
                "#{indent}#{cpp_type(variable.type)} #{@names[variable]}{#{initial_value(variable)}};"
              end
            end

            # The self of the program is a C++ variable too, which its environment copies.
            def captured?(variable) = @members.key?(variable) && !unchanging?(variable)

            def initial_value(variable)
              return "&main_object" if variable.equal?(@self_variable)

              "2" if variable.type == :Bool?
            end

            def parameter_type(variable)
              capacities.key?(variable) ? "#{region_type(variable)}*" : cpp_type(variable.type)
            end

            def struct_type(type)
              return "::BareRuby::Array<#{element_cpp_type(type)}>" if array?(type)
              return "::BareRuby::String" if string?(type)

              "::BareRuby::aot::#{@structs.fetch(non_nil_type(type))}"
            end

            # An element without a C++ value still counts in the length, so a bool takes its place.
            def element_cpp_type(type)
              element = element_type(type)
              valueless?(element) ? "bool" : cpp_type(element)
            end

            # The values of these types include one for nil, so a value has the same C++ type with and without nil.
            def nil_inside?(type) = instance?(type) || proc?(type) || %i[Symbol Symbol?].include?(type)

            # An instance is a pointer to its struct, and nil is the null pointer.
            def instance?(type) = array?(type) || string?(type) || @structs.key?(non_nil_type(type))

            # An array points to its elements, whose struct needs a declaration too.
            def pointed_type(type) = array?(type) ? pointed_type(element_type(type)) : non_nil_type(type)

            def nilable_class?(type) = nilable?(type) && class_value?(non_nil_type(type))

            # rubocop:disable-next Metrics/CyclomaticComplexity, Metrics/MethodLength -- one case gives the type of every kind of expression
            def expression_type(node)
              case node
              in Compiler::ASTIR::BareRubyAST::IntegerNode then node.value.bit_length < 32 ? :Int32 : :Int64
              in Compiler::ASTIR::BareRubyAST::FloatNode then :Float
              in Compiler::ASTIR::BareRubyAST::SymbolNode then :Symbol
              in Compiler::ASTIR::BareRubyAST::StringNode | Compiler::ASTIR::BareRubyAST::InterpolatedStringNode
                :String
              in Compiler::ASTIR::BareRubyAST::TrueNode | Compiler::ASTIR::BareRubyAST::FalseNode then :Bool
              in Compiler::ASTIR::BareRubyAST::NilNode | Compiler::ASTIR::BareRubyAST::MethodDefinitionNode then :nil
              in Compiler::ASTIR::BareRubyAST::LocalVariableReadNode | Compiler::ASTIR::BareRubyAST::IfNode |
                 Compiler::ASTIR::BareRubyAST::CaseNode | Compiler::ASTIR::BareRubyAST::AndNode |
                 Compiler::ASTIR::BareRubyAST::OrNode | Compiler::ASTIR::BareRubyAST::WhileNode |
                 Compiler::ASTIR::BareRubyAST::UntilNode | Compiler::ASTIR::BareRubyAST::StatementsNode |
                 Compiler::ASTIR::BareRubyAST::ConstantReadNode |
                 Compiler::ASTIR::BareRubyAST::GlobalVariableReadNode |
                 Compiler::ASTIR::BareRubyAST::ClassVariableReadNode |
                 Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode |
                 Compiler::ASTIR::BareRubyAST::AndWriteNode | Compiler::ASTIR::BareRubyAST::OrWriteNode |
                 Compiler::ASTIR::BareRubyAST::CallNode | Compiler::ASTIR::BareRubyAST::SuperNode |
                 Compiler::ASTIR::BareRubyAST::YieldNode | Compiler::ASTIR::BareRubyAST::ProcCallNode |
                 Compiler::ASTIR::BareRubyAST::ClassNode | Compiler::ASTIR::BareRubyAST::ModuleNode |
                 Compiler::ASTIR::BareRubyAST::SingletonClassNode | Compiler::ASTIR::BareRubyAST::ArrayNode |
                 Compiler::ASTIR::BareRubyAST::RangeNode | Compiler::ASTIR::BareRubyAST::BeginNode
                node.type
              in Compiler::ASTIR::BareRubyAST::PrimitiveCallNode then primitive_type(node)
              in Compiler::ASTIR::BareRubyAST::WriteNode then chain_type(node.value)
              in Compiler::ASTIR::BareRubyAST::ReturnNode then :never
              in Compiler::ASTIR::BareRubyAST::NewInstanceNode then instance_type(node)
              # Every Proc has the same C++ type, so this type leaves out the parameters and the value.
              in Compiler::ASTIR::BareRubyAST::LambdaNode then :"Proc[]"
              end
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case writes every kind of expression
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case writes every kind of expression
            def expression(node)
              case node
              in Compiler::ASTIR::BareRubyAST::IntegerNode then node.value.to_s
              in Compiler::ASTIR::BareRubyAST::FloatNode then "#{node.value}f"
              in Compiler::ASTIR::BareRubyAST::SymbolNode then "#{node.id}u"
              in Compiler::ASTIR::BareRubyAST::StringNode
                "const_cast<::BareRuby::String*>(#{string_address(node)})"
              in Compiler::ASTIR::BareRubyAST::TrueNode then "true"
              in Compiler::ASTIR::BareRubyAST::FalseNode then "false"
              in Compiler::ASTIR::BareRubyAST::NilNode | Compiler::ASTIR::BareRubyAST::MethodDefinitionNode then nil
              in Compiler::ASTIR::BareRubyAST::LocalVariableReadNode then read(node)
              in Compiler::ASTIR::BareRubyAST::ConstantReadNode then read_constant(node)
              in Compiler::ASTIR::BareRubyAST::GlobalVariableReadNode then read_global_variable(node)
              in Compiler::ASTIR::BareRubyAST::ClassVariableReadNode then read_class_variable(node)
              in Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode then read_instance_variable(node)
              in Compiler::ASTIR::BareRubyAST::WriteNode then write(node)
              in Compiler::ASTIR::BareRubyAST::CallNode then call(node)
              in Compiler::ASTIR::BareRubyAST::LambdaNode then literal_code(node)
              in Compiler::ASTIR::BareRubyAST::SuperNode | Compiler::ASTIR::BareRubyAST::YieldNode |
                 Compiler::ASTIR::BareRubyAST::ProcCallNode
                lowered_call(node, nil, value_used: true).last
              in _ if any_kind?(node, LITERALS) then lowered_literal(node, nil).last
              in Compiler::ASTIR::BareRubyAST::PrimitiveCallNode then lowered_primitive(node, nil).last
              in Compiler::ASTIR::BareRubyAST::IfNode then if_expression(node)
              in Compiler::ASTIR::BareRubyAST::CaseNode then case_expression(node)
              in Compiler::ASTIR::BareRubyAST::AndNode | Compiler::ASTIR::BareRubyAST::OrNode
                logical_expression(node)
              in Compiler::ASTIR::BareRubyAST::StatementsNode then branch_value(node.body, node.type)
              in Compiler::ASTIR::BareRubyAST::AndWriteNode | Compiler::ASTIR::BareRubyAST::OrWriteNode
                logical_write_expression(node)
              end
            end

            def read(node)
              return nil if valueless?(node.type)

              storage_type = node.variable.type
              name = @names.fetch(node.variable)
              return name if node.type == storage_type || nil_inside?(storage_type)
              return "(#{name} == 1)" if storage_type == :Bool?

              "#{name}.value"
            end

            def read_global_variable(node) = @storages[node.name]&.name

            def read_instance_variable(node)
              storage = instance_storage(node)
              convert(storage_code(storage), storage.type, node.type)
            end

            def read_constant(node)
              comma_code([chain_code(node.receiver), constant_code(node)])
            end

            def constant_code(node)
              return if always_initialized?(node) && valueless?(node.type)

              candidate_code(node, storages(node).map { read_code(it, node.type) })
            end

            def always_initialized?(node) = storages(node).last.initialized == "true"

            def read_code(storage, type)
              valueless?(type) ? "static_cast<void>(0)" : convert(storage_code(storage), storage.type, type)
            end

            # Ruby fails when no candidate has a value yet.
            def candidate_code(node, codes)
              choices = storages(node).map(&:initialized).zip(codes)
              choices << [nil, failing_value(:NameError, node.type, node)] unless always_initialized?(node)
              choice_code(choices)
            end

            # Ruby fails when both a class and an ancestor of it have the variable.
            def read_class_variable(node)
              storages = storages(node)
              codes = storages.each_with_index.map do |storage, index|
                others = storages.drop(index + 1).map(&:initialized).join(" || ")
                code = read_code(storage, node.type)
                others.empty? ? code : "(#{others} ? #{failing_value(:RuntimeError, node.type, node)} : #{code})"
              end
              candidate_code(node, codes)
            end

            # The conditions on which an access to a variable of several classes, or to one without a value, fails.
            def access_failures(node, reads:)
              target = node.target.after
              states = storages(target).map(&:initialized)
              [*(overtaken_failure(states) if chosen_write?(target)), *(missing_failure(states) if reads)]
            end

            def overtaken_failure(states)
              pairs = states.combination(2).map { it.join(" && ") }
              [[pairs.one? ? pairs.first : pairs.map { "(#{it})" }.join(" || "), :RuntimeError]]
            end

            def missing_failure(states)
              states.last == "true" ? [] : [[states.map { "!#{it}" }.join(" && "), :NameError]]
            end

            def access_check_lines(node, indent, reads:)
              access_failures(node, reads:).map do |condition, class_name|
                check_line(condition, class_name, indent, node)
              end
            end

            def access_check_codes(node, reads:)
              access_failures(node, reads:).map do |condition, class_name|
                check_code("!(#{condition})", class_name, node)
              end
            end

            def choice_code(choices)
              *others, (_, last) = choices
              return last if choices.map(&:last).uniq.one?

              others.reverse.reduce(last) { |otherwise, (state, code)| "(#{state} ? #{code} : #{otherwise})" }
            end

            def storage_code(storage) = (storage.name unless valueless?(storage.type))

            def write(node) = comma_code([receiver_code(node.target.after), *write_codes(node)])

            def write_codes(node)
              target = node.target.after
              return chosen_write_codes(node) if chosen_write?(target)

              storage = storage(target)
              type = storage.type
              value = chain_code(node.value)
              value = "#{storage.name} = #{convert(value, chain_type(node.value), type)}" unless valueless?(type)
              [holding_code(target), value, initialization(storage)].compact
            end

            def receiver_code(target)
              chain_code(target.receiver) if target.is_a?(Compiler::ASTIR::BareRubyAST::ConstantTargetNode)
            end

            def chosen_write?(target)
              target.is_a?(Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode) && target.owners.size > 1
            end

            # Ruby writes a class variable to the class that has it at the end of the evaluation of the value,
            # so the value is held before the class is chosen.
            def chosen_write_codes(node)
              value = chain_code(node.value)
              type = chain_type(node.value)
              value = "#{temporary(node, type, "assigned")} = #{value}" unless valueless?(type)
              choices = storage_choices(node).map { |state, codes| [state, "static_cast<void>(#{comma_code(codes)})"] }
              [value, *access_check_codes(node, reads: false), choice_code(choices)].compact
            end

            def chosen_write_lines(node, indent)
              type = chain_type(node.value)
              destination = [:assign, temporary(node, type, "assigned"), type] unless valueless?(type)
              *others, (_, origin_codes) = storage_choices(node)
              arms = others.each_with_index.flat_map do |(state, codes), index|
                ["#{"} else " unless index.zero?}if (#{state}) {", *codes.map { "  #{it};" }]
              end
              lines = [*arms, "} else {", *origin_codes.map { "  #{it};" }, "}"]
              [*body_lines(node.value, destination, indent), *access_check_lines(node, indent, reads: false),
               *lines.map { "#{indent}#{it}" }]
            end

            def storage_choices(node)
              type = chain_type(node.value)
              origin, *others = storages(node.target.after)
              choices = others.map { [it.initialized, [assignment(it, @names[node], type)].compact] }
              [*choices, [nil, [assignment(origin, @names[node], type), initialization(origin)].compact]]
            end

            def assignment(storage, code, type)
              "#{storage.name} = #{convert(code, type, storage.type)}" unless valueless?(storage.type)
            end

            def storages(node) = node.owners.map { @storages.fetch([it, node.name]) }

            def initialization(storage)
              "#{storage.initialized} = true" if storage.name && ![nil, "true"].include?(storage.initialized)
            end

            def logical_write_lines(node, destination, indent)
              receiver = receiver_lines(node, indent)
              return receiver unless completes?(node.target)

              receiver += access_check_lines(node, indent, reads: and_write?(node))
              return [*receiver, *unwritten_lines(node, destination, indent)] if skipped?(node.value)

              condition = logical_write_condition(node)
              return [*receiver, *assigned_lines(node, destination, indent)] if always_writes?(node, condition)
              return [*receiver, *guarded_write_lines(node, condition, indent)] unless destination

              [*receiver, *write_or_keep_lines(node, condition, destination, indent)]
            end

            def unwritten_lines(node, destination, indent)
              destination ? value_lines(kept_value(node), node.type, destination, indent) : []
            end

            def guarded_write_lines(node, condition, indent)
              condition = "!(#{condition})" unless and_write?(node)
              ["#{indent}if (#{condition}) {", *assignment_lines(node, "#{indent}  "), "#{indent}}"]
            end

            def write_or_keep_lines(node, condition, destination, indent)
              written = assigned_lines(node, destination, "#{indent}  ")
              kept = value_lines(kept_value(node), node.type, destination, "#{indent}  ")
              first, second = and_write?(node) ? [written, kept] : [kept, written]
              ["#{indent}if (#{condition}) {", *first, "#{indent}} else {", *second, "#{indent}}"]
            end

            def assigned_lines(node, destination, indent)
              lines = assignment_lines(node, indent)
              return lines unless destination && completes?(node.value)

              [*lines, *value_lines(written_value(node), chain_type(node.value), destination, indent)]
            end

            def logical_write_expression(node)
              checks = access_check_codes(node, reads: and_write?(node))
              comma_code([receiver_code(node.target.after), *checks, logical_write_value(node)])
            end

            def logical_write_value(node)
              return typed_value(kept_value(node), node.type, node.type) if skipped?(node.value)

              condition = logical_write_condition(node)
              written = comma_code([*write_codes(node), written_value(node)])
              written = typed_value(written, chain_type(node.value), node.type)
              always_writes?(node, condition) ? written : write_or_keep_code(node, condition, written)
            end

            def write_or_keep_code(node, condition, written)
              kept = typed_value(kept_value(node), node.type, node.type)
              first, second = and_write?(node) ? [written, kept] : [kept, written]
              "(#{condition} ? #{first} : #{second})"
            end

            def and_write?(node) = node.is_a?(Compiler::ASTIR::BareRubyAST::AndWriteNode)

            def always_writes?(node, condition) = condition == and_write?(node).to_s

            # An or-assignment also runs for a variable that has no value yet, so it looks at the state of
            # the last candidate too.
            def logical_write_condition(node)
              storages = storages(node.target.after)
              choices = storages.map { [it.initialized, truth_code(storage_code(it), it.type, true)] }
              choices[-1] = [nil, both_code(*choices.last)] unless and_write?(node)
              choice_code(choices)
            end

            def both_code(state, truth)
              return truth if state == "true" || truth == "false"

              truth == "true" ? state : "#{state} && #{truth}"
            end

            def kept_value(node)
              return nil if valueless?(node.type)

              choices = storages(node.target.after).map do |storage|
                code = storage_code(storage)
                value = and_write?(node) ? falsy_value(code, storage.type) : truthy_value(code, storage.type)
                [storage.initialized, convert(*value, node.type)]
              end
              choice_code(choices)
            end

            def storage(target)
              case target
              in Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode[variable:] then variable_storage(variable)
              in Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode then instance_storage(target)
              else @storages.fetch(storage_key(target)) { Storage.new(nil, target.type, nil) }
              end
            end

            def instance_storage(node)
              type = @self_variable.type
              return @storages.fetch([type, node.name]) { Storage.new(nil, node.type, nil) } if class_value?(type)
              return frozen_storage(node, type) if frozen_variable?(type, node)

              Storage.new("#{@names.fetch(@self_variable)}->#{field_name(node.name)}", node.type, nil)
            end

            # A range is frozen too, but its ends are instance variables that hold something.
            def frozen_variable?(type, node)
              type.match?(FROZEN_TYPES) || (range?(type) && node.is_a?(Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode))
            end

            # Ruby freezes the values that have no storage of their own, so an instance variable of theirs is always
            # nil and an assignment to it always fails.
            def frozen_storage(node, type)
              if node.is_a?(Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode) && node.type
                name = { nil: "NilClass" }.fetch(type) { type.match?(/\AU?Int/) ? "Integer" : type[/\A\w+/] }
                raise Compiler::Error, "#{node.span.path}:#{node.span.start_line}: can't modify frozen #{name}"
              end

              Storage.new(nil, :nil, nil)
            end

            def value_code(node)
              case node
              in Compiler::ASTIR::BareRubyAST::WriteNode then write_value(node)
              in Compiler::ASTIR::BareRubyAST::CallNode unless branching_call?(node)
                lowered_call(node, nil, value_used: true).last
              else expression(node)
              end
            end

            def chain_code(terminal)
              *statements, last = chain(terminal)
              comma_code([*statements.map { expression(it) }, (value_code(last) if last)])
            end

            def comma_code(codes)
              codes = codes.compact
              codes.size > 1 ? "(#{codes.join(", ")})" : codes.first
            end

            def chain_type(terminal) = terminal.after.terminal? ? :nil : expression_type(terminal.before)

            def call(node)
              branching_call?(node) ? branching_call(node) : lowered_call(node, nil, value_used: false).last
            end

            def invocation(node, callee, codes)
              codes = { **codes, **region_codes(node, @choices[node]), **block_codes(node, callee, codes) }
              arguments = parameter_variables(callee).map { codes.fetch(it) { @names.fetch(@self_variable) } }
              function = native?(callee) ? @native_headers.function_name(callee) : "::BareRuby::aot::#{@names.fetch(callee)}"
              "#{function}(#{arguments.join(", ")})"
            end

            def region_codes(node, choice = nil)
              regions = chain(node.region_arguments).group_by(&:parameter)
              regions.transform_values do |arguments|
                codes = arguments.map { region_code(it.region) }
                codes.one? || choice.nil? ? codes.last : "::BareRuby::moving::chosen({#{codes.join(", ")}}, #{choice})"
              end
            end

            def block_codes(node, callee, codes)
              taken_blocks(callee).to_h { [it, block_code(node, codes, it.type)] }
            end

            def taken_blocks(callee) = block_variable(callee).reject { valueless?(it.type) }

            def block_code(node, codes, type)
              value = block_value(node)
              return argument_code(codes[value], expression_type(value), type) if value

              literal = node.block.after
              return forwarded_block_code(node) if literal.terminal?

              literal_code(literal)
            end

            def literal_code(literal)
              environment = literal.environment ? @names.fetch(literal.environment) : "nullptr"
              "::BareRuby::Proc{#{@literals.fetch(literal)}, #{environment}}"
            end

            # A super without a block of its own hands on the block of the method around it.
            def forwarded_block_code(node)
              handed = node.is_a?(Compiler::ASTIR::BareRubyAST::SuperNode) && !valueless?(method_block(node)&.type)
              handed ? passed_block_code(node) : "::BareRuby::Proc{}"
            end

            def block_value(node)
              block = node.sub_code_blocks[:block]&.after
              block.expression.before if block.is_a?(Compiler::ASTIR::BareRubyAST::BlockArgumentNode)
            end

            # Ruby evaluates the value passed with & after the arguments, also when the method takes no block.
            def block_operands(node)
              value = block_value(node)
              return [] unless value

              [[value, value, called_definitions(node).any? { taken_blocks(it).any? } ? expression_type(value) : :nil]]
            end

            def called_definitions(node)
              case node
              in Compiler::ASTIR::BareRubyAST::ProcCallNode then node.callees
              in Compiler::ASTIR::BareRubyAST::CallNode then [node.callee, *node.nil_callee]
              else [node.callee]
              end
            end

            # A chain written inside an expression has no line for the declaration of its region, so the region is
            # declared where the temporaries are.
            def region_code(region)
              return room_name(region) unless region.type
              return @names.fetch(region) if exception_kind?(region)

              @temporaries << region_declaration(region) unless @names.key?(region)
              pointer = @region_pointers.key?(region) || region.sub_code_block_name == :region_parameters
              "#{"&" unless pointer}#{@names.fetch(region)}"
            end

            def room_name(region) = @names[region] ||= new_room("region")

            # A call whose receiver may be nil takes one of two ways, each with its own method. A way without
            # a method that takes the arguments fails, so it has no path and the other way is written alone.
            def value_path(node) = call_path(node, node.callee)

            def nil_path(node) = call_path(node, node.nil_callee)

            def call_path(node, callee)
              variables = argument_variables(callee, passed_arguments(node).map(&:name)) if callee
              [callee, variables] if variables
            end

            # The tree tells the parameters of the arguments for the method of the other way only.
            def argument_variables(callee, names)
              positional = positional_variables(callee, names.count(nil))
              keywords = keyword_variables(callee, names.compact)
              names.map { |name| name ? keywords.fetch(name) : positional.shift } if positional && keywords
            end

            def positional_variables(callee, count)
              parameters = chain(callee.positional_parameters)
              optional = parameters.select { default?(it) }
              omitted = parameters.size - count
              (parameters - optional.last(omitted)).map(&:variable) if omitted.between?(0, optional.size)
            end

            def keyword_variables(callee, names)
              parameters = chain(callee.keyword_parameters)
              required = parameters.reject { default?(it) }.map { it.variable.name }
              variables = parameters.to_h { [it.variable.name, it.variable] }
              variables if (names - variables.keys).empty? && (required - names).empty?
            end

            def default?(parameter) = !parameter.value.after.terminal?

            def nilable_receiver?(node)
              receiver = node.receiver.before
              !receiver.terminal? && nilable?(expression_type(receiver))
            end

            def branching_call?(node)
              return false unless node.is_a?(Compiler::ASTIR::BareRubyAST::CallNode) && nilable_receiver?(node)

              rejected_call?(node) || two_ways?(node)
            end

            def two_ways?(node)
              return false unless node.safe_navigation || completes?(node.arguments)

              !value_path(node).nil? && (node.safe_navigation || !nil_path(node).nil?)
            end

            # A safe navigation call that fails unless it is skipped.
            def rejected_call?(node)
              return false unless node.is_a?(Compiler::ASTIR::BareRubyAST::CallNode) && node.safe_navigation

              !node.failure_class.nil? && nilable_receiver?(node)
            end

            def skipped_call?(node)
              return false unless node.safe_navigation

              expression_type(node.receiver.before) == :nil || (nilable_receiver?(node) && value_path(node).nil?)
            end

            def branching_call(node)
              _lines, codes, evaluations = branch_operands(node, nil)
              ways = [value_path(node), nil_path(node)].map { path_code(node, it, codes) }
              comma_code([*evaluations, "(#{value_test(node.receiver.before, codes)} ? #{ways.join(" : ")})"])
            end

            def path_code(node, path, codes)
              return typed_value(nil, :nil, node.type) unless path

              _lines, code = lowered_path(node, path, codes, nil, value_used: true)
              typed_value(code, path_type(node, path), node.type)
            end

            def branching_call_lines(node, destination, indent)
              inner = "#{indent}  "
              lines, codes, evaluations = branch_operands(node, indent)
              lines.concat(evaluations.map { "#{indent}#{it};" })
              lines.push("#{indent}if (#{value_test(node.receiver.before, codes)}) {",
                         *way_lines(node, value_path(node), codes, destination, inner))
              return lines << "#{indent}}" if node.safe_navigation && destination.nil?

              [*lines, "#{indent}} else {", *path_lines(node, nil_path(node), codes, destination, inner), "#{indent}}"]
            end

            def way_lines(node, path, codes, destination, indent)
              return path_lines(node, path, codes, destination, indent) unless rejected_call?(node)

              lines = evaluated(node.arguments).flat_map { effect_lines(it.value, indent) }
              completes?(node.arguments) ? [*lines, "#{indent}#{failure_code(node.failure_class, node)};"] : lines
            end

            # rubocop:disable-next Metrics/AbcSize -- one method writes a path from its arguments to its value
            def path_lines(node, path, codes, destination, indent)
              return value_lines(nil, :nil, destination, indent) unless path
              unless completes?(node.arguments)
                return evaluated(node.arguments).flat_map { effect_lines(it.value, indent) }
              end

              lines, code = lowered_path(node, path, codes, indent, value_used: !destination.nil?)
              type = path_type(node, path)
              return left_path_lines(node, type, [lines, code], destination, indent) if left?(node) && destination

              lines, code = finished(node, (type if destination), [lines, code], indent)
              [*lines, *value_lines(code, type, destination, indent)]
            end

            def left_path_lines(node, type, (lines, code), destination, indent)
              lines, code = finished(node, node.type, [lines, common_value(code, type, node.type)], indent)
              [*lines, *value_lines(code, node.type, destination, indent)]
            end

            # Safe navigation evaluates the arguments only where the receiver is not nil.
            def branch_operands(node, indent)
              receiver = node.receiver.before
              arguments = argument_operands(node)
              operands = [[receiver, receiver, expression_type(receiver)]]
              operands.concat(arguments) unless node.safe_navigation
              held = !pure?(receiver) || arguments.any? { |_key, value, _type| !constant?(value) }
              lowered_operands(operands, indent, held ? [receiver] : [])
            end

            def value_test(value, codes)
              present_code(codes.fetch(value), expression_type(value))
            end

            def present_code(code, type)
              return operand(code) if nilable_class?(type)

              type == :Bool? ? "#{operand(code)} != 2" : presence_code(code, type)
            end

            # The two ways may pass one operand to parameters of different types, so each operand is held with
            # its own type and converted where it is passed.
            def argument_operands(node)
              arguments = chain(node.arguments)
              types = arguments.map { repeated?(it, arguments) ? :nil : expression_type(it.value.before) }
              values = arguments.map { it.value.before }
              [*values.zip(values, types), *block_operands(node)]
            end

            # A receiver that is not passed is still evaluated.
            def receiver_operands(node, path, checked)
              receiver = receiver(node)
              return [] unless receiver

              self_type = self_variable(path.first.body.after).type
              [[receiver, receiver, valueless?(self_type) && !checked ? self_type : expression_type(receiver)]]
            end

            # The value of an assignment to an attribute is the value assigned, whatever its method returns.
            def lowered_path(node, path, held, indent, value_used:)
              failure = missing_way_failure(node, path) if held.empty?
              written = assigned_value(node) if value_used
              reread = [nilable_argument(node, path) || written, *(receiver(node) if failure), *chosen_after(node)]
              operands = path_operands(node, path, held, failure)
              lines, codes, evaluations = lowered_operands(operands, indent, reread)
              codes = held.merge(codes)
              evaluations += [missing_way_check(node, path, codes, failure)] if failure
              choosing_call(node, lines, evaluations, indent) { path_value_codes(node, path, codes, written) }
            end

            def path_operands(node, path, held, checked)
              [*receiver_operands(node, path, checked), *argument_operands(node)].reject { held.key?(it.first) }
            end

            def path_value_codes(node, path, codes, written)
              code = chosen_row_code(node, path, codes)
              code = "static_cast<void>(#{code})" if written && codes[written].nil?
              [code, codes[written]]
            end

            # Ruby looks for the method after it evaluated the arguments.
            def missing_way_check(node, path, codes, failure)
              test = value_test(receiver(node), codes)
              check_code(path.first.equal?(node.callee) ? test : "!(#{test})", failure, node)
            end

            def missing_way_failure(node, path)
              return unless node.is_a?(Compiler::ASTIR::BareRubyAST::CallNode) && nilable_receiver?(node)

              path.first.equal?(node.callee) ? node.nil_failure_class : node.failure_class
            end

            # A super has no receiver of its own and passes the self of the method around it.
            def receiver(node)
              return if !node.is_a?(Compiler::ASTIR::BareRubyAST::CallNode) || node.receiver.after.terminal?

              node.receiver.before
            end

            def attribute_write?(node) = node.is_a?(Compiler::ASTIR::BareRubyAST::CallNode) && node.attribute_write

            def assigned_value(node) = (node.arguments.before.value.before if attribute_write?(node))

            def path_type(node, path)
              return expression_type(assigned_value(node)) if node.attribute_write

              nil_rows?(node, path) ? node.type : path.first.return_variable.type
            end

            # The rows that take nil belong to the way where the receiver is not nil.
            def nil_rows?(node, path) = path.first.equal?(node.callee) && nil_paths?(node)

            def nil_paths?(node) = chain(node.nil_argument_paths).any?

            def nilable_argument(node, path)
              return unless nil_rows?(node, path)

              chain(node.arguments).map { it.value.before }.find { nilable?(expression_type(it)) }
            end

            # The paths come in the order of the number of their nil arguments, so the last one is tested first. A path
            # without a row fails.
            def chosen_row_code(node, path, codes)
              return path_invocation(node, path, codes) unless nil_rows?(node, path)

              value_row = row_code(node, node.callee, codes)
              chain(node.nil_argument_paths).reduce(value_row) do |otherwise, nil_path|
                callee = nil_path.callee
                code = callee ? row_code(node, callee, codes) : failing_value(:TypeError, row_type(node), node)
                code == otherwise ? otherwise : "(#{value_tests(node, nil_path, codes)} ? #{otherwise} : #{code})"
              end
            end

            def value_tests(node, nil_path, codes)
              arguments = passed_arguments(node).values_at(*nil_path.nil_arguments)
              arguments.map { value_test(it.value.before, codes) }.join(" || ")
            end

            # The value of an assignment to an attribute is not the value its method returns, so the rows give none.
            def row_code(node, row, codes)
              typed_value(path_invocation(node, call_path(node, row), codes), row.return_variable.type, row_type(node))
            end

            def row_type(node) = attribute_write?(node) || any_kind?(node, CREATIONS) ? :nil : node.type

            def path_invocation(node, path, codes)
              values = passed_values(node, path)
              passed = values.to_h { |variable, value| [variable, passed_code(value, codes, variable.type)] }
              value = block_value(node)
              passed = { **passed, value => codes[value] } if value
              passed = { **passed, **created_self(node, path.first) } if any_kind?(node, CREATIONS)
              invocation(node, path.first, passed)
            end

            def created_self(node, callee) = { self_variable(callee.body.after) => region_code(node.region) }

            def passed_values(node, (callee, variables))
              receiver = receiver(node)
              values = variables.zip(passed_arguments(node).map { it.value.before })
              receiver ? [[self_variable(callee.body.after), receiver], *values] : values
            end

            # A raise takes a class before the argument that it passes to initialize.
            def passed_arguments(node)
              arguments = chain(node.arguments)
              node.is_a?(Compiler::ASTIR::BareRubyAST::RaiseExceptionNode) ? arguments.drop(1) : arguments
            end

            def passed_code(value, codes, type) = argument_code(codes[value], expression_type(value), type)

            # A C++ expression cannot hold a jump or a loop, so an expression that has one is written as
            # the statements that run before it and the expression that reads what they left.
            def lowered(node, indent)
              return [[], value_code(node)] unless stepwise?(node)

              unguarded?(node) ? guarded_value(node, indent) : lowered_steps(node, indent)
            end

            # rubocop:disable-next Metrics/CyclomaticComplexity, Metrics/MethodLength -- one case lowers every kind of expression
            def lowered_steps(node, indent)
              case node
              in _ if compound?(node) then lowered_compound(node, indent)
              in Compiler::ASTIR::BareRubyAST::InterpolatedStringNode then lowered_string(node, indent)
              in _ unless @reachable_code.completes?(node) then interrupted(node, indent)
              in _ if any_kind?(node, CALLS) then lowered_call(node, indent, value_used: true)
              in _ if any_kind?(node, LITERALS) then lowered_literal(node, indent)
              in Compiler::ASTIR::BareRubyAST::PrimitiveCallNode then lowered_primitive(node, indent)
              in Compiler::ASTIR::BareRubyAST::WriteNode then [write_lines(node, indent), written_value(node)]
              in Compiler::ASTIR::BareRubyAST::ConstantReadNode[receiver:]
                [body_lines(receiver, nil, indent), constant_code(node)]
              end
            end

            def guarded_value(node, indent)
              type = expression_type(node)
              return [statement_lines(node, nil, indent), nil] if valueless?(type) || !@reachable_code.completes?(node)

              name = temporary(node, type, "value")
              [statement_lines(node, [:assign, name, type], indent), name]
            end

            # The region may still hold the object that the same code created before, so its instance variables go back
            # to nil. The arguments may read that object, so they are evaluated before that.
            def new_instance_lines(node, indent)
              operands = nil_paths?(node) ? argument_operands(node) : argument_pairs(node)
              lines, codes, evaluations = lowered_operands(operands, indent, [*changing_argument(node)])
              reset = "*#{region_code(node.region)} = #{struct_type(node.region.type)}{}"
              [*lines, *[*evaluations, reset, initialize_code(node, codes)].map { "#{indent}#{it};" }]
            end

            # An argument that may be nil keeps its own type until a test of it chooses the row of a native initialize.
            def initialize_code(node, codes)
              return chosen_row_code(node, value_path(node), codes) if nil_paths?(node)

              invocation(node, node.callee, { **codes, **created_self(node, node.callee) })
            end

            def changing_argument(node)
              values = chain(node.arguments).map { it.value.before }
              values.grep_v(Compiler::ASTIR::BareRubyAST::LocalVariableReadNode).rfind { !constant?(it) }
            end

            # A literal writes a new value into its region every time it is evaluated.
            def lowered_literal(node, indent)
              array = node.is_a?(Compiler::ASTIR::BareRubyAST::ArrayNode)
              array ? lowered_array(node, indent) : lowered_range(node, indent)
            end

            def lowered_array(node, indent)
              type = element_type(node.type)
              lines, codes, evaluations = lowered_operands(chain(node.elements).map { [it, it, type] }, indent)
              [lines, comma_code([*evaluations, array_code(node, codes.values)])]
            end

            def array_code(node, codes)
              region = region_code(node.region)
              object = region.start_with?("&") ? "#{region.delete_prefix("&")}." : "#{region}->"
              held_literal_code(node, "#{object}assign({#{codes.map { it || "false" }.join(", ")}})")
            end

            def held_literal_code(node, code) = (listing_code(code, node.type) if node.records_holder) || code

            def lowered_range(node, indent)
              ends = checked_ends(node)
              lines, codes, evaluations = lowered_operands(range_operands(node), indent, ends.map(&:first))
              [lines, comma_code([*evaluations, *order_checks(ends, codes, node), range_code(node, codes.values)])]
            end

            # A Float that is not a number has no order with the other end. A literal is always a number.
            def checked_ends(node)
              ends = [node.left, node.right].map { chain(it).last }.zip(end_types(node.type))
              return [] if ends.any? { |_value, type| type == :nil } || ends.none? { number_test?(*it) }

              ends.select { |value, type| nilable?(type) || number_test?(value, type) }
            end

            def number_test?(value, type)
              non_nil_type(type) == :Float && !value.is_a?(Compiler::ASTIR::BareRubyAST::FloatNode)
            end

            def order_checks(ends, codes, node)
              return [] if ends.empty?

              present = ends.select { |_value, type| nilable?(type) }
              conditions = present.map { |value, type| present_code(codes.fetch(value), type) }
              [check_code("!(#{[*conditions, number_code(ends, codes)].join(" && ")})", :ArgumentError, node)]
            end

            # Only a Float that is not a number differs from itself.
            def number_code(ends, codes)
              numbers = ends.select { number_test?(*it) }
              tests = numbers.map { |value, type| convert(codes.fetch(value), type, :Float) }.map { "#{it} != #{it}" }
              "(#{tests.join(" || ")})"
            end

            def range_code(node, codes)
              record = "{}" if @object_moves.movable?(node.type)
              value = "#{struct_type(node.type)}{#{[*record, *codes.compact, node.exclude_end].join(", ")}}"
              region = region_code(node.region)
              object = region.start_with?("&") ? region.delete_prefix("&") : "*#{region}"
              held_literal_code(node, "&(#{object} = #{value})")
            end

            # An end is written in parentheses, so statements may run before the one that gives its value.
            def range_operands(node)
              [node.left, node.right].zip(end_types(node.type)).flat_map do |terminal, type|
                *statements, last = chain(terminal)
                [*statements.map { [it, it, :nil] }, *([[last, last, type]] if last)]
              end
            end

            # The bytes are on the stack of the function that is written here, so no function of the header can take
            # the memory for them.
            def lowered_string(node, indent)
              lines, texts = text_operands(node, indent)
              return [lines, nil] unless @reachable_code.completes?(node)

              region = region_code(node.region)
              object = region.start_with?("&") ? region.delete_prefix("&") : "*#{region}"
              parts = numbered("parts")
              @temporaries << "std::array<const ::BareRuby::String*, #{texts.size}> #{parts}{};"
              allocation, bytes = joined_bytes(node, "::BareRuby::joined_length(#{parts})")
              [[*lines, "#{indent}#{parts} = {#{texts.join(", ")}};", "#{indent}#{allocation};",
                "#{indent}#{object} = ::BareRuby::join(#{parts}, #{bytes});"], region]
            end

            def joined_bytes(node, length)
              raising = exception_kind?(node.region)
              if !raising && (@object_moves.made_again?(node) || @moved_strings.key?(node.region))
                room = content_room(node)
                start = "#{room}.start"
                return ["if (#{room}.small(#{length})) #{start} = __builtin_alloca(#{room}.grow())", start]
              end

              bytes = numbered("bytes")
              @temporaries << "void* #{bytes}{};"
              ["#{bytes} = #{raising ? "::BareRuby::allocate_exception_bytes" : "__builtin_alloca"}(#{length})", bytes]
            end

            # Ruby makes a string of each part before it evaluates the next one, and joins them after the last one.
            def text_operands(node, indent)
              operands = evaluated(node.parts).map { text_operand(it, indent) }
              [operands.flat_map(&:first), operands.map(&:last)]
            end

            def text_operand(part, indent)
              return [[], string_address(part)] if part.is_a?(Compiler::ASTIR::BareRubyAST::StringNode)
              return [body_lines(part.body, nil, indent), nil] unless completes?(part.body)

              value = temporary(part, part.type, "value") unless valueless?(part.type)
              lines = body_lines(part.body, ([:assign, value, part.type] if value), indent)
              part.type == :String ? [lines, value] : converted_operand(part, value, lines, indent)
            end

            def converted_operand(part, value, lines, indent)
              text = temporary(part, :String, "text") if @reachable_code.completes?(part)
              call = ["#{indent}#{"#{text} = " if text}#{text_code(part, value)};"]
              call = received_lines(part, call, [*(text if visited?(:String))], indent) if @object_moves.receives?(part)
              call += jumped_lines(part, nil, indent) if left?(part)
              [[*lines, *call], text]
            end

            def text_code(part, value)
              type = part.type
              return way_code(part, part.callee, value, type) unless nilable?(type)

              value_type = non_nil_type(type)
              present = failing_text(part.failure_class, part)
              present ||= way_code(part, part.callee, convert(value, type, value_type), value_type)
              absent = failing_text(part.nil_failure_class, part) || way_code(part, part.nil_callee, nil, :nil)
              "(#{present_code(value, type)} ? #{present} : #{absent})"
            end

            def failing_text(class_name, node) = (failing_value(class_name, :String, node) if class_name)

            def way_code(part, callee, value, type)
              return value unless callee

              variable = self_variable(callee.body.after)
              call = invocation(part, callee, { variable => (argument_code(value, type, variable.type) if value) })
              returned = callee.return_variable.type
              returned == :String ? call : named_text(call, returned, value, type)
            end

            # Ruby uses the class and the address of the object when its to_s gives no string.
            def named_text(call, returned, value, type)
              return "(#{call}, nullptr)" if returned == :never

              name = object_class(type)
              holder = numbered("named")
              @temporaries << "::BareRuby::NamedText<#{name.bytesize}> #{holder}{};"
              written = "#{holder}.write(#{string_literal(name)}, #{value || "nullptr"})"
              return "(#{call}, #{written})" unless returned == :String?

              given = numbered("given")
              @temporaries << "::BareRuby::String* #{given}{};"
              "((#{given} = #{call}) != nullptr ? #{given} : #{written})"
            end

            # A class is an instance of Class, and an integer of any width is an Integer.
            def object_class(type)
              return "Class" if class_value?(type)
              return "NilClass" if type == :nil

              type.match?(/\AU?Int\d+\z/) ? "Integer" : type[/\A[^\[{]+/]
            end

            def primitive_type(node)
              case node.name
              in :array_length | :pointer_size then :Int32
              in :array_element then element_read_type(element_type(@self_variable.type))
              in :array_store then chain_type(node.arguments.before.value)
              end
            end

            # An index outside the array reads nil.
            def element_read_type(type)
              return :nil if %i[never nil].include?(type)

              nilable?(type) ? type : :"#{type}?"
            end

            def lowered_primitive(node, indent)
              operands = argument_operands(node)
              lines, codes, evaluations = lowered_operands(operands, indent, repeated_operands(node, operands))
              arguments = operands.map { |key, _value, type| [codes[key], type] }
              [lines, comma_code([*evaluations, *index_checks(arguments, node), *primitive_codes(node, arguments)])]
            end

            # An assignment tests its index and gives its value after it stores the value.
            def repeated_operands(node, operands)
              repeated = node.name == :array_store ? operands : operands.select { |_key, _value, type| nilable?(type) }
              repeated.map { |_key, value, _type| value }
            end

            def index_checks(arguments, node)
              arguments.first(1).select { |_code, type| nilable?(type) }.map do |code, type|
                check_code(present_code(code, type), :TypeError, node)
              end
            end

            def primitive_codes(node, arguments)
              array = @names[@self_variable]
              case node.name
              in :pointer_size then ["static_cast<int32_t>(sizeof(void*))"]
              in :array_length then ["#{array}->length"]
              in :array_element then [element_code(node, array, *arguments)]
              in :array_store then store_codes(node, array, *arguments)
              end
            end

            def element_code(node, array, index)
              type = primitive_type(node)
              found = "#{array}->at(#{index_code(*index)})"
              return "static_cast<void>(#{found})" if valueless?(type)
              return "#{found} != nullptr" if nilable_class?(type)

              element = element_type(@self_variable.type)
              name = numbered("element")
              @temporaries << "#{cpp_type(element)}* #{name}{};"
              read = convert("*#{name}", element, type)
              "(#{name} = #{found}, #{name} != nullptr ? #{read} : #{convert(nil, :nil, type)})"
            end

            # The value of the assignment is the value assigned, whatever the element holds.
            def store_codes(node, array, index, (code, type))
              element = element_type(@self_variable.type)
              value = valueless?(element) ? "false" : convert(code, type, element)
              name = numbered("element")
              @temporaries << "#{element_cpp_type(@self_variable.type)}* #{name}{};"
              ["#{name} = #{array}->at(#{index_code(*index)})", element_check(node, name, index),
               *(listing_code(array, @self_variable.type) if node.records_holder), "*#{name} = #{value}",
               code || "static_cast<void>(0)"]
            end

            # A literal has as many elements as its region has room for, so no index after the last one can be written.
            def element_check(node, name, index)
              before, after = %i[IndexError RangeError].map { failure_code(it, node) }
              failure = before == after ? before : "#{index_code(*index)} < 0 ? #{before} : #{after}"
              "(#{name} != nullptr ? static_cast<void>(0) : #{failure})"
            end

            # Ruby drops the fraction of a Float index.
            def index_code(code, type)
              index = non_nil_type(type)
              index == :Float ? "static_cast<int32_t>(#{convert(code, type, index)})" : convert(code, type, index)
            end

            # An expression that does not complete leaves no value, and only the part of it that runs is written.
            def interrupted(node, indent)
              case node
              in _ if any_kind?(node, OPERATIONS) then interrupted_operation(node, indent)
              in Compiler::ASTIR::BareRubyAST::WriteNode then [write_lines(node, indent), nil]
              in Compiler::ASTIR::BareRubyAST::ConstantReadNode[receiver:] then [body_lines(receiver, nil, indent), nil]
              else [statement_lines(node, nil, indent), nil]
              end
            end

            def interrupted_operation(node, indent)
              operands = operands(node)
              stop = operands.index { !completes?(it) }
              return [unfinished_call_lines(node, indent), nil] unless stop

              [operands.take(stop + 1).flat_map { effect_lines(it, indent) }, nil]
            end

            def operands(node)
              case node
              in Compiler::ASTIR::BareRubyAST::ArrayNode then [node.elements]
              in Compiler::ASTIR::BareRubyAST::RangeNode then [node.left, node.right]
              in Compiler::ASTIR::BareRubyAST::CallNode then [node.receiver, *chain(node.arguments).map(&:value)]
              else chain(node.arguments).map(&:value)
              end
            end

            # The method of the call never returns, so the call gives no value.
            def unfinished_call_lines(node, indent)
              lines, code = lowered_call(node, indent, value_used: false)
              [*lines, *code_lines(code, indent)]
            end

            def lowered_compound(node, indent)
              completed = @reachable_code.completes?(node)
              return [compound_lines(node, nil, indent), nil] if !completed || valueless?(node.type)

              name = temporary(node, node.type, "value")
              [compound_lines(node, [:assign, name, node.type], indent), name]
            end

            def write_lines(node, indent)
              receiver = receiver_lines(node, indent)
              completes?(node.target) ? [*receiver, *assignment_lines(node, indent)] : receiver
            end

            def receiver_lines(node, indent)
              target = node.target.after
              return effect_lines(target.receiver, indent) if stepwise?(target)

              code_lines(receiver_code(target), indent)
            end

            def assignment_lines(node, indent)
              return body_lines(node.value, nil, indent) unless completes?(node.value)
              return chosen_write_lines(node, indent) if chosen_write?(node.target.after)

              receiver_write?(node) ? receiver_write_lines(node, indent) : storage_write_lines(node, indent)
            end

            def storage_write_lines(node, indent)
              storage = storage(node.target.after)
              lines = body_lines(node.value, write_destination(storage), indent)
              codes = [holding_code(node.target.after), initialization(storage)]
              [*lines, *codes.flat_map { code_lines(it, indent) }]
            end

            def holding_code(target)
              case target
              when Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode then captured_holding_code(target)
              when Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode then member_holding_code(target)
              end
            end

            # The object of a class has no address, and every move starts from its variables.
            def member_holding_code(target)
              return if valueless?(@self_variable.type) || !target.records_holder

              listing_code(@names.fetch(@self_variable), @self_variable.type)
            end

            def captured_holding_code(target)
              return unless @object_moves.records?(target)

              environment = @object_moves.stored_environment(target)
              listing_code(@names.fetch(environment), environment_type(environment))
            end

            def environment_holding_code(environment, region)
              listing_code(region, environment_type(environment)) if @object_moves.records?(environment)
            end

            # The program itself never ends, so it has no function that lists the objects.
            def listing_code(object, type)
              "::BareRuby::moving::hold(#{object})" if @frame_regions && @object_moves.holder?(type)
            end

            # An expanded call writes its receiver to the self of the method, and fails after its arguments when the
            # receiver is nil.
            def receiver_write?(node)
              return false unless node.is_a?(Compiler::ASTIR::BareRubyAST::WriteNode)

              target = node.target.after
              (target in Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode[variable: { name: :self }]) &&
                !nilable?(target.variable.type) && nilable?(chain_type(node.value))
            end

            def receiver_write_lines(node, indent)
              type = chain_type(node.value)
              name = temporary(node, type, "receiver")
              storage = storage(node.target.after)
              value = convert(name, type, storage.type)
              [*body_lines(node.value, [:assign, name, type], indent),
               *("#{indent}#{storage.name} = #{value};" unless valueless?(storage.type))]
            end

            def receiver_check_lines(node, indent)
              write = checked_receiver(node)
              return [] unless write

              test = present_code(@names.fetch(write), chain_type(write.value))
              [check_line("!(#{test})", :NoMethodError, indent, node)]
            end

            # The write of the receiver that Ruby finds to be nil after this last argument of an expanded call.
            def checked_receiver(node)
              expansion = node.parent
              return unless expansion.is_a?(Compiler::ASTIR::BareRubyAST::StatementsNode)

              write = chain(expansion.body).first
              write if receiver_write?(write) && argument_writes(expansion).last.equal?(node)
            end

            # The default values that follow the arguments are written in the method, not in the call.
            def argument_writes(expansion)
              receiver, *others = chain(expansion.body)
              writes = others.take_while do |node|
                node.is_a?(Compiler::ASTIR::BareRubyAST::WriteNode) && node.span.equal?(expansion.span)
              end
              [receiver, *writes.select { passed?(chain(it.value).first.span, expansion) }]
            end

            # The block of an outer expanded call takes the place of a yield in an argument and the span of that call.
            def passed?(span, expansion)
              inside_span?(span, expansion.span) || expansion_around?(span, expansion.parent)
            end

            def inside_span?(span, call)
              span.path == call.path && span.start_offset >= call.start_offset && span.end_offset <= call.end_offset
            end

            def expansion_around?(span, node)
              return false if node.nil?

              (node.is_a?(Compiler::ASTIR::BareRubyAST::StatementsNode) && node.span.equal?(span)) ||
                expansion_around?(span, node.parent)
            end

            def code_lines(code, indent) = code ? ["#{indent}#{code};"] : []

            def written_value(node)
              return @names[node] if chosen_write?(node.target.after)

              storage = storage(node.target.after)
              return nil if valueless?(storage.type)

              stored_value(storage.name, storage.type, chain_type(node.value))
            end

            def lowered_call(node, indent, value_used:)
              lowered = lowered_invocation(node, indent, value_used:)
              type = expression_type(node) if value_used
              lowered = [lowered.first, own_value(node, lowered.last, type)] if type && broken?(node)
              finished(node, type, lowered, indent)
            end

            # Takes what the callee left before the next line runs.
            def finished(node, type, lowered, indent)
              return receiving?(node) ? received(node, type, lowered, indent) : lowered unless left?(node)

              lines, code =
                receiving?(node) ? received(node, type, lowered, indent) : called(node, type, lowered, indent)
              result = [:assign, code, type] if code && !valueless?(type)
              [[*lines, *jumped_lines(node, result, indent)], (code if @reachable_code.completes?(node))]
            end

            def called(node, type, (lines, code), indent)
              return [lines, code] if node.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode)

              name = temporary([], type, "called") unless valueless?(type)
              [[*lines, *code_lines([name, code].compact.join(" = "), indent)], name]
            end

            def left?(node) = @leaving_code.targets(node).any?

            def broken?(node)
              @leaving_code.targets(node).any? { @leaving_code.breaks?(it) && @leaving_code.arrives?(node, it) }
            end

            # The value that the method gives, in the type that the values of the breaks have too.
            def own_value(node, code, type)
              path = value_path(node) || nil_path(node)
              nilable = node.is_a?(Compiler::ASTIR::BareRubyAST::CallNode) && nilable_receiver?(node)
              own = nilable || nil_rows?(node, path) ? node.type : path.first.return_variable.type
              common_value(code, own, type)
            end

            def common_value(code, type, common)
              type == :never && !valueless?(common) ? default_after(code, common) : typed_value(code, type, common)
            end

            # The objects that the callee moved are on the reverse stack until the caller gives them room, so nothing
            # runs between the call and that.
            def received(node, type, (lines, code), indent)
              created = node.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode)
              return [[*lines[...-1], *received_lines(node, lines.last(1), [], indent)], code] if created

              name = temporary([], type, "received") unless valueless?(type)
              call = code_lines([name, code].compact.join(" = "), indent)
              [[*lines, *received_lines(node, call, [*(name if visited?(type))], indent)], name]
            end

            def receiving?(node) = any_kind?(node, CALLS) && @object_moves.receives?(node)

            # rubocop:disable-next Metrics/CyclomaticComplexity -- one case lowers every kind of call
            def lowered_invocation(node, indent, value_used:)
              case node
              in Compiler::ASTIR::BareRubyAST::NewInstanceNode[region:]
                [new_instance_lines(node, indent), (region_code(region) if value_used)]
              in _ if block_query?(node) then [[], block_query_code(node)]
              in _ if proc_creation?(node) then lowered_proc(node, indent, value_used:)
              in Compiler::ASTIR::BareRubyAST::SuperNode then lowered_super(node, indent, value_used:)
              in _ if any_kind?(node, BLOCK_CALLS) then lowered_block_call(node, indent)
              in _ if skipped_call?(node) then lowered(node.receiver.before, indent)
              else lowered_method_call(node, indent, value_used:)
              end
            end

            def lowered_block_call(node, indent)
              arguments = argument_operands(node)
              literals = reached_literals(node)
              reread = [*reread_values(node, arguments, literals), *chosen_after(node)]
              lines, codes, evaluations = lowered_operands(arguments, indent, reread)
              choosing_call(node, lines, [*evaluations, *block_checks(node)], indent) do
                [chosen_block_code(node, literals, literals.map { block_call_code(node, it, codes) })]
              end
            end

            def proc_creation?(node) = (node in { callee: { kind: :builtin_def, name: :proc | :lambda } })

            # The block or the lambda whose Proc this expression always gives.
            def created_literal(node)
              return node if node.is_a?(Compiler::ASTIR::BareRubyAST::LambdaNode)

              node.block.after if proc_creation?(node) && block_value(node).nil?
            end

            # The Proc of a block passed with & is that same Proc, so a lambda stays a lambda.
            def lowered_proc(node, indent, value_used:)
              value = block_value(node)
              return [[], (literal_code(node.block.after) if value_used)] unless value

              type = expression_type(value)
              return lowered(value, indent) unless nilable?(type)

              lines, codes, evaluations = lowered_operands([[value, value, type]], indent, [value])
              check = check_code(presence_code(codes[value], type), :ArgumentError, node)
              [lines, comma_code([*evaluations, check, codes[value]])]
            end

            # Primitive.proc_call calls the Proc that is the self of the method around it.
            def called_variable(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::YieldNode) ? node.block_parameter : enclosing_self(node)
            end

            def called_code(node)
              variable = called_variable(node)
              @names.fetch(@assigned_blocks.fetch(variable, variable))
            end

            def block_checks(node)
              type = called_variable(node).type
              nilable?(type) ? [check_code(presence_code(called_code(node), type), :LocalJumpError, node)] : []
            end

            def passed_block_code(node)
              variable = method_block(node)
              @names.fetch(@assigned_blocks.fetch(variable, variable))
            end

            # Ruby evaluates the arguments that no parameter takes too, and evaluates all of them before it looks for
            # the block.
            def reread_values(node, arguments, literals)
              values = arguments.map(&:first).reject { pure?(it) }
              return values if literals.size > 1 || nilable?(called_variable(node).type)

              values - BlockBinding.new(node, literals.first).taken
            end

            def chosen_block_code(node, literals, calls)
              block = called_code(node)
              *tested, last = literals.zip(calls)
              return last.last if tested.empty?

              tests = tested.map { |literal, code| "#{block}.literal == #{@literals.fetch(literal)} ? #{code} : " }
              "(#{tests.join}#{last.last})"
            end

            def block_call_code(node, literal, codes)
              return failing_value(:ArgumentError, node.type, node) unless accepts?(literal, node)

              binding = BlockBinding.new(node, literal)
              array = codes.fetch(binding.array) if binding.array
              arguments = [*outer_arguments(node, literal), *parameter_codes(binding, codes), *array]
              code = "::BareRuby::aot::#{block_name(literal, binding)}(#{arguments.join(", ")})"
              block_result_code(code, literal.return_variable.type, node.type)
            end

            def outer_arguments(node, literal)
              regions = region_codes(node, @choices[node]).values_at(*variables(literal.region_parameters))
              literal.environment ? [environment_argument(node, literal), *regions] : regions
            end

            def block_result_code(code, type, yield_type)
              return code if valueless?(yield_type)

              type == :never ? default_after(code, yield_type) : convert(code, type, yield_type)
            end

            def parameter_codes(binding, codes)
              block_parameters(binding).map do |variable|
                value = binding.values.fetch(variable)
                argument_code(codes.fetch(value), expression_type(value), variable.type)
              end
            end

            def environment_argument(node, literal)
              "static_cast<#{environment_pointer(literal)}>(#{called_code(node)}.environment)"
            end

            def block_query?(node)
              node in { callee: { kind: :builtin_def, name: :block_given? } }
            end

            def block_query_code(node)
              variable = method_block(node)
              return "false" if valueless?(variable&.type)

              nilable?(variable.type) ? presence_code(passed_block_code(node), variable.type) : "true"
            end

            # A block has a yield and a block_given? of the method around it.
            def method_block(node)
              node = node.parent until node.nil? || node.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              chain(node.block_parameter).first&.variable if node
            end

            def lowered_super(node, indent, value_used:)
              path = value_path(node)
              return lowered_path(node, path, {}, indent, value_used:) if nil_rows?(node, path)

              lines, codes, evaluations = lowered_operands(argument_pairs(node), indent, chosen_after(node))
              choosing_call(node, lines, evaluations, indent) { [invocation(node, node.callee, codes)] }
            end

            def lowered_method_call(node, indent, value_used:)
              path = value_path(node) || nil_path(node)
              if nilable_receiver?(node) || (value_used && node.attribute_write) || (path && nil_rows?(node, path))
                return lowered_path(node, path, {}, indent, value_used:)
              end

              lines, codes, evaluations = lowered_operands(call_operands(node), indent, chosen_after(node))
              choosing_call(node, lines, evaluations, indent) { [invocation(node, node.callee, codes)] }
            end

            # The evaluation of an argument may store an object that then takes one of the regions, so the choice
            # follows all the arguments.
            def choosing_call(node, lines, evaluations, indent)
              return [lines, comma_code([*evaluations, *yield])] unless choosing?(node)

              choice = choice_line(node, indent)
              [[*lines, *evaluations.map { "#{indent}#{it};" }, choice], comma_code(yield)]
            end

            def choosing?(node) = any_kind?(node, CALLS) && @object_moves.candidates(node).any?

            def chosen_after(node)
              return [] unless choosing?(node)

              [*receiver(node), *chain(node.arguments).map { it.value.before }, *block_value(node)]
            end

            def choice_line(node, indent)
              name = @choices[node] = numbered("choice")
              @temporaries << "std::size_t #{name}{};"
              "#{indent}#{name} = #{unused_code(node)};"
            end

            def unused_code(node)
              candidates = @object_moves.candidates(node).map { |set| "{#{set.map { region_code(it) }.join(", ")}}" }
              objects = chain(node.region_holders).flat_map { holder_codes(it) }.uniq
              "::BareRuby::moving::unused({#{candidates.join(", ")}}, {#{objects.join(", ")}})"
            end

            # A constant or a class variable has a storage in each class that Ruby may find it in.
            def holder_codes(holder)
              base = holder.base.after
              type = expression_type(base)
              codes = any_kind?(base, OWNED_READS) ? storages(base).map(&:name) : [expression(base)]
              codes.uniq.map { held_code(it, type, holder.path, []) }
            end

            # The path leads nowhere when a variable on it is nil or an array on it has no such element. The region of a
            # Proc is the one of its environment.
            def held_code(code, type, path, conditions)
              return guarded_code(proc?(type) ? "#{operand(code)}.environment" : code, conditions) if path.empty?

              step, *rest = path
              type = non_nil_type(type)
              return stored_code(type, step, rest) if class_value?(type)

              conditions += ["#{code} != nullptr"] unless code == @names[@self_variable]
              return held_code(member_code(code, step), member_type(type, step), rest, conditions) if step.is_a?(Symbol)

              found = "#{operand(code)}->at(#{step})"
              held_code("*#{found}", element_type(type), rest, [*conditions, "#{found} != nullptr"])
            end

            def guarded_code(code, conditions)
              conditions.empty? ? code : "(#{conditions.join(" && ")} ? #{code} : nullptr)"
            end

            # The object that a class is keeps its instance variables, its class variables and its constants.
            def stored_code(type, name, path)
              storage = @storages.fetch([name.match?(/\A@[^@]/) ? type : class_name(type), name])
              held_code(storage.name, storage.type, path, [])
            end

            def member_code(code, name) = "#{operand(code)}->#{field_name(name)}"

            def member_type(type, name)
              return end_types(type).fetch(%i[@begin @end].index(name)) if range?(type)

              @object_moves.member_types.fetch([non_nil_type(type), name])
            end

            # The operands before the last one that jumps or loops are held in temporaries, so a branch that writes
            # a local variable after one of them is read does not change the value passed. The operands are
            # evaluated in the order they are written and passed in the order of the parameters.
            def lowered_operands(operands, indent, reread = [])
              last = operands.rindex { |_key, value, _type| stepwise?(value) }
              held = last ? operands.first(last + 1) : []
              lines, codes = held_operands(held, indent)
              rest, evaluations = operand_codes(operands.drop(held.size), reread)
              [lines, codes.merge(rest), evaluations]
            end

            def held_operands(operands, indent)
              lines = []
              codes = {}
              operands.each do |variable, value, type|
                codes[variable], held = held_operand(value, type, indent)
                lines.concat(held)
              end
              [lines, codes]
            end

            def held_operand(value, type, indent)
              return [argument_code(value_code(value), expression_type(value), type), []] if constant?(value)
              return [nil, statement_lines(value, nil, indent)] if valueless?(type)

              name = temporary(value, type)
              [name, statement_lines(value, [:assign, name, type], indent)]
            end

            def stepwise_in?(terminal) = chain(terminal).any? { stepwise?(it) }

            def stepwise?(node)
              return true if any_kind?(node, STEPS) || !@reachable_code.completes?(node) || separate_step?(node)
              return false if any_kind?(node, CALLABLES)

              node.sub_code_blocks.each_value.any? { !skipped?(it) && (stepwise_in?(it) || takes_region?(it)) }
            end

            # The call that is skipped for nil and the receiver of an expanded call are checked in a statement. The
            # choice of the regions for a call is a statement before the call, and one after it receives its objects.
            def separate_step?(node)
              rejected_call?(node) || receiver_write?(node) || choosing?(node) || receiving?(node) || left?(node) ||
                receiving_failures(node).any?
            end

            def takes_region?(terminal)
              nodes(terminal).any? { exception_region?(it) || it.is_a?(Compiler::ASTIR::BareRubyAST::EnvironmentNode) }
            end

            def call_operands(node)
              receiver = node.receiver.before
              return argument_pairs(node) if receiver.terminal?

              variable = self_variable(node.callee.body.after)
              type = native?(node.callee) ? variable.type : expression_type(receiver)
              [[variable, receiver, type], *argument_pairs(node)]
            end

            def argument_pairs(node)
              arguments = chain(node.arguments)
              [*arguments.map { [it.parameter, it.value.before, operand_type(it, arguments)] }, *block_operands(node)]
            end

            # Ruby evaluates every argument of a keyword written twice and passes the last one.
            def operand_type(argument, arguments)
              repeated?(argument, arguments) ? :nil : argument.parameter.type
            end

            def repeated?(argument, arguments)
              !argument.name.nil? && !arguments.rfind { it.name == argument.name }.equal?(argument)
            end

            # An operand whose code appears twice is held, so that it is evaluated once.
            def operand_codes(operands, reread)
              ordered = operands.count { |_key, value, _type| !constant?(value) } >= 2
              pairs = operands.map { |_key, value, type| operand_code(value, type, ordered || reread.include?(value)) }
              [operands.map(&:first).zip(pairs.map(&:first)).to_h, pairs.filter_map(&:last)]
            end

            def operand_code(value, type, held)
              code = argument_code(value_code(value), expression_type(value), type)
              return [nil, (code unless constant?(value) || pure?(value))] if valueless?(type)
              return [code, nil] unless held && !constant?(value)

              name = temporary(value, type)
              [name, "#{name} = #{code}"]
            end

            def constant?(node)
              case node
              in _ if any_kind?(node, CONSTANT_NODES) || block_query?(node) || created_literal(node) then true
              in Compiler::ASTIR::BareRubyAST::LocalVariableReadNode
                valueless?(node.type) || fixed_variable?(node.variable)
              in Compiler::ASTIR::BareRubyAST::ConstantReadNode then fixed_constant?(node)
              else false
              end
            end

            def fixed_constant?(node)
              valueless?(node.type) && always_initialized?(node) && chain(node.receiver).all? { constant?(it) }
            end

            def fixed_variable?(variable)
              variable.name == :self || (@block_parameters.key?(variable) && !@assigned_blocks.key?(variable))
            end

            def temporary(value, type, prefix = "arg")
              @names[value] = numbered(prefix)
              @temporaries << "#{cpp_type(type)} #{@names[value]}{};"
              @names[value]
            end

            def write_value(node)
              target = node.target.after
              storage = storage(target)
              return write(node) if valueless?(storage.type)
              return comma_code([receiver_code(target), *write_codes(node), written_value(node)]) if storage.initialized

              stored_value("(#{write(node)})", storage.type, expression_type(node))
            end

            # Ruby gives the assigned value, so a variable that may be nil gives back the value it was given.
            def stored_value(code, storage_type, value_type)
              return code if nil_inside?(storage_type)
              return code unless nilable?(storage_type) && !nilable?(value_type) && !valueless?(value_type)
              return "(#{code} == 1)" if storage_type == :Bool?

              "#{code}.value"
            end

            # A native method may take an integer wider than the value passed to it.
            def argument_code(code, from_type, to_type)
              converted = convert(code, from_type, to_type)
              value_type = non_nil_type(from_type)
              return converted if value_type == to_type || ![value_type, to_type].all?(/\AU?Int\d+\z/)

              "static_cast<#{cpp_type(to_type)}>(#{converted})"
            end

            def convert(code, from_type, to_type)
              return code if from_type == to_type || valueless?(to_type) || nil_inside?(from_type)
              return nilable_value(code, from_type, to_type) if nilable?(to_type)

              nilable?(from_type) ? non_nil_value(code, from_type) : code
            end

            def nilable_value(code, from_type, to_type)
              return "static_cast<#{cpp_type(to_type)}>(#{code})" if nilable?(from_type)
              return fixed_value(code, from_type, to_type) if valueless?(from_type)
              return "static_cast<uint8_t>(#{code})" if to_type == :Bool?

              "#{cpp_type(to_type)}{true, #{code}}"
            end

            def non_nil_value(code, type) = type == :Bool? ? "#{operand(code)} == 1" : "#{operand(code)}.value"

            def fixed_value(code, from_type, to_type)
              value = if instance?(to_type) then "nullptr"
                      elsif nilable_class?(to_type) then class_value?(from_type).to_s
                      elsif to_type == :Bool? then "2"
                      else "#{cpp_type(to_type)}{}"
                      end
              code ? "(#{code}, #{value})" : value
            end
          end
        end
      end
    end
  end
end
