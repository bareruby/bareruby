# frozen_string_literal: true

require_relative "../../argument_mismatch"
require_relative "../../block_binding"
require_relative "cpp_lines"
require_relative "cpp_types"
require_relative "function_writer"
require_relative "jump_paths"
require_relative "name_counter"
require_relative "node_queries"
require_relative "program_layout"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # Writes main.cpp. It decides the names and the parameters of the functions, and FunctionWriter writes them.
          class MainSourceWriter # rubocop:disable Metrics/ClassLength -- one class keeps the tables that every function reads
            include CppTypes
            include NodeQueries

            FUNCTION_KINDS = %i[def attr_reader attr_writer].freeze
            # The names that the C functions of these methods have in CRuby.
            OPERATORS = {
              :[] => "aref", :[]= => "aset", :== => "eq", :=== => "eqq", :!= => "not_equal", :! => "not",
              :=~ => "match", :!~ => "not_match", :<=> => "cmp", :< => "lt", :<= => "le", :> => "gt", :>= => "ge",
              :+ => "plus", :- => "minus", :* => "mul", :/ => "div", :% => "modulo", :** => "pow", :<< => "lshift",
              :>> => "rshift", :& => "and", :| => "or", :^ => "xor", :~ => "comp", :+@ => "uplus", :-@ => "uminus"
            }.freeze

            # The names of the regions that main declares before the blocks of the programs.
            attr_reader :region_names

            # The object that stands for every variable that lasts until the program ends, and the function that visits
            # the raised exception. A program without such objects has neither.
            attr_reader :stored_root, :raised_visit

            # The labels of the nodes that a goto leaves or runs again. The functions of one block write the same nodes,
            # so they give them the same labels.
            attr_reader :labels, :retries

            def initialize(root, helpers)
              @root = root
              @leaving_code = LeavingCode.new(root)
              @helpers = [*helpers, @leaving_code, JumpPaths.new(@leaving_code)]
              @native_headers, @object_moves, @raising_code, *, @jump_paths = @helpers
              @name_counter = NameCounter.new
              @names = {}.compare_by_identity
              collect_descendants
              nodes = [@nodes, @failure_nodes, @nodes_by_class]
              @layout = ProgramLayout.new(root, nodes, @name_counter, @native_headers, @object_moves)
              collect_nodes
            end

            def source
              @region_names = {}.compare_by_identity
              @labels = {}.compare_by_identity
              @retries = {}.compare_by_identity
              @terminates = false
              code = [*namespace_lines, "", *main_lines]
              @names_proc = code.any? { it.include?("::BareRuby::Proc") }
              head = [*include_lines, "", *@layout.symbol_table_lines, *@layout.string_lines]
              "#{[*head, *code].join("\n")}\n"
            end

            def arrays? = @layout.arrays?

            def symbols? = @layout.symbols?

            def strings? = @layout.strings?

            # A call reads its Proc even when the program never makes one. The code that never runs makes no Proc, but
            # the declarations of its variables name the type, in main.cpp or in objects.hpp.
            def procs? = @literals.any? || reached_block_calls.any? || @names_proc || @layout.exposed_procs?

            def jumps? = @leaving_code.any?

            def objects_header = @layout.objects_header

            # The block of a required file is inside the one of the program that requires it, and its jumps and areas
            # end there, so it has a writer of its own.
            def program_lines(program) = written_lines { it.program_lines(program) }

            def function_header(method, parameters, name = @names.fetch(method))
              attribute = "[[noreturn]] " if method.return_variable.type == :never && !@leaving_code.left?(method)
              "#{attribute}#{return_type(method)} #{name}(#{parameters.join(", ")})"
            end

            def full_name(definition) = "::BareRuby::aot::#{@names.fetch(definition)}"

            # Calls that pass different parameters call different copies of a method, so a parameter that no
            # argument of the program passes is a local variable that always takes its default value.
            def bound_variables(method)
              return [method.body_scope.self_variable, *parameters(method).map(&:variable)] if native?(method)

              passed = parameters(method).map(&:variable).select { @passed_variables.key?(it) }
              [method.body_scope.self_variable, *variables(method.region_parameters), *passed, *block_variable(method)]
            end

            def parameter_variables(method) = bound_variables(method).reject { valueless?(it.type) }

            def block_parameter_types(literal, binding)
              values = binding.array_type ? [cpp_type(binding.array_type)] : []
              variables = [*variables(literal.region_parameters), *block_parameters(binding)]
              [*environment_pointer(literal), *variables.map { @layout.parameter_type(it) }, *values]
            end

            def block_name(literal, binding) = @block_names.fetch(literal).fetch(binding.variant)

            # InferTypes finds the callees in the code that the program never reaches too, but the program never makes
            # a Proc of a literal that TraceReachableCode did not visit.
            def reached_literals(node) = node.callees.select { @literals.key?(it) }

            # The place where the value of a jump to the target waits. No value arrives at some targets.
            def jump_value(target)
              type = jump_type(target)
              [:assign, @jump_values.fetch(type), type] if type
            end

            def empty_value(type) = @empty_values.fetch(type)

            def literal_number(literal) = @literals.fetch(literal)

            def failure?(definition) = @failures.include?(definition)

            def used_region?(region) = @used_regions.key?(region)

            def moved_string?(region) = @moved_strings.key?(region)

            def passed_variable?(variable) = @passed_variables.key?(variable)

            private

            def struct_type(type) = @layout.struct_type(type)

            def instance?(type) = @layout.instance?(type)

            def collect_nodes
              @literals = numbered_literals
              @failures = called_failures
              @used_regions = identities(used_regions)
              @moved_strings = identities(moved_strings)
              @passed_variables = identities(passed_variables(@root))
            end

            # A program that raises nothing calls none of them, but g++ would keep their code and its memory.
            def called_failures = @raising_code.raises?(@root) ? raising_failures : []

            def raising_failures = chain(@root.failures).reject { it.body_scope.body.before.failure_class }

            def collect_descendants
              @nodes = descendants(@root.programs)
              @failure_nodes = descendants(@root.failures)
              @nodes_by_class = @nodes.group_by(&:class)
              @nodes_by_class.default = [].freeze
            end

            def moved_strings
              owners = @nodes.select { it.sub_code_blocks[:moved_regions] }
              owners.flat_map { @object_moves.moves(it) }.map(&:region).select { it.type == :String }
            end

            def identities(nodes) = nodes.to_h { [it, true] }.compare_by_identity

            # The number 0 is the one of nil.
            def numbered_literals = literals_of_procs(@nodes).each.with_index(1).to_h.compare_by_identity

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

            def main_lines
              main_object = "::BareRuby::aot::Object main_object{};" unless @layout.stored_main_object?
              lines = [*main_object, *main_region_lines, *program_block_lines]
              ["int main() {", *CppLines.nested(lines), "}"]
            end

            # The objects in these regions last until the program ends.
            def main_region_lines
              regions = variables(@root.programs).reject { @object_moves.room?(it) }
              regions.map do |region|
                @region_names[region] = @name_counter.numbered(@layout.variable_name(region))
                "#{@layout.region_type(region)} #{@region_names.fetch(region)}{};"
              end
            end

            # C++ may stop the program without leaving the functions an exception goes through, so main takes every
            # exception that the program does not.
            def program_block_lines
              lines = evaluated_programs.flat_map { program_lines(it) }
              return lines unless raises?

              ["try {", *CppLines.nested(lines), "} catch (...) {", *CppLines.nested(["std::terminate();"]), "}"]
            end

            # No program runs after one that does not complete.
            def evaluated_programs
              chain(@root.programs).slice_after { it.completes == false }.first.to_a
            end

            # A failure that never runs may still leave a catch clause in the code.
            def raises?
              raising_failures.any? || @nodes.any? { raising?(it) }
            end

            # A C++ function raises the exceptions that its native_def names.
            def raising?(node)
              case node
              in AST::RaiseExceptionNode | AST::RescueNode then !node.completes.nil?
              in AST::MethodDefinitionNode then node.called && chain(node.raises).any?
              else false
              end
            end

            def passed_variables(node)
              passed = case node
                       in AST::ArgumentNode then [node.parameter].compact
                       in AST::CallNode then [*nil_path(node)&.last]
                       else []
                       end
              children = node.sub_code_blocks.each_value.flat_map { chain(it) }
              [*passed, *children.flat_map { passed_variables(it) }]
            end

            def function_definitions
              @nodes.select { function?(it) && it.called }
            end

            def function?(node)
              node.is_a?(AST::MethodDefinitionNode) && FUNCTION_KINDS.include?(node.kind) &&
                !node.body_scope.self_variable.type.nil?
            end

            def function_name(name)
              OPERATORS.fetch(name) { name.to_s.sub(/\?\z/, "_p").sub(/!\z/, "_bang").sub(/=\z/, "_set") }
            end

            def namespace_lines
              failures = named_failures
              functions = named_functions
              blocks = named_block_functions
              @layout.add_storages
              lines = [*@layout.struct_lines, *@layout.storage_lines, *jump_value_lines_of_program, *visit_lines]
              lines.concat(callable_lines(failures, functions, blocks))
              @layout.qualify_storages
              ["namespace BareRuby::aot {", *lines, "}", *holder_lines, *block_visit_lines]
            end

            # A jump waits for its target here, and only one jump waits at a time.
            def jump_value_lines_of_program
              return [] unless jumps?

              @empty_values = {}
              named_jump_values.flat_map do |type, name|
                [@layout.declaration(name.delete_prefix("::BareRuby::aot::"), type), *empty_line(type)]
              end
            end

            def named_jump_values
              types = @leaving_code.all_targets.filter_map { jump_type(it) }.uniq
              @jump_values = types.to_h { [it, "::BareRuby::aot::#{@name_counter.numbered("jump_value")}"] }
            end

            def jump_type(target)
              return unless @jump_paths.takes_value?(target)

              type = @leaving_code.breaks?(target) ? expression_type(target.parent) : value_type(target)
              type unless valueless?(type)
            end

            def value_type(target)
              target.return_variable.type unless target.is_a?(AST::ProgramNode)
            end

            def empty_line(type)
              return unless @layout.visited?(type)

              @empty_values[type] = @name_counter.numbered("empty_value")
              @layout.declaration(@empty_values.fetch(type), type)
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
              lines = ["switch (block.literal) {", *CppLines.nested(cases), "}"]
              ["namespace BareRuby::moving {", "void visit(Proc& block) {", *CppLines.nested(lines), "}", "}"]
            end

            def block_visit_cases(environment)
              numbers = @literals.select { |literal, _number| literal.environment.equal?(environment) }.values
              return [] if numbers.empty?

              type = struct_type(environment_type(environment))
              [*numbers.map { "case #{it}:" }, *CppLines.nested(["return visit_environment<#{type}>(block);"])]
            end

            # A move follows the references in every object that it reaches.
            def visit_lines
              functions = @layout.visited_structs.flat_map { |name, members| visit_function(name, members, "object.") }
              copies = @object_moves.movable_environments.flat_map { ended_copy_lines(it) }
              [*functions, *copies, *(stored_visit_lines if @object_moves.stored?), *raised_visit_lines]
            end

            # An environment moves when the place that its jumps go to ends. A return copies it before the C++ object
            # that tells the end of the place does its work.
            def ended_copy_lines(environment)
              return [] unless jumps?

              variables = environment.variables.select { @leaving_code.ending?(it) }
              return [] if variables.empty?

              name = @layout.struct_identifier(environment_type(environment))
              lines = ["auto* copy = static_cast<#{name}*>(std::memcpy(place, &object, sizeof(object)));",
                       *variables.map { "copy->#{@layout.member_name(it)} = false;" }, "return copy;"]
              ["void* copy_object(const #{name}& object, void* place) {", *CppLines.nested(lines), "}"]
            end

            # A C++ catch clause for every class does not tell the class, so this function raises the exception again.
            def raised_visit_lines
              classes = raised_classes.select { @layout.struct?(it) && @layout.visited?(it) }
              return [] if classes.empty?

              @raised_visit = @name_counter.numbered("visit_raised")
              clauses = classes.sort_by { -@native_headers.exposed_ancestors(it).size }.flat_map do |type|
                ["} catch (#{struct_type(type)}* exception) {",
                 *CppLines.nested(["::BareRuby::moving::visit_exception(exception);"])]
              end
              lines = ["try {", *CppLines.nested(["throw;"]), *clauses, "} catch (...) {}"]
              ["void #{@raised_visit}() {", *CppLines.nested(lines), "}"]
            end

            def raised_classes
              nodes = [*@nodes, *@failure_nodes]
              kinds = [AST::RaiseExceptionNode, AST::RescueNode]
              nodes.select { any_kind?(it, kinds) }.filter_map(&:exception_class).uniq
            end

            # One object stands for every variable that lasts until the program ends.
            def stored_visit_lines
              @stored_root = @name_counter.numbered("storages")
              struct = "Storages_#{@stored_root[/\d+\z/]}"
              definition = "struct #{struct} : ::BareRuby::moving::Movable {} #{@stored_root}{};"
              main_object = "Object main_object{};" if @layout.stored_main_object?
              [*main_object, definition, *visit_function(struct, @layout.visited_storages, "")]
            end

            def visit_function(struct, members, prefix)
              parameter = "#{struct}&#{" object" unless prefix.empty? || members.empty?}"
              visits = members.map { "::BareRuby::moving::visit(#{prefix}#{it});" }
              ["void visit_references(#{parameter}) {", *CppLines.nested(visits), "}"]
            end

            def callable_lines(failures, functions, blocks)
              declarations = [*failures.map { failure_declaration(it) }, *functions.map { function_declaration(it) },
                              *blocks.map { block_function_declaration(*it) }]
              [*declarations, *failures.flat_map { |failure| written_lines { it.failure_lines(failure) } },
               *functions.flat_map { |method| written_lines { it.function_lines(method) } },
               *blocks.flat_map { |block| written_lines { it.block_function_lines(*block) } }]
            end

            # Each function has a writer of its own, so what one function names is not known to the ones after it.
            def written_lines
              writer = FunctionWriter.new(self, @layout, @name_counter, @helpers)
              lines = yield writer
              @terminates ||= writer.terminates?
              lines
            end

            def named_failures
              @failures.each { @names[it] = @name_counter.numbered("fail_#{it.name[/[^:]+\z/]}") }
            end

            def failure_declaration(failure)
              "#{function_header(failure, variables(failure.region_parameters).map { @layout.parameter_type(it) })};"
            end

            def named_functions
              function_definitions.each { @names[it] = @name_counter.numbered(function_name(it.name)) }
            end

            # Each call passes a block its own number of arguments, so the calls of one block may reach several
            # C++ functions, one for each set of the parameters that take a value.
            def named_block_functions
              @block_names = {}.compare_by_identity
              block_functions.each do |literal, binding|
                (@block_names[literal] ||= {})[binding.variant] = @name_counter.numbered("block")
              end
            end

            def block_functions
              bindings = reached_block_calls.flat_map do |node|
                called_literals(node).map { [it, BlockBinding.new(node, it)] }
              end
              bindings.uniq { |literal, binding| [literal, binding.variant] }
            end

            def reached_block_calls = @nodes.select(&:block_call?).reject { it.completes.nil? }

            def called_literals(node)
              names = chain(node.arguments).map(&:name)
              reached_literals(node).select { ArgumentMismatch.mismatch(it, names).nil? }
            end

            def descendants(terminal)
              chain(terminal).flat_map { [it, *it.sub_code_blocks.values.flat_map { |block| descendants(block) }] }
            end

            def function_declaration(method)
              "#{function_header(method, parameter_variables(method).map { @layout.parameter_type(it) })};"
            end

            def block_function_declaration(literal, binding)
              "#{function_header(literal, block_parameter_types(literal, binding), block_name(literal, binding))};"
            end

            def used_regions
              reached = @nodes.reject { it.completes.nil? }
              reached.flat_map do |node|
                created = node.region if any_kind?(node, CREATIONS)
                failures = failures_of(node).select { @failures.include?(it.callee) }
                [created, *[node, *failures].flat_map { passed_regions(it) }].compact
              end
            end

            def passed_regions(node)
              terminal = node.sub_code_blocks[:region_arguments]
              terminal ? chain(terminal).map(&:region) : []
            end
          end
        end
      end
    end
  end
end
