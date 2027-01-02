# frozen_string_literal: true

require_relative "../../argument_mismatch"
require_relative "../../block_binding"
require_relative "cpp_lines"
require_relative "cpp_types"
require_relative "element_binding"
require_relative "ensure_paths"
require_relative "node_queries"
require_relative "program_layout"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # Writes one function of main.cpp, or the block of main for one program.
          class FunctionWriter # rubocop:disable Metrics/ClassLength -- every method reads and writes the state of one function
            include CppTypes
            include NodeQueries

            LOOPS = [AST::WhileNode, AST::UntilNode].freeze
            COMPOUNDS = [
              *LOOPS, *ProgramLayout::CLASS_DEFINITIONS, AST::IfNode, AST::CaseNode, AST::AndNode, AST::OrNode,
              AST::StatementsNode, AST::AndWriteNode, AST::OrWriteNode, AST::BeginNode, AST::ProgramNode
            ].freeze
            STEPS = [
              *LOOPS, *ProgramLayout::CLASS_DEFINITIONS, AST::ReturnNode, AST::BreakNode, AST::NextNode,
              AST::NewInstanceNode, AST::BeginNode, AST::InterpolatedStringNode
            ].freeze
            CALLS = ProgramLayout::CALLS
            IMMEDIATE_LITERALS = [
              AST::IntegerNode, AST::FloatNode, AST::SymbolNode, AST::TrueNode, AST::FalseNode, AST::NilNode
            ].freeze
            CONSTANT_NODES = [*IMMEDIATE_LITERALS, AST::StringNode, AST::CaseSubjectNode].freeze
            OPERATIONS = [*CALLS, *ARRAY_AND_RANGE_LITERALS, AST::PrimitiveCallNode].freeze
            # The expressions that do nothing but run the ones inside them.
            BRANCHES = [AST::IfNode, AST::AndNode, AST::OrNode, AST::StatementsNode].freeze
            OWNED_READS = [AST::ConstantReadNode, AST::ClassVariableReadNode].freeze
            # The chains with these names are written as statements of their own, so each one gives back the regions
            # that it takes. Any other chain is a part of a statement, which takes the regions for it.
            STATEMENT_CHAINS = %i[statements subsequent else_clause body right rescue_clauses ensure_clause].freeze
            # The run that the jump on its way goes to.
            WAITING_RUN = "::BareRuby::jump.running"
            # Stops the program in the place of code that it never runs.
            TRAP = "__builtin_trap()"
            Logical = Data.define(:and_node, :prefix, :left, :type, :right, :code, :pure)
            Storage = ProgramLayout::Storage

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one line makes each state that the writer reads
            def initialize(program_writer, layout, name_counter, helpers)
              @program_writer = program_writer
              @layout = layout
              @name_counter = name_counter
              @native_headers, @object_moves, @raising_code, @variable_writes, @leaving_code, @jump_paths = helpers
              @running_names = {}.compare_by_identity
              @clause_runs = {}.compare_by_identity
              @passing_jumps = {}.compare_by_identity
              @program = nil
              @names = program_writer.region_names.dup
              @region_pointers = {}.compare_by_identity
              @destinations = {}.compare_by_identity
              @labels = program_writer.labels
              @choices = {}.compare_by_identity
              @subjects = {}.compare_by_identity
              @method = nil
              @function = nil
              @rooms = []
              @contents = {}.compare_by_identity
              @declared = {}.compare_by_identity
              @hoisted = {}.compare_by_identity
              @guarded = {}.compare_by_identity
              @tops = {}.compare_by_identity
              @frame_regions = nil
              @temporaries = []
              @loops = []
              @areas = []
              @ensures = []
              @retries = program_writer.retries
              @terminates = false
              @acting_methods = {}.compare_by_identity
            end

            # Tells whether the code calls std::terminate.
            def terminates? = @terminates

            # Every operation that fails with one class calls one function, which creates the exception.
            def failure_lines(failure)
              regions = name_variables(variables(failure.region_parameters))
              parameters = regions.map { "#{@layout.parameter_type(it)} #{@names[it]}" }
              @method = failure
              lines = framed_lines(failure, []) { failure_body_lines(failure.body_scope.body) }
              ["#{@program_writer.function_header(failure, parameters)} {", *CppLines.nested(lines), "}"]
            end

            def block_function_lines(literal, binding)
              @method = literal
              names = block_parameter_names(literal, binding)
              parameters = @program_writer.block_parameter_types(literal, binding).zip(names).map { it.join(" ") }
              lines = CppLines.nested(block_body_lines(literal, binding, names.last))
              name = @program_writer.block_name(literal, binding)
              ["#{@program_writer.function_header(literal, parameters, name)} {", *lines, "}"]
            end

            def function_lines(method)
              @method = method
              variables = name_variables(@program_writer.parameter_variables(method))
              parameters = variables.map { "#{@layout.parameter_type(it)} #{@names[it]}" }
              declarations = passed_block_lines(method)
              lines = framed_lines(method, local_variables(method)) { method_lines(method, it) }
              header = @program_writer.function_header(method, parameters)
              ["#{header} {", *CppLines.nested([*declarations, *lines]), "}"]
            end

            def program_lines(program)
              @program = program
              scope = program.scope.after
              lines = roomed_lines(program) do
                scope_lines(variables(scope.variables)) { body_lines(scope.body, nil) }
              end
              ["{", *CppLines.nested(lines), "}", *label_lines(program)]
            end

            private

            def struct_type(type) = @layout.struct_type(type)

            def instance?(type) = @layout.instance?(type)

            def environments(terminal) = terminal.grep(AST::EnvironmentNode)

            # Nothing runs after a node that does not complete, so it is the last one written.
            def evaluated(terminal)
              nodes = chain(terminal)
              nodes.take((nodes.index { it.completes == false } || nodes.size) + 1)
            end

            def reached(nodes) = nodes.reject { it.completes.nil? }

            def skipped?(terminal) = terminal.reachable == false

            def completes?(terminal) = chain(terminal).none? { it.completes == false }

            # The evaluation of a value that nothing uses is written only for its side effects.
            def effects(terminal) = evaluated(terminal).reject { pure?(it) }

            def effect_lines(terminal) = effects(terminal).flat_map { statement_lines(it, nil) }

            # Only one side of a branch runs when the condition always turns out the same, and a call in
            # the other side may have no callee, so the side that runs is written without a C++ if.
            def one_sided?(node) = [node.statements, node.subsequent].any? { skipped?(it) }

            def running_side(node) = skipped?(node.statements) ? node.subsequent : node.statements

            def failure_body_lines(body)
              regions = name_regions(body.select { exception_kind?(it) && it.type })
              lines = run_lines(@method, [body]) { creation_lines(body.before, {}) }
              [*region_lines(body), *regions.map { allocation(it) }, *lines]
            end

            def failure_code(class_name, node)
              call = node.failures.find { it.callee.name == class_name && @program_writer.failure?(it.callee) }
              return "#{@program_writer.full_name(call.callee)}(#{failure_arguments(call).join(", ")})" if call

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

            def check_line(fails, class_name, node)
              "if (#{fails}) #{failure_code(class_name, node)};"
            end

            def accepts?(literal, node) = ArgumentMismatch.mismatch(literal, chain(node.arguments).map(&:name)).nil?

            def block_parameter_names(literal, binding)
              environment = name_environments(literal) if literal.environment
              variables = name_variables([*variables(literal.region_parameters), *block_parameters(binding)])
              [*environment, *@names.values_at(*variables), *(@name_counter.numbered("values") if binding.array_type)]
            end

            # A block reaches the variables outside of it through its environment and the ones around that.
            def name_environments(literal)
              name = pointer = @name_counter.numbered("environment")
              environment = literal.environment
              while environment
                keys = @layout.environment_keys(environment)
                name_environment(environment, pointer, "#{pointer}->", keys)
                keys.select { @layout.region?(it) }.each { @region_pointers[it] = true }
                environment = environment.outer
                pointer = "#{pointer}->outer"
              end
              name
            end

            def name_environment(environment, pointer, access, variables)
              @names[environment] = pointer
              variables.each { @names[it] = "#{access}#{@layout.member_name(it)}" if @layout.member?(it) }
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

            # A yield calls the block that the call passed, even after the method assigns its block variable.
            def passed_block_lines(method)
              taken_blocks(method).select { @layout.assigned_block(it) }.flat_map do |variable|
                name = @names[@layout.assigned_block(variable)] = @names[variable]
                next [] if captured?(variable)

                @names[variable] = @name_counter.numbered(@layout.variable_name(variable))
                "::BareRuby::Proc #{@names[variable]}{#{name}};"
              end
            end

            # Memory from alloca lasts until the function returns, so the rooms that keep it are declared where no loop
            # declares them again.
            def roomed_lines(function)
              @function = function
              lines = yield
              [*@rooms.map { "::BareRuby::moving::Room #{it}{};" }, *lines]
            end

            def framed_lines(definition, variables)
              @frame_regions = []
              roomed_lines(definition) do
                scope_lines(variables) do
                  lines = yield return_destination(definition)
                  [*owner_top_lines(definition), *frame_lines(definition), *lines]
                end
              end
            end

            # The objects of the function end with it, so the list of the objects that keep a moved one leaves them out.
            def frame_lines(definition)
              return [] unless framed?(definition)

              parts = [*@frame_regions.map { @names.fetch(it) }, *object_rooms].map { "&#{it}" }
              parts << "::BareRuby::exception_top" if @object_moves.raises_holder?(definition)
              ["::BareRuby::moving::Frame #{@name_counter.numbered("frame")}{#{parts.join(", ")}};"]
            end

            def framed?(definition)
              return false unless @object_moves.lists_holder?(definition)
              return true if @frame_regions.any? || object_rooms.any?

              @object_moves.moves(definition).any?
            end

            # The bytes of strings keep no object.
            def object_rooms = @rooms & @names.values

            def local_variables(method)
              bound = @program_writer.bound_variables(method)
              variables(method.body_scope.variables) - [*bound, method.return_variable]
            end

            def method_lines(method, destination)
              # Ruby sets the keywords whose default values are literals before it evaluates any default value.
              literals = chain(method.keyword_parameters).select do |parameter|
                chain(parameter.value) in [node] and IMMEDIATE_LITERALS.include?(node.class)
              end
              omitted = (literals | parameters(method)).reject { @program_writer.passed_variable?(it.variable) }
              callable_body_lines(method.body_scope.body, omitted, destination)
            end

            # The block gives the lines that set the parameters before the default values run.
            def callable_body_lines(body, omitted, destination, &)
              return omitted_lines(omitted, body, &) unless omitted.all? { completes?(it.value) }

              area_lines(body, destination, completes?(body)) do |held|
                run_lines(@method, [body]) { body_statement_lines(body, held) { parameter_lines(omitted, &) } }
              end
            end

            def parameter_lines(omitted)
              lines = block_given? ? yield : []
              [*lines, *omitted.flat_map { default_lines(it) }]
            end

            # A default value that does not complete keeps the body and the values after it from running.
            def omitted_lines(omitted, body, &)
              stop = omitted.index { !completes?(it.value) }
              area_lines(body, nil, false) do
                run_lines(@method, [body]) { [*opening_lines(body), *parameter_lines(omitted.take(stop + 1), &)] }
              end
            end

            def default_lines(parameter)
              body_lines(parameter.value, write_destination(variable_storage(parameter.variable)))
            end

            def element_lines(literal, type, array)
              parameters = chain(literal.positional_parameters)
              binding = ElementBinding.new(parameters, array, nilable?(type)) { @name_counter.numbered(it) }
              @temporaries.last.concat(binding.counts.keys.map { "int32_t #{it}{};" })
              [*binding.counts.map { |name, code| "#{name} = #{code};" },
               *parameters.flat_map { element_line(it, binding, element_type(type)) }]
            end

            def element_line(parameter, binding, type)
              storage = variable_storage(parameter.variable)
              write = assignment(storage, binding.element(parameter), type) unless type == :never
              lines = ["if (#{binding.condition(parameter)}) {", *CppLines.nested(code_lines(write))]
              lines.concat(else_default_lines(parameter, binding)) unless parameter.value.after.terminal?
              [*lines, "}"]
            end

            def else_default_lines(parameter, binding)
              condition = binding.default_condition(parameter)
              [condition ? "} else if (#{condition}) {" : "} else {", *CppLines.nested(default_lines(parameter))]
            end

            def write_destination(storage) = ([:assign, storage.name, storage.type] unless valueless?(storage.type))

            def variable_storage(variable) = Storage.new(@names[variable], variable.type, nil)

            # The body of a class is written inside the scope around it, which goes on using its own
            # temporaries after the body. The block gives the lines of the body.
            def scope_lines(variables)
              @temporaries.push([])
              declarations = declaration_lines(variables)
              statements = yield
              [*declarations, *@temporaries.last, *statements]
            ensure
              @temporaries.pop
            end

            def class_lines(node, destination)
              scope = node.body.after
              lines = scope_lines(variables(scope.variables)) { body_lines(scope.body, destination) }
              lines.empty? ? [] : ["{", *CppLines.nested(lines), "}"]
            end

            # Branches take the destination of their value instead of becoming a conditional expression,
            # since a C++ conditional expression cannot hold a jump or a loop.
            def body_lines(terminal, destination)
              area_lines(terminal, destination, completes?(terminal)) do |held|
                owner = retried_owner(terminal)
                next body_statement_lines(terminal, held) unless owner

                begin_run_lines(owner, terminal, held)
              end
            end

            # The begin that may run the chain again, when it moves objects at the end of a run.
            def retried_owner(terminal)
              owner = terminal.parent
              owner = owner.parent if rescue_clause?(owner) && terminal.sub_code_block_name == :statements
              return unless owner.is_a?(AST::BeginNode) && @object_moves.repeats?(owner)

              owner if %i[statements else_clause].include?(terminal.sub_code_block_name)
            end

            def begin_run_lines(owner, terminal, held)
              regions = run_regions(owner, terminal)
              inside_loop(owner, regions, terminal) do
                run_lines(owner, [terminal]) do
                  lines = body_statement_lines(terminal, held)
                  ended = completes?(terminal) && !return_destination?(held)
                  ended ? [*lines, *packing_lines(owner, regions, terminal, held)] : lines
                end
              end
            end

            # The regions in the other parts of a begin have no object while one part runs.
            def run_regions(owner, chain)
              return moved_regions(owner) unless chain

              moved_regions(owner).reject { it.inside?(owner) && !inside_chain?(it, chain) }
            end

            # The regions of a chain are taken when the chain starts and given back on every way out of it other than an
            # exception, which still needs them. A chain that also puts a part of an outer object there keeps them.
            def area_lines(terminal, destination, completed)
              regions = exception_regions(terminal)
              return leaving_lines(nil, destination, completed) { yield it } if regions.empty?

              regions = name_regions(regions.select(&:type))
              area = terminal unless terminal.keeps_exception_region || packs_exceptions?(terminal)
              lines = within_area(area) { leaving_lines(area, destination, completed) { yield it } }
              [*top_lines(terminal), *regions.map { allocation(it) }, *lines]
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

            def top_lines(area)
              @names.key?(area) ? ["const std::size_t #{@names.fetch(area)} = ::BareRuby::exception_top;"] : []
            end

            def allocation(region)
              type = @layout.region_type(region)
              "#{type}* #{@names.fetch(region)} = ::BareRuby::allocate_exception<#{type}>();"
            end

            # The value may read an object in the regions that are given back, so a value to return is held before that.
            def leaving_lines(area, destination, completed, &)
              returns = return_destination?(destination)
              return yield(destination) unless completed && (area || (returns && moving_method?))
              return returning_lines(area, destination.last, &) if returns

              [*yield(destination), top_line(area)]
            end

            def returning_lines(area, type)
              held = [:assign, temporary([], type, "value"), type] unless valueless?(type)
              [*yield(held), *returned_move_lines(held), *(top_line(area) if area), "return#{" #{held[1]}" if held};"]
            end

            def moving_method? = !@method.nil? && @object_moves.moves(@method).any?

            def returned_move_lines(held, raised = nil)
              return [] unless moving_method?

              places = @loops.flat_map { |node, regions, chain| left_places(node, regions, chain) }
              places.concat(left_places(@method, moved_regions(@method), nil))
              roots = [*moved_roots(@method, held), *place_codes(passed_strings), *raised]
              ["#{leaving_code(places.uniq, roots)};"]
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

            def exception_kind?(region) = region.is_a?(AST::ExceptionRegionNode)

            def owner_top(owner) = @tops[owner] ||= @name_counter.numbered("top")

            def owner_top_lines(owner)
              @tops.key?(owner) ? ["const std::size_t #{@tops[owner]} = ::BareRuby::exception_top;"] : []
            end

            def moves_whole?(owner, region)
              owner.equal?(@method) ? region.sub_code_block_name != :region_parameters : region.inside?(owner)
            end

            def place_codes(regions) = regions.map { region_code(it) }

            # The caller gave the place of these strings, so only their bytes leave the method.
            def passed_strings = moved_regions(@method).reject { moves_whole?(@method, it) }

            def string_rooms(owner, chain)
              makers = @object_moves.string_makers(owner).select { written_maker?(it) }
              makers.select! { inside_chain?(it, chain) } if chain
              makers.filter_map { string_room(it) }
            end

            # TraceReachableCode visits the node that fails, but not its failures or the raise that defines a failure.
            def written_maker?(node)
              return false if node.is_a?(AST::FailureNode) && !@program_writer.failure?(node.callee)
              return true if @program_writer.failure?(@method)

              !(node.is_a?(AST::FailureNode) ? node.parent : node).completes.nil?
            end

            def inside_chain?(node, terminal)
              return false if node.parent.nil?

              chain = node.parent.sub_code_blocks[node.sub_code_block_name]
              chain.equal?(terminal) || inside_chain?(node.parent, terminal)
            end

            # The room for the bytes that a node makes or receives.
            def string_room(node)
              if node.is_a?(AST::InterpolatedStringNode)
                return exception_kind?(node.region) ? nil : content_room(node)
              end

              receives_in_room?(node) ? region_code(node.received_region) : content_room(node)
            end

            def receives_in_room?(node) = !node.received_region.nil? && !exception_kind?(node.received_region)

            def content_room(node) = @contents[node] ||= new_room("contents")

            def new_room(prefix) = @name_counter.numbered(prefix).tap { @rooms << it }

            def root_codes(moves)
              moves.flat_map(&:destinations).uniq(&:object_id).flat_map { destination_codes(it) }
            end

            def destination_codes(destination)
              return ["&::BareRuby::aot::#{@program_writer.stored_root}"] if destination.is_a?(AST::RootNode)

              @layout.visited?(destination.type) ? [@names.fetch(destination)] : []
            end

            # An exception that leaves the lines of the block first moves the objects that the owner still keeps. The
            # clause for it reads the regions of the terminals too, so C++ declares them before the lines.
            def run_lines(owner, terminals)
              return yield unless owner && escapes?(owner)

              regions = terminals.flat_map { region_lines(it) }
              terminals.flat_map { variables(it) }.each { @declared[it] = true }
              lines = yield
              leaving = escape_lines(owner, terminals)
              [*regions, *(leaving.empty? ? lines : caught_lines(lines, leaving))]
            end

            def escapes?(owner)
              @object_moves.moves(owner).any? && (@program_writer.failure?(owner) || @raising_code.raises?(owner))
            end

            def escape_lines(owner, terminals)
              return returned_move_lines(nil, raised_root) if owner.equal?(@method)

              chain = terminals.first if owner.is_a?(AST::BeginNode)
              regions = run_regions(owner, chain)
              return [] unless packs?(owner, regions, chain)

              # The exception still needs its area, so this does not give the area back as packing_lines does.
              packed_lines(owner, regions, chain, [*moved_roots(owner, nil), *raised_root])
            end

            def raised_root
              name = @program_writer.raised_visit
              "::BareRuby::moving::Raised{::BareRuby::aot::#{name}}" if name
            end

            # The lines for the exception run before it goes on to the caller.
            def caught_lines(lines, leaving)
              ["try {", *CppLines.nested(lines), "} catch (...) {", *CppLines.nested([*leaving, "throw;"]), "}"]
            end

            def moved_roots(owner, held) = [*held_root(held), *root_codes(@object_moves.moves(owner))]

            # The call may end with a jump, whose value waits outside of the functions. Without a jump on its way, the
            # variable still has the value of an earlier jump, whose object may be gone.
            def waiting_roots(node)
              values = @leaving_code.targets(node).group_by { passing_value(node, it) }
              visited = values.select { |value, _targets| value && @layout.visited?(value.last) }
              visited.map do |(_, name, type), targets|
                "(#{jump_test(targets)} ? #{name} : ::BareRuby::aot::#{@program_writer.empty_value(type)})"
              end
            end

            def passing_value(call, target) = (@program_writer.jump_value(target) if @jump_paths.passes?(call, target))

            def held_root(held) = (held[1] if held && @layout.visited?(held.last))

            def leaving_code(places, roots)
              "::BareRuby::moving::leave(#{["{#{places.join(", ")}}", *roots].join(", ")})"
            end

            def receiving_lines(node, roots)
              name = receives_in_room?(node) ? region_code(node.received_region) : content_room(node)
              places = receiving_places(node)
              size = "::BareRuby::moving::received_size(#{places.join(", ")})" if places.any?
              ["if (#{name}.small(#{size})) #{name}.start = __builtin_alloca(#{name}.grow());",
               "#{"if (::BareRuby::moving::current.first != nullptr) " if @object_moves.maybe_empty?(node)}" \
               "::BareRuby::moving::receive#{"_all" if size}(#{[name, *places, *roots].join(", ")});"]
            end

            # Only a function that puts a string in the area of the exceptions tells its strings there from those of its
            # caller, so no other function keeps the top. The area is empty when the program starts.
            def receiving_places(node)
              return [] unless @object_moves.raised_string?(@function)

              [@function.equal?(@program) ? "0" : owner_top(@function), exception_kind?(node.received_region)]
            end

            # The callee moves its objects also when an exception leaves it.
            def received_lines(node, call, roots)
              receiving = receiving_lines(node, [*roots, *waiting_roots(node)])
              return [*call, *receiving] unless @raising_code.calls_raising?(node)

              [*caught_lines(call, receiving_lines(node, [*raised_root])), *receiving]
            end

            def top_line(area) = "::BareRuby::exception_top = #{top_name(area)};"

            def top_name(area) = @names[area] ||= @name_counter.numbered("top")

            def name_regions(regions) = regions.each { @names[it] = @name_counter.numbered("region") }

            def exception_regions(terminal)
              return [] if skipped?(terminal)

              regions = terminal.select { exception_region?(it) && !@names.key?(it) }
              parts = chain(terminal).grep_v(AST::MethodDefinitionNode).flat_map do |node|
                node.sub_code_blocks.except(*STATEMENT_CHAINS).values
              end
              [*regions, *parts.flat_map { exception_regions(it) }]
            end

            # The writer makes an environment with the other parts of its scope, so its region is always in use.
            def exception_region?(node)
              return false unless exception_kind?(node)

              node.type.nil? || @layout.environment?(node.type) || @program_writer.used_region?(node)
            end

            # The block gives the lines of the default values, which may read the environment of the method.
            def body_statement_lines(terminal, destination)
              *statements, last = evaluated(terminal)
              opening = opening_lines(terminal)
              opening.concat(yield) if block_given?
              return [*opening, *value_lines(nil, :nil, destination)] unless last

              destination = nil if last.completes == false
              lines = statements.flat_map { [*statement_lines(it, nil), *receiver_check_lines(it)] }
              return [*opening, *lines, *statement_lines(last, destination)] unless checked_receiver(last)

              # A method with an empty body gives nil after the check of its receiver.
              [*opening, *lines, *statement_lines(last, nil), *receiver_check_lines(last),
               *value_lines(nil, :nil, destination)]
            end

            def opening_lines(terminal)
              [*region_lines(terminal),
               *environments(terminal).flat_map { [*environment_lines(it), *running_lines(it)] }]
            end

            # The chain may run again with the same region, so the variables go back to nil. The variables that have a
            # name already are the ones that hold a value before the environment is made.
            def environment_lines(environment)
              choice, region = environment_region(environment)
              name = region.delete_prefix("&")
              object, access = region == name ? ["*#{name}", "#{name}->"] : [name, "#{name}."]
              values = kept_values(environment).map { |member, value| "#{access}#{member} = #{value}" }
              variables = environment.variables.reject { unchanging?(it) || @layout.region?(it) }
              name_environment(environment, region, access, variables)
              lines = ["#{object} = #{struct_type(environment_type(environment))}{}", *values,
                       *environment_holding_code(environment, region)]
              [*choice, *lines.map { "#{it};" }]
            end

            # The choice reads the variables before the environment takes their values.
            def environment_region(environment)
              return [[], region_code(environment.regions.first)] if @object_moves.candidates(environment).empty?

              choice = choice_line(environment)
              name = @name_counter.numbered("environment")
              @temporaries.last << "#{struct_type(environment_type(environment))}* #{name}{};"
              regions = environment.regions.map { region_code(it) }.join(", ")
              chosen = "::BareRuby::moving::chosen({#{regions}}, #{@choices.fetch(environment)})"
              [[choice, "#{name} = #{chosen};"], name]
            end

            # The place that a jump goes to runs until the scope of this C++ object ends.
            def running_lines(environment)
              return [] unless @leaving_code.any?

              variables = environment.variables.select { @leaving_code.ending?(it) }
              variables.map { "::BareRuby::Running #{@name_counter.numbered("running")}{&#{@names.fetch(it)}};" }
            end

            def kept_values(environment)
              keys = @layout.environment_keys(environment).select { @layout.member?(it) }
              held = keys.select { @layout.region?(it) || @names.key?(it) }
              values = held.map { [@layout.member_name(it), @layout.region?(it) ? region_code(it) : @names.fetch(it)] }
              environment.outer ? [*values, ["outer", @names.fetch(environment.outer)]] : values
            end

            # The self of an expanded method gets its value from a write that comes after its environment.
            def unchanging?(variable) = variable.equal?(variable.enclosing_self_variable)

            def region_lines(terminal)
              regions = variables(terminal).reject { @object_moves.room?(it) || @declared.key?(it) || hoisted?(it) }
              regions.map { region_declaration(it) }
            end

            # An object that is still in the list of a function has to stay in its place until the function returns.
            def hoisted?(region)
              return false unless @frame_regions && @object_moves.holder?(region.type)

              hoist(region) unless @names.key?(region)
              true
            end

            def region_declaration(region)
              name_variables([region])
              @frame_regions << region if @frame_regions && @object_moves.holder?(region.type)
              "#{@layout.region_type(region)} #{@names[region]}{};"
            end

            # The function for a failure moves the objects that its exception stores, so the code that calls it takes
            # them.
            def statement_lines(node, destination)
              return plain_statement_lines(node, destination) unless unguarded?(node)

              @guarded[node] = true
              lines = CppLines.nested(plain_statement_lines(node, destination))
              @guarded.delete(node)
              ["try {", *lines, *failure_clause_lines(node, receiving_failures(node)), "}"]
            end

            def failure_clause_lines(node, failures)
              return any_failure_clause_lines(node, failures) if failures.any? { raises_other_class?(it) }

              failures.flat_map do |failure|
                type = struct_type(exception_class(failure))
                ["} catch (#{type}*) {", *CppLines.nested([*receiving_lines(failure, [*raised_root]), "throw;"])]
              end
            end

            # The class of the exception does not tell which failure moved its objects, so one clause takes them for all
            # of the failures. The area of the exceptions is small, so the clause prefers a room for objects. The other
            # calls of the statement take their objects themselves, and the records of the holders are their links then.
            def any_failure_clause_lines(node, failures)
              failure = failures.find { receives_in_room?(it) } || failures.first
              share_room(string_room(failure), failures)
              lines = receiving_lines(failure, [*raised_root])
              if @object_moves.holders.any? && @raising_code.raises_besides?(node, failures)
                lines = ["if (::BareRuby::moving::current.first != nullptr) {", *CppLines.nested(lines), "}"]
              end
              ["} catch (...) {", *CppLines.nested([*lines, "throw;"])]
            end

            # A room takes stack even when nothing enters it, so the failures share the room that the clause fills.
            def share_room(name, failures)
              failures.each { receives_in_room?(it) ? @names[it.received_region] = name : @contents[it] = name }
            end

            # The initialize of the exception may end with an exception that the clause for its own class does not take.
            def raises_other_class?(failure)
              type = exception_class(failure)
              classes = @raising_code.raised_classes(failure.callee)
              classes.any? { it != type && !@native_headers.exposed_ancestors(it).include?(type) }
            end

            def exception_class(failure) = failure.callee.body_scope.body.before.exception_class

            def unguarded?(node) = receiving_failures(node).any? && !@guarded.key?(node)

            def receiving_failures(node)
              failures_of(node).select { @program_writer.failure?(it.callee) && @object_moves.receives?(it) }
            end

            def plain_statement_lines(node, destination)
              return compound_lines(node, destination) if compound?(node)

              case node
              in AST::WriteNode if destination.nil? then write_lines(node)
              in AST::ReturnNode then return_lines(node)
              in AST::BreakNode | AST::NextNode then jump_lines(node)
              in AST::RetryNode then leave_lines(node, nil)
              in AST::RaiseExceptionNode then raise_lines(node)
              else delivery_lines(node, destination)
              end
            end

            # A return at the top level ends only its file, so a C++ return, which would end the program, does not fit.
            def return_lines(node)
              return departing_lines(node) if @leaving_code.leaves?(node)
              return program_return_lines(node) unless node.target

              destination = jump_destination(node)
              return ensured_jump_lines(node, destination) if crossing(node)

              leaving_lines(@areas.first, destination, completes?(node.value)) { body_lines(node.value, it) }
            end

            def program_return_lines(node)
              return ensured_jump_lines(node, nil) if crossing(node)

              completed = completes?(node.value)
              lines = leaving_lines(@areas.first, nil, completed) { effect_lines(node.value) }
              return lines unless completed

              [*lines, *crossed_loop_lines(nil, nil), "#{leave_code(@program)};"]
            end

            def raise_lines(node)
              values = evaluated_arguments(node)
              return values.flat_map { effect_lines(it) } unless completes?(node.arguments)
              return creating_raise_lines(node) if node.exception_class
              return existing_raise_lines(node) if values.any?

              # The exception that a caller handles has no name here, and throw without an operand raises it again.
              checks = [check_line("::BareRuby::current == nullptr", :RuntimeError, node)] unless handler?(node)
              [*checks, "throw;"]
            end

            def evaluated_arguments(node) = evaluated(node.arguments).map(&:value)

            def handler?(node)
              name = node.sub_code_block_name
              node = node.parent
              return name == :statements if node.is_a?(AST::RescueNode)

              !node.nil? && !node.frame? && handler?(node)
            end

            def creating_raise_lines(node)
              source = chain(node.arguments).first if node.nil_failure_class
              operands = raise_operands(node, source)
              lines, codes, evaluations = lowered_operands(operands, [*tested_message(node, source)])
              lines += evaluations.map { "#{it};" }
              lines << nil_source_line(node, source, codes) if source
              [*lines, *creation_lines(node, codes)]
            end

            # A test and the call of initialize both read a message that may be nil, so a temporary holds it. A message
            # that does something runs before the check of the class.
            def tested_message(node, source)
              message = chain(node.arguments).last.value.before
              return message if source&.parameter || nil_paths?(node)

              message if source && !source.value.before.equal?(message) && acts?(message)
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

            def nil_source_line(node, source, codes)
              value = source.value.before
              test = present_code(codes.fetch(source.parameter || value), expression_type(value))
              check_line("!(#{test})", node.nil_failure_class, node)
            end

            def creation_lines(node, codes)
              region = region_code(node.region)
              lines = ["if (::BareRuby::handled != nullptr) std::terminate();",
                       *("*#{region} = #{struct_type(node.region.type)}{};" if reused_region?(node.region))]
              calls = node.callee ? initialize_lines(node, codes) : []
              [*lines, *calls, "throw #{region};"]
            end

            def initialize_lines(node, codes)
              call = ["#{initialize_code(node, codes)};"]
              call = received_lines(node, call, []) if @object_moves.receives?(node)
              left?(node) ? [*call, *jumped_lines(node, nil)] : call
            end

            # A region outside the exception area may still hold the exception that the same code created before.
            def reused_region?(region) = !region.is_a?(AST::ExceptionRegionNode)

            def existing_raise_lines(node)
              value = chain(node.arguments).first.value
              type = chain_type(value)
              name = temporary([], type, "exception")
              handled = "::BareRuby::handled"
              failure = node.nil_failure_class
              checks = [check_line("#{name} == nullptr", failure, node)] if failure
              [*body_lines(value, [:assign, name, type]), *checks,
               "if (#{handled} != nullptr && #{handled} != #{name}) std::terminate();",
               "throw #{name};"]
            end

            # rubocop:disable-next Metrics/CyclomaticComplexity, Metrics/MethodLength -- one case writes every kind of compound node
            def compound_lines(node, destination)
              case node
              in _ if node.loop? then loop_lines(node, destination)
              in _ if node.class_definition? then class_lines(node, destination)
              in AST::ProgramNode then @program_writer.program_lines(node)
              in AST::StatementsNode then block_lines(node, destination)
              in AST::BeginNode then begin_lines(node, destination)
              in AST::IfNode then if_lines(node, destination)
              in AST::CaseNode then case_lines(node, destination)
              in AST::AndWriteNode | AST::OrWriteNode then logical_write_lines(node, destination)
              in AST::CallNode then branching_call_lines(node, destination)
              else logical_lines(node, destination)
              end
            end

            # A break or a next to an expanded call or block leaves by a goto, since a C++ break or continue
            # would act on the loop around it.
            def block_lines(node, destination)
              @destinations[node] = destination
              lines = ["{", *CppLines.nested(body_lines(node.body, destination)), "}"]
              [*lines, *label_lines(node)]
            end

            def begin_lines(node, destination)
              lines = ensured_lines(node, node.ensure_clause, destination) do |held, paths|
                tried_lines(node, paths, [held, destination])
              end
              retried = ["#{@retries.fetch(node)}:;"] if @retries.key?(node)
              tops = [*owner_top_lines(node), *top_lines(node.rescue_clauses)]
              ["{", *CppLines.nested([*tops, *retried, *lines]), "}"]
            end

            # The value is held while the ensure clause runs, since the clause may read the variable that takes it.
            def ensured_lines(owner, terminal, destination)
              paths = EnsurePaths.new(owner, reached(chain(terminal)))
              normal = paths.normal
              held = normal ? held_destination(destination, normal.statements) : destination
              @ensures.push(paths)
              lines = yield(held, paths)
              @ensures.pop
              lines += normal_lines(paths, held, destination) if normal
              [*lines, *paths.exits.flat_map { exit_lines(it) }, *label_lines(owner)]
            end

            def label_lines(node) = @labels.key?(node) ? ["#{@labels.fetch(node)}:;"] : []

            # Nothing takes the value of a way that ends in the statements of the terminal.
            def held_destination(destination, terminal)
              return if destination.nil? || valueless?(destination.last) || !completes?(terminal)

              [:assign, temporary([], destination.last, "value"), destination.last]
            end

            def normal_lines(paths, held, destination)
              lines = settled_clause_lines(paths.normal)
              lines = ["{", *CppLines.nested(lines), "}"] if lines.any?
              return lines unless completes?(paths.normal.statements)

              lines += held_value_lines(held, destination)
              return lines if paths.exits.empty? || return_destination?(destination)

              [*lines, "#{leave_code(paths.owner)};"]
            end

            def exit_lines((clause, label, jump, held))
              lines = settled_clause_lines(clause)
              lines += leave_lines(jump, held) if completes?(clause.statements)
              ["#{label}: {", *CppLines.nested(lines), "}"]
            end

            # In Ruby, $! is nil in an ensure clause after its rescue clause ends without an exception, so a raise
            # without arguments does not raise the rescued exception, whose handling ends after the ensure clause.
            def settled_clause_lines(clause)
              lines = clause_lines(clause)
              return lines if lines.empty? || !rescue_clause?(clause.parent)

              ["::BareRuby::Rescued #{@name_counter.numbered("rescued")}{};", *lines]
            end

            def clause_lines(clause)
              [*declaration_lines(variables(clause.variables)), *body_lines(clause.statements, nil)]
            end

            # The catch clause runs the ensure clause for the exceptions of one class and raises them again. No
            # exception has a class that the program does not define.
            def raised_lines(clause)
              type = clause.exception_class
              return [] unless type == :current || @layout.struct?(type)

              lines = ending_clause_lines(clause)
              return [] if lines.empty?

              lines << "throw;" if completes?(clause.statements)
              [*catch_lines(clause), *CppLines.nested(lines)]
            end

            # A jump out of the ensure clause ends the exception. A rescue clause is already in the area to give back.
            def ending_clause_lines(clause)
              return clause_lines(clause) if rescue_clause?(clause.parent)

              within_area(handling_area(clause.parent)) { clause_lines(clause) }
            end

            # The exception that a rescue clause raises again is already the one being handled.
            def catch_lines(clause)
              return ["} catch (...) {"] if clause.exception_class == :current

              type = struct_type(clause.exception_class)
              return ["} catch (#{type}*) {"] if rescue_clause?(clause.parent)

              caught = @name_counter.numbered("exception")
              [*moved_catch_lines(clause.exception_class, caught),
               *CppLines.nested(["::BareRuby::Handling #{@name_counter.numbered("handling")}{#{caught}};"])]
            end

            def rescue_clause?(node) = node.is_a?(AST::RescueNode)

            # The else clause is outside of the C++ try, since the rescue clauses do not take its exceptions.
            # rubocop:disable-next Metrics/AbcSize -- the else clause depends on what the lines before it can go past
            def tried_lines(node, paths, (held, destination))
              clauses = chain(node.rescue_clauses).reject { skipped?(it.statements) }
              continued = node.else_clause && completes?(node.statements)
              body = body_lines(node.statements, continued ? nil : held)
              followed = continued || paths.normal || paths.exits.any?
              handlers = clauses.flat_map { rescue_lines(it, destination, followed) }
              handlers += paths.raised(:statements).flat_map { raised_lines(it) }
              lines = protected_lines(body, handlers, paths.exits.any?)
              continued ? [*lines, *part_lines(node.else_clause, paths, held, clauses.any?)] : lines
            end

            # A C++ goto cannot enter the scope of a declaration, so the lines that one may go past have a block.
            def protected_lines(lines, handlers, passed)
              return ["try {", *CppLines.nested(lines), *handlers, "}"] if handlers.any?

              passed ? ["{", *CppLines.nested(lines), "}"] : lines
            end

            def rescue_lines(clause, destination, followed)
              caught = caught_name(clause)
              handling = @name_counter.numbered("handling")
              opening = moved_catch_lines(clause.exception_class, caught)
              lines = ["::BareRuby::Handling #{handling}{#{caught}};", *exception_lines(clause, caught),
                       *handler_lines(clause, destination)]
              leaves = followed && clause.completes != false && !return_destination?(destination)
              lines << "#{leave_code(clause.parent)};" if leaves
              [*opening, *CppLines.nested(lines)]
            end

            # C++ gives the place where the exception was when the program raised it.
            def moved_catch_lines(type, name)
              code = struct_type(type)
              return ["} catch (#{code}* #{name}) {"] unless @object_moves.moved?(type)

              raised = @name_counter.numbered("raised")
              ["} catch (#{code}* #{raised}) {",
               *CppLines.nested(["#{code}* #{name} = ::BareRuby::moved_exception(#{raised});"])]
            end

            def caught_name(clause)
              return @name_counter.numbered("exception") unless own_variable?(clause)

              name_variables([clause.variable])
              @names.fetch(clause.variable)
            end

            def own_variable?(clause) = !clause.variable.nil? && clause.variable.parent.equal?(clause)

            def exception_lines(clause, caught)
              lines = declaration_lines(variables(clause.variables) - [clause.variable])
              return lines if clause.variable.nil? || own_variable?(clause)

              [*lines, "#{@names.fetch(clause.variable)} = #{caught};"]
            end

            def handler_lines(clause, destination)
              area = handling_area(clause.parent)
              within_area(area) do
                leaving_lines(area, destination, clause.completes != false) do |held|
                  ensured_lines(clause, clause.ensure_clauses, held) do |value, paths|
                    part_lines(clause.statements, paths, value, false)
                  end
                end
              end
            end

            # One of the chains whose exceptions run the ensure clause and no rescue clause.
            def part_lines(terminal, paths, destination, passed)
              lines = body_lines(terminal, destination)
              handlers = paths.raised(terminal.sub_code_block_name).flat_map { raised_lines(it) }
              protected_lines(lines, handlers, passed || paths.exits.any?)
            end

            def compound?(node) = any_kind?(node, COMPOUNDS) || branching_call?(node)

            # A loop whose value is used tests its condition inside the body, since the value of a loop that
            # its condition ends is nil and has to be written before the loop is left. A condition that needs
            # statements is also tested there, since those statements run again before every test.
            def loop_lines(node, destination)
              @destinations[node] = destination
              lines = looping_lines(node, destination)
              [*owner_top_lines(node), *lines]
            end

            def looping_lines(node, destination)
              return endless_loop_lines(node) unless completes?(node.predicate)
              return idle_loop_lines(node, destination) if idle_loop?(node)

              tested_loop_lines(node, destination)
            end

            # A condition that does not complete leaves the loop only by a jump in it.
            def endless_loop_lines(node)
              lines = run_lines(node, [node.predicate]) do
                inside_loop(node, tested_regions(node), node.predicate) { body_lines(node.predicate, nil) }
              end
              ["while (true) {", *CppLines.nested(lines), "}"]
            end

            def tested_loop_lines(node, destination)
              condition = nil
              lines = run_lines(node, [node.predicate, node.statements]) do
                condition, *lines = tested_run(node, destination)
                lines
              end
              ["while (#{condition}) {", *CppLines.nested(lines), "}"]
            end

            # The condition of the C++ loop and the lines that it runs.
            def tested_run(node, destination)
              regions = tested_regions(node)
              prelude, stay, leave = inside_loop(node, regions, node.predicate) { loop_conditions(node) }
              body = loop_body_lines(node)
              packing = packing_lines(node, regions, node.predicate, nil)
              return [stay, *body] if [*prelude, *packing, *destination].empty?

              ["true", *prelude, *loop_exit_lines(leave, packing, destination), *body]
            end

            def loop_body_lines(node)
              return [] if skipped?(node.statements)

              regions = moved_regions(node)
              lines = inside_loop(node, regions, nil) { body_lines(node.statements, nil) }
              completes?(node.statements) ? [*lines, *packing_lines(node, regions, nil, nil)] : lines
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
              moved_regions(node).reject { |region| node.statements.any? { it.equal?(region) } }
            end

            # A return of the program has no target and leaves every loop.
            def crossed_loop_lines(target, held)
              crossed = @loops.select { |node, _regions, _chain| target.nil? || node.inside?(target) }
              crossed.reverse.flat_map { |node, regions, chain| packing_lines(node, regions, chain, held) }
            end

            # A retry runs a rescue clause again too, so a jump out of the clause ends a run of its begin. The bytes in
            # a room outlast the C++ catch clause, so they need no move here.
            def rescued_run_lines(owner, held)
              node, regions, chain = @loops.find { |repeated, _regions, _chain| repeated.equal?(owner.parent) }
              return [] unless rescue_clause?(owner) && node
              return [] unless makes_objects?(node, regions) || ends_exception?(node, chain)

              packing_lines(node, regions, chain, held)
            end

            # The next run writes new objects into the regions of the loop, so the objects that are still read move to a
            # room before that.
            def packing_lines(node, regions, chain, held)
              return [] unless packs?(node, regions, chain)

              freeing = "::BareRuby::exception_top = #{owner_top(node)};" if packs_raised?(node)
              leaving, *receiving = packed_lines(node, regions, chain, moved_roots(node, held))
              [leaving, *freeing, *receiving]
            end

            def packs?(node, regions, chain)
              makes_objects?(node, regions) || string_rooms(node, chain).any? || ends_exception?(node, chain)
            end

            def makes_objects?(node, regions) = regions.any? { it.inside?(node) && !it.equal?(node.received_region) }

            # The run that raised the exception left its objects in the area of the exceptions.
            def ends_exception?(node, chain) = !chain.nil? && rescue_clause?(chain.parent) && packs_raised?(node)

            def packed_lines(node, regions, chain, roots)
              ["#{leaving_code(left_places(node, regions, chain), roots)};",
               *receiving_lines(node, roots), *forgetting_lines(node, regions), *emptying_lines(node, regions, roots)]
            end

            # The objects of these variables end with the run. An empty variable adds nothing to the move of a loop
            # around this one. One of the roots may be such a variable that just took the value of a break.
            def emptying_lines(node, regions, roots)
              moves = @object_moves.moves(node).select { |move| regions.any? { it.equal?(move.region) } }
              variables = moves.flat_map(&:stale_variables).uniq(&:object_id)
              names = variables.flat_map { destination_codes(it) } - roots
              names.map { "#{it} = {};" }
            end

            # The next run makes a new object in the same place, which is not in the list and has not moved.
            def forgetting_lines(node, regions)
              left = regions.select { it.inside?(node) && !exception_kind?(it) && reused?(it) }
              left.map { "::BareRuby::moving::forget(#{region_code(it)}#{".array" if array?(it.type)});" }
            end

            # A region that C++ declares in the loop is new in every run, so it keeps nothing of the move before.
            def reused?(region) = @object_moves.holder?(region.type) || @hoisted.key?(region)

            # A break in the condition still needs the C++ loop to leave.
            def idle_loop?(node) = skipped?(node.statements) && !stepwise_in?(node.predicate)

            def idle_loop_lines(node, destination)
              packing = packing_lines(node, tested_regions(node), node.predicate, nil)
              [*effect_lines(node.predicate), *packing, *value_lines(nil, :nil, destination)]
            end

            def loop_conditions(node)
              prelude, code = predicate_parts(node.predicate)
              conditions = [code, "!(#{code})"]
              conditions.reverse! if node.is_a?(AST::UntilNode)
              [prelude, *conditions]
            end

            def loop_exit_lines(condition, packing, destination)
              lines = [*packing, *value_lines(nil, :nil, destination)]
              lines << "break;" unless return_destination?(destination)
              ["if (#{condition}) {", *CppLines.nested(lines), "}"]
            end

            # The jump goes to another function, so the value waits outside of the functions that return on the way.
            def departing_lines(node)
              return effect_lines(node.value) unless completes?(node.value)

              destination = @program_writer.jump_value(@leaving_code.target(node)) if @jump_paths.arrives?(node)
              held = crossing(node) ? held_destination(destination, node.value) : destination
              lines = held ? body_lines(node.value, held) : effect_lines(node.value)
              [*lines, *ended_target_lines(node), *gone_lines(node, held)]
            end

            def gone_lines(jump, held)
              return leave_lines(jump, held) if crossing(jump)

              departure_lines(jump, running_code(jump), held)
            end

            def running_code(jump) = "&#{@names.fetch(jump.running_variable)}"

            def ended_target_lines(node)
              return [] unless @leaving_code.ending?(node.running_variable)

              [check_line("!#{@names.fetch(node.running_variable)}", :LocalJumpError, node)]
            end

            def departure_lines(jump, running, held)
              target = @leaving_code.target(jump)
              lines = held ? [] : emptying_value_lines(jump, @program_writer.jump_value(target))
              [*lines, "::BareRuby::jump = {#{@leaving_code.number(target)}, #{running}};", *passing_lines(held)]
            end

            # A call on the way reads the value for every jump to the target. The object of an earlier one may be gone.
            def emptying_value_lines(jump, value)
              value && @layout.visited?(value.last) && @jump_paths.read?(jump) ? ["#{value[1]} = {};"] : []
            end

            # The function returns without a value of its own, and its caller goes on with the jump.
            def passing_lines(held)
              area = @areas.first
              type = @function.return_variable.type unless @function.equal?(@program)
              [*returned_move_lines(held), *(top_line(area) if area),
               "return#{" {}" unless type.nil? || valueless?(type)};"]
            end

            # The lines after a call that a jump out of a block may end. The targets with the same lines share a branch.
            # rubocop:disable-next Metrics/AbcSize -- one method writes the branches from the first to the last
            def jumped_lines(node, result)
              ways = @leaving_code.targets(node).group_by { left_target_lines(node, it, result) }
              *others, last = ways.keys
              # A call that never returns by itself always ends with a jump.
              always = any_kind?(node, CALLS) && expression_type(node) == :never
              return last if always && others.empty?

              heads = others.map { "if (#{jump_test(ways.fetch(it))}) {" }
              heads << (always ? "{" : "if (::BareRuby::jump.target != 0) {")
              lines = heads.zip(ways.keys).flat_map { |head, way| ["} else #{head}", *CppLines.nested(way)] }
              [heads.first, *lines.drop(1), "}"]
            end

            def jump_test(targets)
              targets.map { "::BareRuby::jump.target == #{@leaving_code.number(it)}" }.join(" || ")
            end

            def left_target_lines(node, target, result)
              breaks = @leaving_code.breaks?(target)
              return broken_lines(target, result) if breaks && @leaving_code.arrives?(node, target)

              jump = passing_jump(node, target)
              _, clause = crossing(jump)
              return arriving_lines(jump, passing_value(node, target), WAITING_RUN) unless clause

              held_jump_lines(jump, clause, passing_value(node, target))
            end

            # The statements of an ensure clause may jump too, so the value and the run of the jump wait in variables.
            def held_jump_lines(jump, clause, value)
              held = held_destination(value, clause.statements)
              lines = held ? value_lines(value[1], value.last, held) : []
              if compared?(jump)
                @running_names[jump] = @clause_runs[clause] ||= pointer_temporary
                lines << "#{@running_names.fetch(jump)} = #{WAITING_RUN};"
              end
              [*lines, "::BareRuby::jump = {};", *leave_lines(jump, held)]
            end

            def passing_jump(node, target)
              jumps = @passing_jumps[node] ||= {}.compare_by_identity
              jumps[target] ||= shared_jump(node, target) || PassingJump.new(node, @leaving_code.kind(target), target)
            end

            # A call in the value of a return leaves with the return when that needs no second copy of the clauses.
            def shared_jump(node, target)
              kind = @leaving_code.kind(target)
              around = node.each_ancestor.find do |ancestor|
                EnsurePaths::JUMPS[ancestor.class] == kind && @leaving_code.target(ancestor).equal?(target)
              end
              return unless around

              jump, shared = [node, around].map { PassingJump.new(it, kind, target) }
              shared if @ensures.all? { it.same_way?(jump, shared) }
            end

            def pointer_temporary
              name = @name_counter.numbered("running")
              @temporaries.last << "const bool* #{name}{};"
              name
            end

            # A jump that ends the function of the call and may also be for an earlier run of it, or that goes on.
            def compared?(jump) = !ends_function?(jump) || @leaving_code.repeated?(jump.target)

            def ends_function?(jump) = jump.kind == :return && jump.target.equal?(@function)

            def broken_lines(target, result)
              value = @program_writer.jump_value(target)
              lines = ["::BareRuby::jump = {};"]
              lines += value_lines(value[1], value.last, result) if value && result
              return lines unless @leaving_code.repeated?(target)

              run_choice_lines(target, WAITING_RUN, lines, passing_lines(value))
            end

            def run_choice_lines(target, running, lines, others)
              test = "#{running} == &#{@names.fetch(@leaving_code.variable(target))}"
              ["if (#{test}) {", *CppLines.nested(lines), "} else {", *CppLines.nested(others), "}"]
            end

            # After the last ensure clause of the function, or when the function has none on the way.
            def arriving_lines(jump, value, running)
              waiting = running == WAITING_RUN
              repeated = @leaving_code.repeated?(jump.target)
              return onward_lines(jump, value, running) unless ends_function?(jump)
              return ended_function_lines(value, waiting) unless repeated

              lines = ended_function_lines(value, waiting)
              run_choice_lines(jump.target, running, lines, onward_lines(jump, value, running))
            end

            def onward_lines(jump, value, running)
              running == WAITING_RUN ? passing_lines(value) : resumed_lines(jump, value, running)
            end

            def resumed_lines(jump, held, running)
              value = @program_writer.jump_value(@leaving_code.target(jump)) if held
              lines = value ? value_lines(held[1], held.last, value) : []
              [*lines, *departure_lines(jump, running, value)]
            end

            def ended_function_lines(value, waiting)
              area = @areas.first
              lines = waiting ? ["::BareRuby::jump = {};"] : []
              top = area ? [top_line(area)] : []
              if @function.equal?(@program)
                return [*lines, *crossed_loop_lines(nil, nil), *top, "#{leave_code(@program)};"]
              end

              destination = return_destination(@function) || %i[return nil]
              [*lines, *returned_move_lines(value), *top, *held_value_lines(value, destination)]
            end

            def jump_lines(node)
              return departing_lines(node) if @leaving_code.leaves?(node)

              destination = jump_destination(node)
              return ensured_jump_lines(node, destination) if crossing(node)

              lines = jump_value_lines(node, destination)
              return lines if return_destination?(destination) || !completes?(node.value)

              [*lines, *crossed_loop_lines(node.target, destination), "#{jump_code(node)};"]
            end

            def jump_destination(jump)
              target = jump.target
              return if target.nil? || repeats?(jump)
              return @destinations.fetch(target) unless target.frame?

              [:return, target.return_variable.type]
            end

            def repeats?(jump) = jump.is_a?(AST::NextNode) && jump.target.loop?

            def jump_code(jump) = repeats?(jump) ? "continue" : leave_code(jump.target || @program)

            # The ensure clauses that a jump runs are written after the C++ try, whose catch clauses would otherwise
            # take the exceptions of the ensure clauses. The jump goes to them with its value held.
            def ensured_jump_lines(jump, destination)
              held = held_destination(destination, jump.value) if @jump_paths.arrives?(jump)
              lines = held ? body_lines(jump.value, held) : effect_lines(jump.value)
              completes?(jump.value) ? [*lines, *leave_lines(jump, held)] : lines
            end

            def crossing(jump)
              @ensures.reverse_each do |paths|
                clause = paths.crossed_by(jump)
                return [paths, clause] if clause
              end
              nil
            end

            def leave_lines(jump, held)
              paths, clause = crossing(jump)
              return arrival_lines(jump, held) unless paths

              _, label, left, destination = paths.exits.assoc(clause) || add_exit(paths, clause, jump, held)
              lines = held_value_lines(held, destination) unless destination.equal?(held)
              lines = [*lines, *joined_run_lines(jump, left), *crossed_loop_lines(paths.owner, destination)]
              [*lines, *rescued_run_lines(paths.owner, destination), *area_exit_lines(paths.owner), "goto #{label};"]
            end

            def add_exit(paths, clause, jump, held)
              label = @name_counter.numbered("leave")
              paths.add_exit(clause, label, jump_after(paths, clause, jump), held)
            end

            # A call that lets a jump for an earlier run through may run the same clause as a jump of this run, so the
            # code after the clause compares the runs for both of them.
            def jump_after(paths, clause, jump)
              return jump if jump.is_a?(PassingJump)

              target = @leaving_code.target(jump)
              passing_jumps = @leaving_code.calls(clause.source, target).map { passing_jump(it, target) }
              passing = passing_jumps.find { compared?(it) && paths.crossed_by(it).equal?(clause) }
              return jump unless passing

              @running_names[passing] = @clause_runs[clause] ||= pointer_temporary
              passing
            end

            # The variable of the exit takes the run that the jump ends, which is this one when no call let it through.
            def joined_run_lines(jump, left)
              running = @running_names[left]
              return [] unless running

              code = @running_names.fetch(jump) { "&#{@names.fetch(@leaving_code.variable(left.target))}" }
              code == running ? [] : ["#{running} = #{code};"]
            end

            def arrival_lines(jump, held)
              return retry_lines(jump) if jump.is_a?(AST::RetryNode)
              return left_arrival_lines(jump, held) if jump.is_a?(PassingJump) || @leaving_code.leaves?(jump)

              destination = jump_destination(jump)
              lines = [*area_exit_lines(jump.target), *held_value_lines(held, destination)]
              return [*returned_move_lines(held), *lines] if return_destination?(destination)

              [*lines, *crossed_loop_lines(jump.target, destination), "#{jump_code(jump)};"]
            end

            def left_arrival_lines(jump, held)
              return resumed_lines(jump, held, running_code(jump)) unless jump.is_a?(PassingJump)

              arriving_lines(jump, held, @running_names[jump])
            end

            def retry_lines(node)
              @retries[node.target] ||= @name_counter.numbered("retry")
              lines = [*crossed_loop_lines(node.target, nil), *area_exit_lines(node.target)]
              [*lines, "goto #{@retries.fetch(node.target)};"]
            end

            # A return of the program has no target and leaves every area.
            def area_exit_lines(target)
              area = @areas.find { target.nil? || it.inside?(target) }
              area ? [top_line(area)] : []
            end

            def held_value_lines(held, destination)
              value_lines(held&.fetch(1), held ? held.last : :nil, destination)
            end

            def jump_value_lines(node, destination)
              area = @areas.find { it.inside?(node.target) }
              leaving_lines(area, destination, completes?(node.value)) { body_lines(node.value, it) }
            end

            def leave_code(target)
              return "break" if target.loop?

              "goto #{@labels[target] ||= "end_#{@labels.size + 1}"}"
            end

            # The return statement that writes the value also leaves the loop, so no jump follows it.
            def return_destination?(destination) = destination&.first == :return

            def delivery_lines(node, destination)
              return discarded_lines(node) if destination.nil? && discardable?(node)

              lines, code = destination || stepwise?(node) ? lowered(node) : [[], expression(node)]
              [*lines, *value_lines(code, (expression_type(node) if destination), destination)]
            end

            # A call or an interpolated string whose value nothing uses does not make that value.
            def discardable?(node)
              node.is_a?(AST::InterpolatedStringNode) || (any_kind?(node, CALLS) && node.completes != false)
            end

            def discarded_lines(node)
              return text_operands(node).first unless any_kind?(node, CALLS)

              lines, code = lowered_call(node, value_used: false)
              [*lines, *code_lines(code)]
            end

            def value_lines(code, type, destination)
              line = case destination
                     in nil then code
                     in [:assign, name, target_type] then "#{name} = #{convert(code, type, target_type)}"
                     in [:return, return_type] if valueless?(return_type) then "return #{code}".rstrip
                     in [:return, return_type] then "return #{convert(code, type, return_type)}"
                     end
              code_lines(line)
            end

            def if_lines(node, destination)
              return effect_lines(node.predicate) unless completes?(node.predicate)
              return one_sided_lines(node, destination) if one_sided?(node)

              arms = [node, *elsif_nodes(node)]
              arm_lines(arms.map { if_arm(it) }, arms.last.subsequent, destination)
            end

            def elsif_nodes(node)
              return [] unless chain(node.subsequent) in [AST::IfNode => elsif_node]
              return [] if one_sided?(elsif_node) || !completes?(elsif_node.predicate)

              [elsif_node, *elsif_nodes(elsif_node)]
            end

            def one_sided_lines(node, destination)
              [*effect_lines(node.predicate), *body_lines(running_side(node), destination)]
            end

            def if_arm(node)
              [-> { predicate_parts(node.predicate) }, stepwise_in?(node.predicate), node.statements]
            end

            def case_lines(node, destination)
              return effect_lines(node.predicate) unless completes?(node.predicate)

              [*subject_lines(node), *when_lines(node, destination)]
            end

            # Ruby evaluates the value of a case once, before the first condition.
            def subject_lines(node)
              type = chain_type(node.predicate)
              return effect_lines(node.predicate) if valueless?(type) || !reads_subject?(node)

              body_lines(node.predicate, [:assign, hold_subject(node, type), type])
            end

            def hold_subject(node, type) = @subjects[node] = temporary([], type, "subject")

            def when_lines(node, destination)
              tried = chain(node.conditions).take_while { completes?(it.conditions) }
              stopped = chain(node.conditions)[tried.size]
              return stopped_when_lines(stopped, destination) if stopped && tried.empty?

              arm_lines(tried.map { when_arm(it) }, stopped || node.else_clause, destination)
            end

            # A condition that does not complete runs only while the ones before it are false, so what follows it
            # runs only after one of them matched.
            def stopped_when_lines(when_node, destination)
              *conditions, last = evaluated(when_node.conditions)
              return statement_lines(last, nil) if conditions.empty?

              prelude, code = when_parts(when_node)
              [*prelude, "if (!(#{code})) {", *CppLines.nested(statement_lines(last, nil)), "}",
               *body_lines(when_node.statements, destination)]
            end

            def when_arm(when_node)
              [-> { when_parts(when_node) }, stepwise_in?(when_node.conditions), when_node.statements]
            end

            def when_condition(when_node)
              chain(when_node.conditions).map { condition_code(it) }.join(" || ")
            end

            # Ruby tries the conditions after the first true one no more, so a later condition that jumps or loops
            # runs only while the ones before it were false.
            def when_parts(when_node)
              first, *rest = chain(when_node.conditions).take_while { it.completes != false }
              lines, code = condition_parts(first)
              return [lines, [code, *rest.map { condition_code(it) }].join(" || ")] unless rest.any? { stepwise?(it) }

              match = temporary(when_node, :Bool, "match")
              lines << "#{match} = #{code};"
              [[*lines, *rest.flat_map { rest_condition_lines(it, match) }], match]
            end

            def rest_condition_lines(condition, match)
              held, test = condition_parts(condition)
              ["if (!#{match}) {", *CppLines.nested([*held, "#{match} = #{test};"]), "}"]
            end

            # An elsif or a when whose condition returns is nested in the else of the arms before it,
            # since its condition must not run before theirs turn out false.
            def arm_lines(arms, otherwise, destination)
              split = (1...arms.size).find { arms[it][1] } || arms.size
              lines = arm_heads(arms.first(split), destination)
              return [*lines, *nested_arm_lines(arms.drop(split), otherwise, destination)] if split < arms.size

              [*lines, *otherwise_lines(otherwise, destination)]
            end

            def arm_heads(arms, destination)
              arms.each_with_index.flat_map { |arm, index| arm_head_lines(arm, index, destination) }
            end

            def otherwise_lines(otherwise, destination)
              stopped = otherwise.is_a?(AST::WhenNode)
              return ["}"] if !stopped && destination.nil? && chain(otherwise).empty?

              lines = stopped ? stopped_when_lines(otherwise, destination) : body_lines(otherwise, destination)
              ["} else {", *CppLines.nested(lines), "}"]
            end

            def arm_head_lines((condition, _returning, terminal), index, destination)
              prelude, code = condition.call
              [*prelude, "#{"} else " unless index.zero?}if (#{code}) {",
               *CppLines.nested(body_lines(terminal, destination))]
            end

            def nested_arm_lines(arms, otherwise, destination)
              ["} else {", *CppLines.nested(arm_lines(arms, otherwise, destination)), "}"]
            end

            # A one-way && or || runs its sides in sequence instead of in an if,
            # since its other way has no value to write.
            def logical_lines(node, destination)
              return left_lines(node.left, destination) if left_only?(node)

              parts = logical_parts(node)
              lines = parts.prefix.flat_map { statement_lines(it, nil) }
              return [*lines, *one_way_lines(parts, destination)] if one_way?(parts)

              [*lines, *choice_lines(parts, destination)]
            end

            def choice_lines(parts, destination)
              held, parts = held_left(parts)
              condition, value = logical_condition(parts, !destination.nil?)
              return [*held, *guard_lines(parts, condition)] if destination.nil?

              [*held, *logical_branch_lines(parts, [condition, value], destination)]
            end

            def left_only?(node) = skipped?(node.right) || !completes?(node.left)

            def left_lines(terminal, destination)
              destination ? body_lines(terminal, destination) : effect_lines(terminal)
            end

            def logical_parts(node)
              *prefix, left = chain(node.left)
              type = left ? expression_type(left) : :nil
              and_node = node.is_a?(AST::AndNode)
              Logical.new(and_node, prefix, left, type, node.right, nil, left.nil? || pure?(left))
            end

            # A left side that jumps or loops runs as statements before the if, which then tests what they left.
            def held_left(parts)
              return [[], parts] unless parts.left && stepwise?(parts.left)

              lines, code = lowered(parts.left)
              [lines, parts.with(left: (parts.left if code), code:, pure: compound?(parts.left))]
            end

            def one_way_lines(parts, destination)
              left_lines = parts.left ? statement_lines(parts.left, nil) : []
              [*left_lines, *body_lines(parts.right, destination)]
            end

            def logical_condition(parts, value_used)
              left_code, value = left_value(parts, value_used && value_needed?(parts))
              [truth_code(left_code, parts.type, parts.pure), value]
            end

            def guard_lines(parts, condition)
              condition = "!(#{condition})" unless parts.and_node
              ["if (#{condition}) {", *CppLines.nested(body_lines(parts.right, nil)), "}"]
            end

            def logical_branch_lines(parts, (condition, value), destination)
              other = value_lines(*other_value(parts, value), destination)
              right = body_lines(parts.right, destination)
              first, second = parts.and_node ? [right, other] : [other, right]
              ["if (#{condition}) {", *CppLines.nested(first), "} else {", *CppLines.nested(second), "}"]
            end

            def logical_expression(node)
              return passed_part_value(node) if passes_part_of_left?(node)
              return branch_value(node.left, node.type) if skipped?(node.right)

              parts = logical_parts(node)
              comma_code([*parts.prefix.map { expression(it) }, *logical_values(parts, node.type)])
            end

            # An && whose right side never runs gives the falsy values of its left side, and such an || gives the
            # truthy ones. A left side of a type T? holds other values too, so its whole value does not convert to
            # the type of the expression: the && of an Int32? that is always nil and a Bool is a Bool?.
            def passes_part_of_left?(node)
              return false unless skipped?(node.right)

              type = chain_type(node.left)
              nilable?(type) && !(type == :Bool? && node.is_a?(AST::AndNode))
            end

            def passed_part_value(node)
              parts = logical_parts(node)
              left_code, value = left_value(parts, value_needed?(parts))
              part = typed_value(*other_value(parts, value), node.type)
              comma_code([*parts.prefix.map { expression(it) }, (left_code unless parts.pure), part])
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

            def predicate_parts(terminal)
              *statements, last = chain(terminal)
              return [[], predicate_code(terminal)] unless stepwise_in?(terminal)

              lines = statements.flat_map { statement_lines(it, nil) }
              held, code = condition_parts(last)
              [[*lines, *held], code]
            end

            def condition_parts(node)
              return [[], condition_code(node)] unless stepwise?(node)

              lines, code = lowered(node)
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
              subject = subject_code(node)
              arms = chain(node.conditions).map { [when_condition(it), branch_value(it.statements, node.type)] }
              choice = arms.reverse.reduce(branch_value(node.else_clause, node.type)) do |otherwise, (condition, value)|
                "(#{condition} ? #{value} : #{otherwise})"
              end
              comma_code([*subject, choice])
            end

            def subject_code(node)
              type = chain_type(node.predicate)
              return effects(node.predicate).map { expression(it) } if valueless?(type)

              value = chain_code(node.predicate)
              ["#{hold_subject(node, type)} = #{value}"]
            end

            def branch_value(terminal, type)
              *statements, last = chain(terminal)
              code = last ? typed_value(value_code(last), expression_type(last), type) : typed_value(nil, :nil, type)
              comma_code([*statements.map { expression(it) }, code])
            end

            def operand(code) = code.match?(/\A[\w:]+(->\w+)?\z|\A[a-z]\w*((->|\.)\w+)+\z/) ? code : "(#{code})"

            def pure?(node)
              case node
              in AST::LocalVariableReadNode | AST::GlobalVariableReadNode | AST::InstanceVariableReadNode then true
              in AST::ConstantReadNode then always_initialized?(node) && chain(node.receiver).all? { pure?(it) }
              else constant?(node)
              end
            end

            # Tells whether the program can see when the value is evaluated.
            def acts?(node)
              case node
              in _ if pure?(node) then false
              in _ if any_kind?(node, BRANCHES) then acting_part?(node.sub_code_blocks.values)
              in AST::CallNode then acting_call?(node)
              else !parameter_write?(node) || acting_part?([node.value])
              end
            end

            # The write of a parameter of an expanded call or block. Nothing outside of the expansion reads it.
            def parameter_write?(node)
              return false if !node.is_a?(AST::WriteNode) || receiver_write?(node)

              node.parent.is_a?(AST::StatementsNode) && node.span.equal?(node.parent.span)
            end

            def acting_part?(terminals)
              terminals.any? { |terminal| !skipped?(terminal) && chain(terminal).any? { acts?(it) } }
            end

            # The C++ of a native method may do anything, and a call takes one of two ways when its receiver may be nil.
            def acting_call?(node)
              return true unless %i[def attr_reader].include?(node.callee&.kind)
              return true if nilable_receiver?(node) || !node.block.after.terminal?

              acting_part?([node.receiver, *chain(node.arguments).map(&:value)]) || acting_method?(node.callee)
            end

            # A method that calls itself may never end, so it acts until the whole of it is read.
            def acting_method?(method)
              return @acting_methods[method] if @acting_methods.key?(method)

              @acting_methods[method] = true
              @acting_methods[method] = acting_part?([*parameters(method).map(&:value), method.body_scope.body])
            end

            def name_variables(variables)
              variables.each { @names[it] = @name_counter.numbered(@layout.variable_name(it)) }
            end

            # A variable that only unreachable statements assign may have no type.
            def declaration_lines(variables)
              held = variables.reject { it.type.nil? || valueless?(it.type) || captured?(it) }
              name_variables(held).map do |variable|
                "#{cpp_type(variable.type)} #{@names[variable]}{#{initial_value(variable)}};"
              end
            end

            # The self of the program is a C++ variable too, which its environment copies.
            def captured?(variable) = @layout.member?(variable) && !unchanging?(variable)

            def initial_value(variable)
              return "&#{@layout.main_object}" if variable.equal?(variable.enclosing_self_variable)

              "2" if variable.type == :Bool?
            end

            # The values of these types include one for nil, so a value has the same C++ type with and without nil.
            def nil_inside?(type) = instance?(type) || proc?(type) || %i[Symbol Symbol?].include?(type)

            def nilable_class?(type) = nilable?(type) && class_value?(non_nil_type(type))

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case writes every kind of expression
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case writes every kind of expression
            def expression(node)
              case node
              in AST::IntegerNode then node.value.to_s
              in AST::FloatNode then "#{node.value}f"
              in AST::SymbolNode then "#{node.id}u"
              in AST::StringNode then "const_cast<::BareRuby::String*>(#{@layout.string_address(node)})"
              in AST::TrueNode then "true"
              in AST::FalseNode then "false"
              in AST::NilNode | AST::MethodDefinitionNode then nil
              in AST::LocalVariableReadNode then read(node)
              in AST::CaseSubjectNode then @subjects[case_of(node)]
              in AST::ConstantReadNode then read_constant(node)
              in AST::GlobalVariableReadNode then read_global_variable(node)
              in AST::ClassVariableReadNode then read_class_variable(node)
              in AST::InstanceVariableReadNode then read_instance_variable(node)
              in AST::WriteNode then write(node)
              in AST::CallNode then call(node)
              in AST::LambdaNode then literal_code(node)
              in AST::SuperNode | AST::YieldNode | AST::ProcCallNode then lowered_call(node, value_used: true).last
              in _ if any_kind?(node, ARRAY_AND_RANGE_LITERALS) then lowered_literal(node).last
              in AST::PrimitiveCallNode then lowered_primitive(node).last
              in AST::IfNode then if_expression(node)
              in AST::CaseNode then case_expression(node)
              in AST::AndNode | AST::OrNode then logical_expression(node)
              in AST::StatementsNode then branch_value(node.body, node.type)
              in AST::AndWriteNode | AST::OrWriteNode then logical_write_expression(node)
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

            def read_global_variable(node)
              storage = @layout.storage(node.name) { nil }
              convert(storage.name, storage.type, node.type) if storage && !valueless?(node.type)
            end

            def read_instance_variable(node)
              storage = instance_storage(node)
              convert(storage_code(storage), storage.type, node.type) unless valueless?(node.type)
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

            def access_check_lines(node, reads:)
              access_failures(node, reads:).map do |condition, class_name|
                check_line(condition, class_name, node)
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
              chain_code(target.receiver) if target.is_a?(AST::ConstantTargetNode)
            end

            def chosen_write?(target)
              target.is_a?(AST::ClassVariableTargetNode) && target.owners.size > 1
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

            def chosen_write_lines(node)
              type = chain_type(node.value)
              destination = [:assign, temporary(node, type, "assigned"), type] unless valueless?(type)
              arms = storage_choices(node).each_with_index.flat_map do |(state, codes), index|
                head = state ? "if (#{state}) {" : "{"
                ["#{"} else " unless index.zero?}#{head}", *CppLines.nested(codes.map { "#{it};" })]
              end
              [*body_lines(node.value, destination), *access_check_lines(node, reads: false), *arms, "}"]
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

            def storages(node) = node.owners.map { @layout.storage([it, node.name]) }

            def initialization(storage)
              "#{storage.initialized} = true" if storage.name && ![nil, "true"].include?(storage.initialized)
            end

            def logical_write_lines(node, destination)
              receiver = receiver_lines(node)
              return receiver unless completes?(node.target)

              receiver += access_check_lines(node, reads: and_write?(node))
              return [*receiver, *unwritten_lines(node, destination)] if skipped?(node.value)

              condition = logical_write_condition(node)
              return [*receiver, *assigned_lines(node, destination)] if always_writes?(node, condition)
              return [*receiver, *guarded_write_lines(node, condition)] unless destination

              [*receiver, *write_or_keep_lines(node, condition, destination)]
            end

            def unwritten_lines(node, destination)
              destination ? value_lines(kept_value(node), node.type, destination) : []
            end

            def guarded_write_lines(node, condition)
              condition = "!(#{condition})" unless and_write?(node)
              ["if (#{condition}) {", *CppLines.nested(assignment_lines(node)), "}"]
            end

            def write_or_keep_lines(node, condition, destination)
              written = assigned_lines(node, destination)
              kept = value_lines(kept_value(node), node.type, destination)
              first, second = and_write?(node) ? [written, kept] : [kept, written]
              ["if (#{condition}) {", *CppLines.nested(first), "} else {", *CppLines.nested(second), "}"]
            end

            def assigned_lines(node, destination)
              lines = assignment_lines(node)
              return lines unless destination && completes?(node.value)

              [*lines, *value_lines(written_value(node), chain_type(node.value), destination)]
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

            def and_write?(node) = node.is_a?(AST::AndWriteNode)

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
              in AST::LocalVariableTargetNode[variable:] then variable_storage(variable)
              in AST::InstanceVariableTargetNode then instance_storage(target)
              else @layout.storage(@layout.storage_key(target)) { Storage.new(nil, target.type, nil) }
              end
            end

            def instance_storage(node)
              variable = node.enclosing_self_variable
              type = variable.type
              return @layout.storage([type, node.name]) { Storage.new(nil, node.type, nil) } if class_value?(type)
              return frozen_storage(node, type) if frozen_variable?(type, node)

              member_type = @layout.member_type(node) || node.type
              Storage.new("#{@names.fetch(variable)}->#{@layout.field_name(node.name)}", member_type, nil)
            end

            # A range is frozen too, but its ends are instance variables that hold something.
            def frozen_variable?(type, node)
              type.match?(FROZEN_TYPES) || (range?(type) && node.is_a?(AST::InstanceVariableTargetNode))
            end

            # Ruby freezes the values that have no storage of their own, so an instance variable of theirs is always
            # nil and an assignment to it always fails.
            def frozen_storage(node, type)
              if node.is_a?(AST::InstanceVariableTargetNode) && node.type
                name = { nil: "NilClass" }.fetch(type) { type.match?(/\AU?Int/) ? "Integer" : type[/\A\w+/] }
                raise Compiler::Error, "#{node.span.path}:#{node.span.start_line}: can't modify frozen #{name}"
              end

              Storage.new(nil, :nil, nil)
            end

            def value_code(node)
              case node
              in AST::WriteNode then write_value(node)
              in AST::CallNode unless branching_call?(node) then lowered_call(node, value_used: true).last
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

            def call(node)
              branching_call?(node) ? branching_call(node) : lowered_call(node, value_used: false).last
            end

            def invocation(node, callee, codes)
              return comma_code(builtin_codes(node, callee, codes)) if callee.kind == :builtin_def

              codes = { **codes, **region_codes(node, @choices[node]), **block_codes(node, callee, codes) }
              arguments = @program_writer.parameter_variables(callee).map do |variable|
                codes.fetch(variable) { @names.fetch(node.enclosing_self_variable) }
              end
              function = native?(callee) ? @native_headers.function_name(callee) : @program_writer.full_name(callee)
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
              "::BareRuby::Proc{#{@program_writer.literal_number(literal)}, #{environment}}"
            end

            # A super without a block of its own hands on the block of the method around it.
            def forwarded_block_code(node)
              handed = node.is_a?(AST::SuperNode) && !valueless?(method_block(node)&.type)
              handed ? passed_block_code(node) : "::BareRuby::Proc{}"
            end

            def block_value(node)
              block = node.sub_code_blocks[:block]&.after
              block.expression.before if block.is_a?(AST::BlockArgumentNode)
            end

            # Ruby evaluates the value passed with & after the arguments, also when the method takes no block.
            def block_operands(node)
              value = block_value(node)
              return [] unless value

              taken = called_definitions(node).any? { makes_proc?(it) || taken_blocks(it).any? }
              [[value, value, taken ? expression_type(value) : :nil]]
            end

            def called_definitions(node)
              case node
              in AST::ProcCallNode then node.callees
              in AST::CallNode then [*node.callee, *node.nil_callee]
              else [node.callee]
              end
            end

            # A chain written inside an expression has no line for the declaration of its region, so the region is
            # declared where the temporaries are.
            def region_code(region)
              return room_name(region) unless region.type
              return @names.fetch(region) if exception_kind?(region)

              hoist(region) unless @names.key?(region)
              pointer = @region_pointers.key?(region) || region.sub_code_block_name == :region_parameters
              "#{"&" unless pointer}#{@names.fetch(region)}"
            end

            def hoist(region)
              @hoisted[region] = true
              @temporaries.last << region_declaration(region)
            end

            def room_name(region) = @names[region] ||= new_room("region")

            # A call whose receiver may be nil takes one of two ways, each with its own method. A way without
            # a method that takes the arguments fails, so it has no path and the other way is written alone.
            def value_path(node) = call_path(node, node.callee)

            # Neither way of the call runs after a receiver that does not complete, so their methods may have no names.
            def nilable_receiver?(node)
              receiver = node.receiver.before
              !receiver.terminal? && completes?(node.receiver) && nilable?(expression_type(receiver))
            end

            def branching_call?(node)
              return false if !node.is_a?(AST::CallNode) || !nilable_receiver?(node) || builtin_call?(node)

              rejected_call?(node) || two_ways?(node)
            end

            def two_ways?(node)
              return false unless node.safe_navigation || passed_chains(node).all? { completes?(it) }

              !value_path(node).nil? && (node.safe_navigation || !nil_path(node).nil?)
            end

            # A safe navigation call that fails unless it is skipped.
            def rejected_call?(node)
              return false unless node.is_a?(AST::CallNode) && node.safe_navigation

              !node.failure_class.nil? && nilable_receiver?(node)
            end

            def skipped_call?(node)
              return false unless node.safe_navigation

              expression_type(node.receiver.before) == :nil || (nilable_receiver?(node) && value_path(node).nil?)
            end

            def branching_call(node)
              _lines, codes, evaluations = branch_operands(node, value_used: true)
              ways = [value_path(node), nil_path(node)].map { path_code(node, it, codes) }
              comma_code([*evaluations, "(#{value_test(node.receiver.before, codes)} ? #{ways.join(" : ")})"])
            end

            def path_code(node, path, codes)
              return typed_value(nil, :nil, node.type) unless path

              _lines, code = lowered_path(node, path, codes, value_used: true)
              typed_value(code, path_type(node, path), node.type)
            end

            def branching_call_lines(node, destination)
              lines, codes, evaluations = branch_operands(node, value_used: destination)
              lines.concat(evaluations.map { "#{it};" })
              lines.push("if (#{value_test(node.receiver.before, codes)}) {",
                         *CppLines.nested(way_lines(node, value_path(node), codes, destination)))
              return lines << "}" if node.safe_navigation && destination.nil?

              [*lines, "} else {", *CppLines.nested(path_lines(node, nil_path(node), codes, destination)), "}"]
            end

            def way_lines(node, path, codes, destination)
              passed = passed_chains(node)
              return operand_lines(passed) unless passed.all? { completes?(it) }
              return path_lines(node, path, codes, destination) unless rejected_call?(node)

              [*operand_lines(passed), "#{failure_code(node.failure_class, node)};"]
            end

            def path_lines(node, path, codes, destination)
              return value_lines(nil, :nil, destination) unless path

              lines, code = lowered_path(node, path, codes, value_used: !destination.nil?)
              type = path_type(node, path)
              return left_path_lines(node, type, [lines, code], destination) if left?(node) && destination

              lines, code = finished(node, (type if destination), [lines, code])
              [*lines, *value_lines(code, type, destination)]
            end

            def left_path_lines(node, type, (lines, code), destination)
              lines, code = finished(node, node.type, [lines, common_value(code, type, node.type)])
              [*lines, *value_lines(code, node.type, destination)]
            end

            # Safe navigation evaluates the arguments only where the receiver is not nil.
            def branch_operands(node, value_used:)
              receiver = node.receiver.before
              arguments = argument_operands(node)
              operands = [[receiver, receiver, expression_type(receiver)]]
              operands.concat(arguments) unless node.safe_navigation
              held = !pure?(receiver) || arguments.any? { |_key, value, _type| !constant?(value) }
              reread = held ? [receiver, *values_before_ways(node, value_used)] : []
              lowered_operands(operands, reread, overwritten_operands(node, receiver, arguments))
            end

            def values_before_ways(node, value_used)
              return [] if node.safe_navigation

              written = assigned_value(node) if value_used
              reread_arguments(node, value_path(node), written).select { acts?(it) }
            end

            # The two ways read the receiver, and an assignment gives its value, after this evaluates the operands.
            def overwritten_operands(node, receiver, arguments)
              settled = settled?(receiver, arguments.map { |_key, value, _type| value })
              [*(receiver unless settled), *overwritten_value(node, assigned_value(node))]
            end

            # The value of an assignment to an attribute is read after the call.
            def overwritten_value(node, value)
              return unless value.is_a?(AST::LocalVariableReadNode)

              value if @variable_writes.calls_writer?(node, value.variable)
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

              self_type = path.first.body_scope.self_variable.type
              [[receiver, receiver, valueless?(self_type) && !checked ? self_type : expression_type(receiver)]]
            end

            # The value of an assignment to an attribute is the value assigned, whatever its method returns.
            def lowered_path(node, path, held, value_used:)
              failure = missing_way_failure(node, path) if held.empty?
              written = assigned_value(node) if value_used
              operands = path_operands(node, path, held, failure)
              checked = operands_before_check(node, operands, failure)
              reread = [*reread_arguments(node, path, written), *checked, *chosen_after(node)]
              lines, codes, evaluations = lowered_operands(operands, reread, [*overwritten_value(node, written)])
              codes = held.merge(codes)
              evaluations += [missing_way_check(node, path, codes, failure)] if failure
              choosing_call(node, lines, evaluations) { path_value_codes(node, path, codes, written) }
            end

            def path_operands(node, path, held, checked)
              [*receiver_operands(node, path, checked), *argument_operands(node)].reject { held.key?(it.first) }
            end

            def path_value_codes(node, path, codes, written)
              code = chosen_row_code(node, path, codes)
              code = "static_cast<void>(#{code})" if written && codes[written].nil?
              [code, codes[written]]
            end

            # The check reads the receiver, and the arguments that do something run before it. A proc checks its block.
            def operands_before_check(node, operands, failure)
              return [*checked_block(node)] unless failure

              arguments = operands.map { |_key, value, _type| value }.reject { pure?(it) }
              [receiver(node), *arguments]
            end

            # Ruby looks for the method after it evaluated the arguments.
            def missing_way_check(node, path, codes, failure)
              test = value_test(receiver(node), codes)
              check_code(path.first.equal?(node.callee) ? test : "!(#{test})", failure, node)
            end

            def missing_way_failure(node, path)
              return unless node.is_a?(AST::CallNode) && nilable_receiver?(node)

              path.first.equal?(node.callee) ? node.nil_failure_class : node.failure_class
            end

            # A super has no receiver of its own and passes the self of the method around it.
            def receiver(node)
              return if !node.is_a?(AST::CallNode) || node.receiver.after.terminal?

              node.receiver.before
            end

            def attribute_write?(node) = node.is_a?(AST::CallNode) && node.attribute_write

            def assigned_value(node) = (node.arguments.before.value.before if attribute_write?(node))

            def path_type(node, path)
              return expression_type(assigned_value(node)) if node.attribute_write

              nil_rows?(node, path) ? node.type : returned_type(path.first)
            end

            # Every Proc has the same C++ type.
            def returned_type(callee) = makes_proc?(callee) ? :"Proc[]" : callee.return_variable.type

            # The rows that take nil belong to the way where the receiver is not nil.
            def nil_rows?(node, path) = path.first.equal?(node.callee) && nil_paths?(node)

            def nil_paths?(node) = chain(node.nil_argument_paths).any?

            def nilable_argument(node, path)
              return unless nil_rows?(node, path)

              chain(node.arguments).map { it.value.before }.find { nilable?(expression_type(it)) }
            end

            # Ruby evaluates every argument once and before it looks for the method. The tests of the rows read the
            # arguments that may be nil, a row without a method fails, and an assignment gives its value after the call.
            def reread_arguments(node, path, written)
              return [*written] unless nil_rows?(node, path)

              values = chain(node.arguments).map { it.value.before }
              values.select! { it.equal?(written) || nilable?(expression_type(it)) } unless failing_row?(node)
              [nilable_argument(node, path), *values.select { acts?(it) }]
            end

            def failing_row?(node) = chain(node.nil_argument_paths).any? { it.callee.nil? }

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

            def created_self(node, callee) = { callee.body_scope.self_variable => region_code(node.region) }

            def passed_values(node, (callee, variables))
              receiver = receiver(node)
              values = variables.zip(passed_arguments(node).map { it.value.before })
              receiver ? [[callee.body_scope.self_variable, receiver], *values] : values
            end

            def passed_code(value, codes, type) = argument_code(codes[value], expression_type(value), type)

            # A C++ expression cannot hold a jump or a loop, so an expression that has one is written as
            # the statements that run before it and the expression that reads what they left.
            def lowered(node)
              return [[], value_code(node)] unless stepwise?(node)

              unguarded?(node) ? guarded_value(node) : lowered_steps(node)
            end

            # rubocop:disable-next Metrics/CyclomaticComplexity -- one case lowers every kind of expression
            def lowered_steps(node)
              case node
              in _ if compound?(node) then lowered_compound(node)
              in AST::InterpolatedStringNode then lowered_string(node)
              in _ if node.completes == false then interrupted(node)
              in _ if any_kind?(node, CALLS) then lowered_call(node, value_used: true)
              in _ if any_kind?(node, ARRAY_AND_RANGE_LITERALS) then lowered_literal(node)
              in AST::PrimitiveCallNode then lowered_primitive(node)
              in AST::WriteNode then [write_lines(node), written_value(node)]
              in AST::ConstantReadNode[receiver:] then [body_lines(receiver, nil), constant_code(node)]
              end
            end

            def guarded_value(node)
              type = expression_type(node)
              return [statement_lines(node, nil), nil] if valueless?(type) || node.completes == false

              name = temporary(node, type, "value")
              [statement_lines(node, [:assign, name, type]), name]
            end

            # The region may still hold the object that the same code created before, so its instance variables go back
            # to nil. The arguments may read that object, so they are evaluated before that.
            def new_instance_lines(node)
              operands = nil_paths?(node) ? argument_operands(node) : argument_pairs(node)
              lines, codes, evaluations = lowered_operands(operands, [*changing_argument(node)])
              reset = "*#{region_code(node.region)} = #{struct_type(node.region.type)}{}"
              [*lines, *[*evaluations, reset, initialize_code(node, codes)].map { "#{it};" }]
            end

            # An argument that may be nil keeps its own type until a test of it chooses the row of a native initialize.
            def initialize_code(node, codes)
              return chosen_row_code(node, value_path(node), codes) if nil_paths?(node)

              invocation(node, node.callee, { **codes, **created_self(node, node.callee) })
            end

            def changing_argument(node)
              values = chain(node.arguments).map { it.value.before }
              values.grep_v(AST::LocalVariableReadNode).rfind { !constant?(it) }
            end

            # A literal writes a new value into its region every time it is evaluated.
            def lowered_literal(node)
              array = node.is_a?(AST::ArrayNode)
              array ? lowered_array(node) : lowered_range(node)
            end

            def lowered_array(node)
              type = element_type(node.type)
              lines, codes, evaluations = lowered_operands(chain(node.elements).map { [it, it, type] })
              [lines, comma_code([*evaluations, array_code(node, codes.values)])]
            end

            def array_code(node, codes)
              region = region_code(node.region)
              object = region.start_with?("&") ? "#{region.delete_prefix("&")}." : "#{region}->"
              held_literal_code(node, "#{object}assign({#{codes.map { it || "false" }.join(", ")}})")
            end

            def held_literal_code(node, code) = (listing_code(code, node.type) if node.records_holder) || code

            def lowered_range(node)
              ends = checked_ends(node)
              operands = range_operands(node)
              lines, codes, evaluations = lowered_operands(operands, ends_before_check(ends, operands))
              [lines, comma_code([*evaluations, *order_checks(ends, codes, node), range_code(node, codes.values)])]
            end

            # A Float that is not a number has no order with the other end. A literal is always a number.
            def checked_ends(node)
              ends = [node.left, node.right].map { chain(it).last }.zip(end_types(node.type))
              return [] if ends.any? { |_value, type| type == :nil } || ends.none? { number_test?(*it) }

              ends.select { |value, type| nilable?(type) || number_test?(value, type) }
            end

            # The check reads its ends, and the values that do something run before it.
            def ends_before_check(ends, operands)
              return [] if ends.empty?

              [*ends.map(&:first), *operands.map { |_key, value, _type| value }.select { acts?(it) }]
            end

            def number_test?(value, type)
              non_nil_type(type) == :Float && !value.is_a?(AST::FloatNode)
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
            def lowered_string(node)
              lines, texts = text_operands(node)
              return [lines, nil] if node.completes == false

              region = region_code(node.region)
              object = region.start_with?("&") ? region.delete_prefix("&") : "*#{region}"
              parts = @name_counter.numbered("parts")
              @temporaries.last << "std::array<const ::BareRuby::String*, #{texts.size}> #{parts}{};"
              allocation, bytes = joined_bytes(node, "::BareRuby::joined_length(#{parts})")
              [[*lines, "#{parts} = {#{texts.join(", ")}};", "#{allocation};",
                "#{object} = ::BareRuby::join(#{parts}, #{bytes});"], region]
            end

            def joined_bytes(node, length)
              raising = exception_kind?(node.region)
              if !raising && (@object_moves.made_again?(node) || @program_writer.moved_string?(node.region))
                room = content_room(node)
                start = "#{room}.start"
                return ["if (#{room}.small(#{length})) #{start} = __builtin_alloca(#{room}.grow())", start]
              end

              bytes = @name_counter.numbered("bytes")
              @temporaries.last << "void* #{bytes}{};"
              ["#{bytes} = #{raising ? "::BareRuby::allocate_exception_bytes" : "__builtin_alloca"}(#{length})", bytes]
            end

            # Ruby makes a string of each part before it evaluates the next one, and joins them after the last one.
            def text_operands(node)
              operands = evaluated(node.parts).map { text_operand(it) }
              [operands.flat_map(&:first), operands.map(&:last)]
            end

            def text_operand(part)
              return [[], @layout.string_address(part)] if part.is_a?(AST::StringNode)
              return [body_lines(part.body, nil), nil] unless completes?(part.body)

              value = temporary(part, part.type, "value") unless valueless?(part.type)
              lines = body_lines(part.body, ([:assign, value, part.type] if value))
              part.type == :String ? [lines, value] : converted_operand(part, value, lines)
            end

            def converted_operand(part, value, lines)
              text = temporary(part, :String, "text") if part.completes != false
              call = ["#{"#{text} = " if text}#{text_code(part, value)};"]
              call = received_lines(part, call, [*(text if @layout.visited?(:String))]) if @object_moves.receives?(part)
              call += jumped_lines(part, nil) if left?(part)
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

              variable = callee.body_scope.self_variable
              call = invocation(part, callee, { variable => (argument_code(value, type, variable.type) if value) })
              returned = callee.return_variable.type
              returned == :String ? call : named_text(call, returned, value, type)
            end

            # Ruby uses the class and the address of the object when its to_s gives no string.
            def named_text(call, returned, value, type)
              return "(#{call}, nullptr)" if returned == :never

              name = object_class(type)
              holder = @name_counter.numbered("named")
              @temporaries.last << "::BareRuby::NamedText<#{name.bytesize}> #{holder}{};"
              written = "#{holder}.write(#{string_literal(name)}, #{value || "nullptr"})"
              return "(#{call}, #{written})" unless returned == :String?

              given = @name_counter.numbered("given")
              @temporaries.last << "::BareRuby::String* #{given}{};"
              "((#{given} = #{call}) != nullptr ? #{given} : #{written})"
            end

            # A class is an instance of Class, and an integer of any width is an Integer.
            def object_class(type)
              return "Class" if class_value?(type)
              return "NilClass" if type == :nil

              type.match?(/\AU?Int\d+\z/) ? "Integer" : type[/\A[^\[{]+/]
            end

            def lowered_primitive(node)
              operands = argument_operands(node)
              lines, codes, evaluations = lowered_operands(operands, repeated_operands(node, operands))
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
              array = @names[node.enclosing_self_variable]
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

              element = element_type(node.enclosing_self_variable.type)
              name = @name_counter.numbered("element")
              @temporaries.last << "#{cpp_type(element)}* #{name}{};"
              read = convert("*#{name}", element, type)
              "(#{name} = #{found}, #{name} != nullptr ? #{read} : #{convert(nil, :nil, type)})"
            end

            # The value of the assignment is the value assigned, whatever the element holds.
            def store_codes(node, array, index, (code, type))
              array_type = node.enclosing_self_variable.type
              element = element_type(array_type)
              value = valueless?(element) ? "false" : convert(code, type, element)
              name = @name_counter.numbered("element")
              @temporaries.last << "#{@layout.element_cpp_type(array_type)}* #{name}{};"
              ["#{name} = #{array}->at(#{index_code(*index)})", element_check(node, name, index),
               *(listing_code(array, array_type) if node.records_holder), "*#{name} = #{value}",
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
            def interrupted(node)
              case node
              in _ if any_kind?(node, OPERATIONS) then interrupted_operation(node)
              in AST::WriteNode then [write_lines(node), nil]
              in AST::ConstantReadNode[receiver:] then [body_lines(receiver, nil), nil]
              else [statement_lines(node, nil), nil]
              end
            end

            def interrupted_operation(node)
              operands = operands(node)
              return [unfinished_call_lines(node), nil] if operands.all? { completes?(it) }

              [operand_lines(operands), nil]
            end

            # Nothing runs after an operand that does not complete, so it is the last one written.
            def operand_lines(operands)
              stop = operands.index { !completes?(it) } || operands.size
              operands.take(stop + 1).flat_map { effect_lines(it) }
            end

            def operands(node)
              case node
              in AST::ArrayNode then [node.elements]
              in AST::RangeNode then [node.left, node.right]
              in AST::CallNode then [node.receiver, *passed_chains(node)]
              else passed_chains(node)
              end
            end

            # Ruby evaluates the value passed with & after the arguments.
            def passed_chains(node)
              arguments = chain(node.arguments).map(&:value)
              block = node.sub_code_blocks[:block]&.after
              block.is_a?(AST::BlockArgumentNode) ? [*arguments, block.expression] : arguments
            end

            # The method of the call never returns, so the call gives no value.
            def unfinished_call_lines(node)
              lines, code = lowered_call(node, value_used: false)
              [*lines, *code_lines(code)]
            end

            def lowered_compound(node)
              completed = node.completes != false
              return [compound_lines(node, nil), nil] if !completed || valueless?(node.type)

              name = temporary(node, node.type, "value")
              [compound_lines(node, [:assign, name, node.type]), name]
            end

            def write_lines(node)
              receiver = receiver_lines(node)
              completes?(node.target) ? [*receiver, *assignment_lines(node)] : receiver
            end

            def receiver_lines(node)
              target = node.target.after
              return effect_lines(target.receiver) if stepwise?(target)

              code_lines(receiver_code(target))
            end

            def assignment_lines(node)
              return body_lines(node.value, nil) unless completes?(node.value)
              return chosen_write_lines(node) if chosen_write?(node.target.after)

              receiver_write?(node) ? receiver_write_lines(node) : storage_write_lines(node)
            end

            def storage_write_lines(node)
              storage = storage(node.target.after)
              lines = body_lines(node.value, write_destination(storage))
              codes = [holding_code(node.target.after), initialization(storage)]
              [*lines, *codes.flat_map { code_lines(it) }]
            end

            def holding_code(target)
              case target
              when AST::LocalVariableTargetNode then captured_holding_code(target)
              when AST::InstanceVariableTargetNode then member_holding_code(target)
              end
            end

            # The object of a class has no address, and every move starts from its variables.
            def member_holding_code(target)
              variable = target.enclosing_self_variable
              return if valueless?(variable.type) || !target.records_holder

              listing_code(@names.fetch(variable), variable.type)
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
              return false unless node.is_a?(AST::WriteNode)

              target = node.target.after
              (target in AST::LocalVariableTargetNode[variable: { name: :self }]) &&
                !nilable?(target.variable.type) && nilable?(chain_type(node.value))
            end

            def receiver_write_lines(node)
              type = chain_type(node.value)
              name = temporary(node, type, "receiver")
              storage = storage(node.target.after)
              value = convert(name, type, storage.type)
              [*body_lines(node.value, [:assign, name, type]),
               *("#{storage.name} = #{value};" unless valueless?(storage.type))]
            end

            def receiver_check_lines(node)
              write = checked_receiver(node)
              return [] unless write

              test = present_code(@names.fetch(write), chain_type(write.value))
              [check_line("!(#{test})", :NoMethodError, node)]
            end

            # The write of the receiver that Ruby finds to be nil after this last argument of an expanded call.
            def checked_receiver(node)
              expansion = node.parent
              return unless expansion.is_a?(AST::StatementsNode)

              write = chain(expansion.body).first
              write if receiver_write?(write) && argument_writes(expansion).last.equal?(node)
            end

            # The default values that follow the arguments are written in the method, not in the call.
            def argument_writes(expansion)
              receiver, *others = chain(expansion.body)
              writes = others.take_while { |node| node.is_a?(AST::WriteNode) && node.span.equal?(expansion.span) }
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

              (node.is_a?(AST::StatementsNode) && node.span.equal?(span)) || expansion_around?(span, node.parent)
            end

            def code_lines(code) = code ? ["#{code};"] : []

            def written_value(node)
              return @names[node] if chosen_write?(node.target.after)

              storage = storage(node.target.after)
              return nil if valueless?(storage.type)

              stored_value(storage.name, storage.type, chain_type(node.value))
            end

            def lowered_call(node, value_used:)
              lowered = lowered_invocation(node, value_used:)
              type = expression_type(node) if value_used
              lowered = [lowered.first, own_value(node, lowered.last, type)] if type && joins_breaks?(node, type)
              finished(node, type, lowered)
            end

            # Takes what the callee left before the next line runs.
            def finished(node, type, lowered)
              return receiving?(node) ? received(node, type, lowered) : lowered unless left?(node)

              lines, code = receiving?(node) ? received(node, type, lowered) : called(node, type, lowered)
              result = [:assign, code, type] if code && !valueless?(type)
              [[*lines, *jumped_lines(node, result)], (code if node.completes != false)]
            end

            def called(node, type, (lines, code))
              return [lines, code] if node.is_a?(AST::NewInstanceNode)

              name = temporary([], type, "called") unless valueless?(type)
              [[*lines, *code_lines([name, code].compact.join(" = "))], name]
            end

            def left?(node) = @leaving_code.targets(node).any?

            def broken?(node)
              @leaving_code.targets(node).any? { @leaving_code.breaks?(it) && @leaving_code.arrives?(node, it) }
            end

            # The type of a call joins the types of the breaks in its block, also of a break that never runs.
            def joins_breaks?(node, type)
              broken?(node) || (!valueless?(type) && node.sub_code_blocks[:block]&.first.is_a?(AST::BlockNode))
            end

            # The value that the method gives, in the type that the values of the breaks have too.
            def own_value(node, code, type)
              path = value_path(node) || nil_path(node)
              own = nil_rows?(node, path) ? node.type : path.first.return_variable.type
              common_value(code, own, type)
            end

            def common_value(code, type, common)
              type == :never && !valueless?(common) ? default_after(code, common) : typed_value(code, type, common)
            end

            # The objects that the callee moved are on the reverse stack until the caller gives them room, so nothing
            # runs between the call and that.
            def received(node, type, (lines, code))
              created = node.is_a?(AST::NewInstanceNode)
              return [[*lines[...-1], *received_lines(node, lines.last(1), [])], code] if created

              name = temporary([], type, "received") unless valueless?(type)
              call = code_lines([name, code].compact.join(" = "))
              [[*lines, *received_lines(node, call, [*(name if @layout.visited?(type))])], name]
            end

            def receiving?(node) = any_kind?(node, CALLS) && @object_moves.receives?(node)

            # rubocop:disable-next Metrics/CyclomaticComplexity -- one case lowers every kind of call
            def lowered_invocation(node, value_used:)
              case node
              in AST::NewInstanceNode[region:]
                [new_instance_lines(node), (region_code(region) if value_used)]
              in _ if block_query?(node) then lowered_block_query(node)
              in _ if proc_creation?(node) then lowered_proc(node, value_used:)
              in AST::SuperNode then lowered_super(node, value_used:)
              in _ if node.block_call? then lowered_block_call(node)
              in _ if skipped_call?(node) then lowered(node.receiver.before)
              else lowered_method_call(node, value_used:)
              end
            end

            def lowered_block_call(node)
              arguments = argument_operands(node)
              literals = @program_writer.reached_literals(node)
              reread = [*reread_values(node, arguments, literals), *chosen_after(node)]
              lines, codes, evaluations = lowered_operands(arguments, reread)
              return [lines, comma_code([*evaluations, missing_block_code(node)])] if literals.empty?

              choosing_call(node, lines, [*evaluations, *block_checks(node)]) do
                [chosen_block_code(node, literals, literals.map { block_call_code(node, it, codes) })]
              end
            end

            # The program makes none of the Procs that this call may take. A yield then finds no block, and code that
            # reads a Proc only where there is one never runs.
            def missing_block_code(node)
              code = nilable?(called_variable(node).type) ? failure_code(:LocalJumpError, node) : TRAP
              valueless?(node.type) ? code : default_after(code, node.type)
            end

            # A call takes two ways when only one of them reaches the method that the compiler makes itself.
            def builtin_call?(node)
              return false unless node in { callee: { kind: :builtin_def } => callee }

              !node.is_a?(AST::CallNode) || !nilable_receiver?(node) || callee.equal?(node.nil_callee)
            end

            def proc_creation?(node) = builtin_call?(node) && makes_proc?(node.callee)

            def makes_proc?(callee) = (callee in { kind: :builtin_def, name: :proc | :lambda })

            def builtin_codes(node, callee, codes)
              makes_proc?(callee) ? proc_codes(node, codes) : [block_query_code(node)]
            end

            # The compiler makes these methods itself and none of them takes its receiver, so the receiver only runs.
            def builtin_operands(node)
              [*[*receiver(node)].reject { pure?(it) }.map { [it, it, :nil] }, *block_operands(node)]
            end

            def lowered_proc(node, value_used:)
              value = block_value(node)
              operands = builtin_operands(node)
              return lowered(value) if value && operands.one? && checked_block(node).nil?

              lines, codes, evaluations = lowered_operands(operands, [*checked_block(node)])
              [lines, comma_code([*evaluations, *(proc_codes(node, codes) if value || value_used)])]
            end

            # The Proc of a block passed with & is that same Proc, so a lambda stays a lambda.
            def proc_codes(node, codes)
              value = block_value(node)
              return [literal_code(node.block.after)] unless value

              passes = presence_code(codes[value], expression_type(value)) if checked_block(node)
              [*(check_code(passes, :ArgumentError, node) if passes), codes[value]]
            end

            # The value that proc fails without.
            def checked_block(node)
              value = block_value(node)
              value if value && nilable?(expression_type(value)) && called_definitions(node).any? { makes_proc?(it) }
            end

            # Primitive.proc_call calls the Proc that is the self of the method around it.
            def called_variable(node)
              node.is_a?(AST::YieldNode) ? node.block_parameter : @layout.enclosing_self(node)
            end

            def called_code(node)
              variable = called_variable(node)
              @names.fetch(@layout.assigned_block(variable) || variable)
            end

            def block_checks(node)
              type = called_variable(node).type
              nilable?(type) ? [check_code(presence_code(called_code(node), type), :LocalJumpError, node)] : []
            end

            def passed_block_code(node)
              variable = method_block(node)
              @names.fetch(@layout.assigned_block(variable) || variable)
            end

            # Ruby evaluates the arguments that no parameter takes too, and evaluates all of them before it looks for
            # the block.
            def reread_values(node, arguments, literals)
              values = arguments.map(&:first).reject { pure?(it) }
              return values if literals.size != 1 || nilable?(called_variable(node).type)

              values - BlockBinding.new(node, literals.first).taken
            end

            def chosen_block_code(node, literals, calls)
              block = called_code(node)
              *tested, last = literals.zip(calls)
              return last.last if tested.empty?

              tests = tested.map do |literal, code|
                "#{block}.literal == #{@program_writer.literal_number(literal)} ? #{code} : "
              end
              "(#{tests.join}#{last.last})"
            end

            def block_call_code(node, literal, codes)
              return failing_value(:ArgumentError, node.type, node) unless accepts?(literal, node)

              binding = BlockBinding.new(node, literal)
              array = codes.fetch(binding.array) if binding.array
              arguments = [*outer_arguments(node, literal), *parameter_codes(binding, codes), *array]
              code = "::BareRuby::aot::#{@program_writer.block_name(literal, binding)}(#{arguments.join(", ")})"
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

            def block_query?(node) = builtin_call?(node) && node.callee.name == :block_given?

            # The answer is about the block of the method around the call, so the value passed with & only runs.
            def lowered_block_query(node)
              lines, _codes, evaluations = lowered_operands(builtin_operands(node))
              [lines, comma_code([*evaluations, block_query_code(node)])]
            end

            def block_query_code(node)
              variable = method_block(node)
              return "false" if valueless?(variable&.type)

              nilable?(variable.type) ? presence_code(passed_block_code(node), variable.type) : "true"
            end

            # A block has a yield and a block_given? of the method around it.
            def method_block(node)
              method = node.each_ancestor.find { it.is_a?(AST::MethodDefinitionNode) }
              chain(method.block_parameter).first&.variable if method
            end

            def lowered_super(node, value_used:)
              path = value_path(node)
              return lowered_path(node, path, {}, value_used:) if nil_rows?(node, path)

              lines, codes, evaluations = lowered_operands(argument_pairs(node), chosen_after(node))
              choosing_call(node, lines, evaluations) { [invocation(node, node.callee, codes)] }
            end

            def lowered_method_call(node, value_used:)
              path = value_path(node) || nil_path(node)
              if nilable_receiver?(node) || (value_used && node.attribute_write) || (path && nil_rows?(node, path))
                return lowered_path(node, path, {}, value_used:)
              end

              lines, codes, evaluations = lowered_operands(call_operands(node), chosen_after(node))
              choosing_call(node, lines, evaluations) { [invocation(node, node.callee, codes)] }
            end

            # The evaluation of an argument may store an object that then takes one of the regions, so the choice
            # follows all the arguments.
            def choosing_call(node, lines, evaluations)
              return [lines, comma_code([*evaluations, *yield])] unless choosing?(node)

              choice = choice_line(node)
              [[*lines, *evaluations.map { "#{it};" }, choice], comma_code(yield)]
            end

            def choosing?(node) = any_kind?(node, CALLS) && @object_moves.candidates(node).any?

            def chosen_after(node)
              return [] unless choosing?(node)

              [*receiver(node), *chain(node.arguments).map { it.value.before }, *block_value(node)]
            end

            def choice_line(node)
              name = @choices[node] = @name_counter.numbered("choice")
              @temporaries.last << "std::size_t #{name}{};"
              "#{name} = #{unused_code(node)};"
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
              self_name = @names[holder.enclosing_self_variable]
              codes.uniq.map { held_code(it, type, holder.path, self_name, []) }
            end

            # The path leads nowhere when a variable on it is nil or an array on it has no such element. The region of a
            # Proc is the one of its environment.
            def held_code(code, type, path, self_name, conditions)
              return guarded_code(proc?(type) ? "#{operand(code)}.environment" : code, conditions) if path.empty?

              step, *rest = path
              type = non_nil_type(type)
              return stored_code(type, step, rest, self_name) if class_value?(type)

              conditions += ["#{code} != nullptr"] unless code == self_name
              if step.is_a?(Symbol)
                return held_code(member_code(code, step), member_type(type, step), rest, self_name, conditions)
              end

              found = "#{operand(code)}->at(#{step})"
              held_code("*#{found}", element_type(type), rest, self_name, [*conditions, "#{found} != nullptr"])
            end

            def guarded_code(code, conditions)
              conditions.empty? ? code : "(#{conditions.join(" && ")} ? #{code} : nullptr)"
            end

            # The object that a class is keeps its instance variables, its class variables and its constants.
            def stored_code(type, name, path, self_name)
              storage = @layout.storage([name.match?(/\A@[^@]/) ? type : class_name(type), name])
              held_code(storage.name, storage.type, path, self_name, [])
            end

            def member_code(code, name) = "#{operand(code)}->#{@layout.field_name(name)}"

            def member_type(type, name)
              return end_types(type).fetch(%i[@begin @end].index(name)) if range?(type)

              @object_moves.member_types.fetch([non_nil_type(type), name])
            end

            # The operands before the last one that jumps or loops are held in temporaries, so a branch that writes
            # a local variable after one of them is read does not change the value passed. The operands are
            # evaluated in the order they are written and passed in the order of the parameters. The caller reads the
            # overwritten operands after something that may write their variables.
            def lowered_operands(operands, reread = [], overwritten = [])
              settled = settled_values(operands.map { |_key, value, _type| value }) - overwritten
              last = operands.rindex { |_key, value, _type| stepwise?(value) }
              held = last ? operands.first(last + 1) : []
              lines, codes = held_operands(held, settled)
              rest, evaluations = operand_codes(operands.drop(held.size), settled, reread)
              [lines, codes.merge(rest), evaluations]
            end

            def settled_values(values)
              values.select.with_index { |value, index| settled?(value, values.drop(index + 1)) }
            end

            # A variable that nothing evaluated later writes still has the same value where the call reads it.
            def settled?(value, later)
              return true if constant?(value)

              value.is_a?(AST::LocalVariableReadNode) && later.none? { @variable_writes.writes?(it, value.variable) }
            end

            def held_operands(operands, settled)
              lines = []
              codes = {}
              operands.each do |variable, value, type|
                codes[variable], held = held_operand(value, type, settled.include?(value))
                lines.concat(held)
              end
              [lines, codes]
            end

            def held_operand(value, type, settled)
              return [nil, statement_lines(value, nil)] if valueless?(type) && !constant?(value)
              return [argument_code(value_code(value), expression_type(value), type), []] if settled

              name = temporary(value, type)
              [name, statement_lines(value, [:assign, name, type])]
            end

            def stepwise_in?(terminal) = chain(terminal).any? { stepwise?(it) }

            # The body of a frame is written in a function of its own.
            def stepwise?(node)
              return true if any_kind?(node, STEPS) || node.completes == false || separate_step?(node)
              return false if node.frame?

              node.sub_code_blocks.each_value.any? { !skipped?(it) && (stepwise_in?(it) || takes_region?(it)) }
            end

            # The call that is skipped for nil and the receiver of an expanded call are checked in a statement. The
            # choice of the regions for a call is a statement before the call, and one after it receives its objects.
            def separate_step?(node)
              rejected_call?(node) || receiver_write?(node) || choosing?(node) || receiving?(node) || left?(node) ||
                receiving_failures(node).any?
            end

            def takes_region?(terminal)
              terminal.any? { exception_region?(it) || it.is_a?(AST::EnvironmentNode) }
            end

            def call_operands(node)
              receiver = node.receiver.before
              return argument_pairs(node) if receiver.terminal?

              variable = node.callee.body_scope.self_variable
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
            def operand_codes(operands, settled, reread)
              values = operands.map { |_key, value, _type| value }
              ordered = values.count { !constant?(it) } >= 2
              held = (ordered ? values : reread) - settled
              pairs = operands.map { |_key, value, type| operand_code(value, type, held.include?(value)) }
              [operands.map(&:first).zip(pairs.map(&:first)).to_h, pairs.filter_map(&:last)]
            end

            def operand_code(value, type, held)
              code = argument_code(value_code(value), expression_type(value), type)
              return [nil, (code unless constant?(value) || pure?(value))] if valueless?(type)
              return [code, nil] unless held

              name = temporary(value, type)
              [name, "#{name} = #{code}"]
            end

            def constant?(node)
              case node
              in _ if any_kind?(node, CONSTANT_NODES) || node.is_a?(AST::LambdaNode) then true
              in _ if builtin_call?(node) then constant_builtin?(node)
              in AST::LocalVariableReadNode then valueless?(node.type) || fixed_variable?(node.variable)
              in AST::ConstantReadNode then fixed_constant?(node)
              else false
              end
            end

            # The answer of block_given? and the Proc of a literal are the same wherever the code reads them.
            def constant_builtin?(node)
              value = block_value(node)
              return false if value && proc_creation?(node)

              [*receiver(node), *value].all? { pure?(it) }
            end

            def fixed_constant?(node)
              valueless?(node.type) && always_initialized?(node) && chain(node.receiver).all? { constant?(it) }
            end

            def fixed_variable?(variable)
              variable.name == :self || @layout.unassigned_block?(variable)
            end

            def temporary(value, type, prefix = "arg")
              @names[value] = @name_counter.numbered(prefix)
              @temporaries.last << "#{cpp_type(type)} #{@names[value]}{};"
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

            # A native method may take an integer wider than the value passed to it. The type to pass is nil where the
            # callee has no type for the value.
            def argument_code(code, from_type, to_type)
              converted = convert(code, from_type, to_type)
              value_type = non_nil_type(from_type)
              integers = [value_type, to_type].all? { AST::TypeName.integer?(it.to_s) }
              return converted if value_type == to_type || !integers

              "static_cast<#{cpp_type(to_type)}>(#{converted})"
            end

            def convert(code, from_type, to_type)
              return code if from_type == to_type || valueless?(to_type) || nil_inside?(from_type)
              return fixed_value(code, from_type, to_type) if from_type == :never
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
