# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"
require_relative "environment_builder"
require_relative "holder_records"
require_relative "holding_places"
require_relative "loop_keepers"
require_relative "object_references"
require_relative "region_holder_builder"
require_relative "running_variables"
require_relative "stack_positions"
require_relative "use_counter"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # ObjectPlacer stays one class because the search for the returned and stored parameters, the check of the
          # rescued exceptions, and the placement of the regions follow a value through the same tables.
          class ObjectPlacer # rubocop:disable Metrics/ClassLength
            LITERALS = [
              Compiler::ASTIR::BareRubyAST::ArrayNode, Compiler::ASTIR::BareRubyAST::RangeNode,
              Compiler::ASTIR::BareRubyAST::InterpolatedStringNode
            ].freeze
            ELEMENT_CHAINS = %i[elements conditions rescue_clauses parts].freeze
            CLAUSE_CHAINS = %i[rescue_clauses ensure_clauses].freeze
            # Stands for every variable outside a block or a lambda that keeps an object from inside it.
            CLOSURE = :closure

            # These nodes only pass a value on, so an exception that reaches one of them is not used there.
            PASSING_NODES = [
              Compiler::ASTIR::BareRubyAST::ClassNode,
              Compiler::ASTIR::BareRubyAST::ModuleNode,
              Compiler::ASTIR::BareRubyAST::SingletonClassNode,
              Compiler::ASTIR::BareRubyAST::BeginNode,
              Compiler::ASTIR::BareRubyAST::IfNode,
              Compiler::ASTIR::BareRubyAST::UnlessNode,
              Compiler::ASTIR::BareRubyAST::CaseNode,
              Compiler::ASTIR::BareRubyAST::AndNode,
              Compiler::ASTIR::BareRubyAST::OrNode,
              Compiler::ASTIR::BareRubyAST::RescueModifierNode,
              Compiler::ASTIR::BareRubyAST::WhileNode,
              Compiler::ASTIR::BareRubyAST::UntilNode,
              Compiler::ASTIR::BareRubyAST::ForNode,
              Compiler::ASTIR::BareRubyAST::WriteNode,
              Compiler::ASTIR::BareRubyAST::OrWriteNode,
              Compiler::ASTIR::BareRubyAST::AndWriteNode
            ].freeze
            REPEATING_NODES = [
              Compiler::ASTIR::BareRubyAST::WhileNode,
              Compiler::ASTIR::BareRubyAST::UntilNode,
              Compiler::ASTIR::BareRubyAST::ForNode,
              Compiler::ASTIR::BareRubyAST::BlockNode,
              Compiler::ASTIR::BareRubyAST::LambdaNode
            ].freeze

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one line makes each table that the placement reads
            def initialize(root)
              @root = root
              @order = {}.compare_by_identity
              @reads = {}.compare_by_identity
              @sources = []
              @reaching = {}.compare_by_identity
              @stored = {}.compare_by_identity
              @source_flows = {}.compare_by_identity
              @earlier_stores = {}.compare_by_identity
              @thrown_stores = {}.compare_by_identity
              @earlier_containers = {}.compare_by_identity
              @permanent = {}.compare_by_identity
              @calls = []
              @clauses = {}.compare_by_identity
              @retried = {}.compare_by_identity
              @raises = []
              @raised = {}.compare_by_identity
              @raising_again = {}.compare_by_identity
              @callees = {}.compare_by_identity
              @created = {}.compare_by_identity
              @takers = {}.compare_by_identity
              @origins = {}.compare_by_identity
              @added = {}.compare_by_identity
              @repeated = {}.compare_by_identity
              @taken = {}.compare_by_identity
              @kept = {}.compare_by_identity
              @moved = {}.compare_by_identity
              @passed = {}.compare_by_identity
              @givers = {}.compare_by_identity
              @holders = {}.compare_by_identity
              @unbounded = {}.compare_by_identity
              @packed = {}.compare_by_identity
              @strings = {}.compare_by_identity
              @packing = []
              @literals = []
              @variables = {}.compare_by_identity
              @captors = {}.compare_by_identity
              @results = {}.compare_by_identity
              @escapes = {}.compare_by_identity
              @escaped_stores = {}.compare_by_identity
              @used = {}.compare_by_identity
              @called = false
              RunningVariables.new(root).add
              @environments = EnvironmentBuilder.new(root).build.environments
              @keepers = LoopKeepers.new
              @references = ObjectReferences.new(root)
              @places = HoldingPlaces.new(@references, @keepers, root)
              @holder_builder = RegionHolderBuilder.new(@references)
            end

            def place
              collect(@root)
              find_captors
              find_callees
              find_flows
              check_exports
              pass_regions
              add_region_parameters
              place_all_regions
              StackPositions.new(@root, @calls + @packing).restore
              HolderRecords.new(@root, @references, moved_objects).mark
            end

            private

            def find_callees
              @calls.each { (@callees[definition(it)] ||= []).concat(methods_called(it)) }
              @handled = (@raises | @calls).group_by { handling_clause(it) }.compare_by_identity
            end

            def place_all_regions
              @calls.each { place_regions(it) }
              pack_loops
            end

            def add_region_parameters
              @taken.each do |definition, parameters|
                next if takes_own_region?(definition)

                parameters.each { add_region_parameter(definition, it) }
              end
            end

            # The caller holds a String itself, but its bytes stay in the frame of the definition until it moves them.
            def add_region_parameter(definition, region)
              definition.region_parameters.insert_before(region)
              add_moved_region(definition, region, []) if region.type == :String
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one traversal fills every table that the placement reads
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one traversal fills every table that the placement reads
            def collect(node)
              @order[node] = @order.size
              case node
              when Compiler::ASTIR::BareRubyAST::VariableDefinitionNode
                (@variables[enclosing_method(node)] ||= []) << node
              when Compiler::ASTIR::BareRubyAST::LocalVariableReadNode then (@reads[node.variable] ||= []) << node
              when Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode
                (@reads[self_variable(node)] ||= []) << node if ObjectReferences.reference?(node.type)
              when Compiler::ASTIR::BareRubyAST::PrimitiveCallNode
                (@reads[self_variable(node)] ||= []) << node if node.name == :array_element
              when Compiler::ASTIR::BareRubyAST::RaiseExceptionNode
                @raises << node
                if node.exception_class
                  @sources << node
                  add_raised_region(node)
                end
              when Compiler::ASTIR::BareRubyAST::RescueNode
                # A clause without a class takes no exception.
                if node.variable && node.exception_class
                  @sources << node.variable
                  (@clauses[node.variable] ||= []) << node
                end
              when Compiler::ASTIR::BareRubyAST::RetryNode then @retried[node.target] = true
              when Compiler::ASTIR::BareRubyAST::MethodDefinitionNode
                @sources.concat(parameter_variables(node), block_variables(node))
              when Compiler::ASTIR::BareRubyAST::ScopeNode
                if node.variables.after in { name: :self, type: }
                  @sources << node.variables.after
                  permanent = enclosing_method(node).nil? || type.to_s.start_with?("#<Class:")
                  @permanent[node.variables.after] = true if permanent
                end
              when Compiler::ASTIR::BareRubyAST::GlobalVariableReadNode,
                   Compiler::ASTIR::BareRubyAST::ClassVariableReadNode, Compiler::ASTIR::BareRubyAST::ConstantReadNode
                @sources << node
                @permanent[node] = true
              when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode
                @sources << node
                (@reads[self_variable(node)] ||= []) << node unless receiver(node)
                @calls << node
                add_created_region(node.callee) if creates?(node)
              when Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode, Compiler::ASTIR::BareRubyAST::FailureNode
                @calls << node
              when Compiler::ASTIR::BareRubyAST::EnvironmentNode
                @calls << node
                add_environment_region(node)
              when Compiler::ASTIR::BareRubyAST::BlockNode, Compiler::ASTIR::BareRubyAST::LambdaNode
                @literals << node
                @sources.push(node, *parameter_variables(node), *block_variables(node))
              when Compiler::ASTIR::BareRubyAST::NewInstanceNode, Compiler::ASTIR::BareRubyAST::YieldNode,
                   Compiler::ASTIR::BareRubyAST::ProcCallNode
                @sources << node
                @calls << node
                (@results[closure(node)] ||= []) << node if literal_call?(node)
              when Compiler::ASTIR::BareRubyAST::ArrayNode, Compiler::ASTIR::BareRubyAST::RangeNode
                @sources << node
                # A literal in a method that nothing calls has no type and creates no object.
                add_literal_region(node, node.type) if node.type
              when Compiler::ASTIR::BareRubyAST::InterpolatedStringNode
                @sources << node
                add_literal_region(node, :String)
              end
              node.sub_code_blocks.each_value do |terminal|
                child = terminal.after
                until child.terminal?
                  collect(child)
                  child = child.after
                end
              end
            end

            def literal?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode) || node.is_a?(Compiler::ASTIR::BareRubyAST::LambdaNode)
            end

            def literal_call?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::YieldNode) ||
                node.is_a?(Compiler::ASTIR::BareRubyAST::ProcCallNode)
            end

            # The variable that refers to the block or the lambda that the node calls.
            def closure(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::YieldNode) ? node.block_parameter : self_variable(node)
            end

            # The method, the block, or the lambda around the node.
            def definition(node)
              node = node.parent
              node = node.parent until node.nil? || node.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode) ||
                                       literal?(node)
              node
            end

            def inside?(node, ancestor)
              node = node.parent until node.nil? || node.equal?(ancestor)
              !node.nil?
            end

            # A literal is a value itself, so its scope stands for the value that its body gives.
            def result(definition) = literal?(definition) ? definition.body.after : definition

            def receiver(call)
              terminal =
                case call
                when Compiler::ASTIR::BareRubyAST::CallNode then call.receiver
                when Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode then call.body
                else return
                end
              terminal.before unless terminal.after.terminal?
            end

            def creates?(call)
              return false unless call.callee

              call.callee.body.after.sub_code_blocks[:body]&.before.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode)
            end

            # These nodes call initialize of the object that they create.
            def creates_receiver?(call)
              call.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode) ||
                call.is_a?(Compiler::ASTIR::BareRubyAST::RaiseExceptionNode)
            end

            def self_variable(node)
              scope = node.parent
              until scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) && (scope.variables.after in { name: :self })
                scope = scope.parent
                scope = scope.body.after if scope.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              end
              scope.variables.after
            end

            # A literal refers to its environment and to the environments around that one, so whatever refers to the
            # literal also refers to them and to the variables in them.
            def find_captors
              @literals.each do |literal|
                environment = literal.environment
                while environment
                  [environment, *environment.variables].each { (@captors[it] ||= []) << literal }
                  environment = environment.outer
                end
              end
            end

            def block_variables(method)
              parameter = method.block_parameter.after
              parameter.terminal? ? [] : [parameter.variable]
            end

            def parameter_variables(method)
              variables = []
              [method.positional_parameters, method.keyword_parameters].each do |terminal|
                parameter = terminal.after
                until parameter.terminal?
                  variables << parameter.variable
                  parameter = parameter.after
                end
              end
              variables
            end

            # The first search follows a block or a lambda only where it goes itself. The second one also follows it to
            # the values of its calls.
            def find_flows
              repeat_flows
              @closure_flows = [@reaching, @stored, @earlier_stores].map { |table| table.transform_values(&:dup) }
              @called = true
              repeat_flows
              find_used_results
            end

            # An object stored in a container is read wherever the container is read, so a value also flows to every
            # source that the container can come from. The search repeats until no source reaches more.
            def repeat_flows
              loop do
                size = flows_size
                @earlier_containers.clear
                @sources.each { find_flow(it) }
                @calls.each { @permanent[it] = true if gives_permanent?(it) }
                find_earlier_stores
                find_raises_again
                find_permanent_exceptions
                break if flows_size == size
              end
            end

            def find_flow(source)
              _, reached, containers, @raised[source] = flow([source], [])
              @source_flows[source] = [reached, containers]
              @stored[source] = kept_outside(definition(source), reached, containers)
              carriers = reached.keys + earlier_flow(source).keys
              carriers.each { (@reaching[it] ||= {}.compare_by_identity)[source] = true }
            end

            # Where the object of the source goes from what kept it before the source gave it.
            def earlier_flow(source)
              earlier = @earlier_stores.fetch(source, {}).keys
              _, reached, stored = flow([], earlier.map { |created, keeper| keeping_container(keeper, created) })
              kept_outside(definition(source), reached, stored)
              reached
            end

            # A method can store an object before it gives the object to its caller as a value or as an exception. The
            # caller does not see that store, so what the caller stores in the object also goes to the keepers here.
            def find_earlier_stores
              @raised.each { |source, exceptions| add_thrown_stores(source, exceptions.keys) }
              @calls.each do |call|
                methods_called(call).reject { it.equal?(call) }.each do |method|
                  add_given_stores(call, method)
                  add_rescued_stores(call, method)
                end
              end
            end

            def add_thrown_stores(source, exceptions)
              method = definition(source)
              return if method.nil? || exceptions.empty?

              stores = stores_of(source, method)
              add_stores(@thrown_stores, method, exceptions.product(stores).map(&:flatten))
            end

            def add_given_stores(call, method)
              return if creates_receiver?(call)

              @reaching.fetch(result(method), {}).each_key do |source|
                stores_of(source, method).each do |created, keeper|
                  add_earlier_stores(call, created, passed_values(call, method, keeper))
                end
              end
            end

            def add_rescued_stores(call, method)
              @thrown_stores.fetch(method, {}).to_a.each do |(exception, created, keeper), _|
                containers = passed_values(call, method, keeper)
                next if containers.empty?

                clauses, _, exceptions = throw_from(call, exception)
                _, reached, _, raised = flow(clauses, [])
                reached.each_key { add_earlier_stores(it, created, containers) if @clauses.key?(it) }
                add_passed_stores(call, exceptions | raised.keys, created, containers)
              end
            end

            def add_passed_stores(call, exceptions, created, containers)
              method = definition(call)
              return if method.nil?

              stores = exceptions.product([created], keepers_of(method, created, containers))
              add_stores(@thrown_stores, method, stores)
            end

            def add_earlier_stores(source, created, containers)
              add_stores(@earlier_stores, source, containers.map { [created, it] })
            end

            def add_stores(table, node, stores)
              (table[node] ||= {}).merge!(stores.to_h { [it, true] })
            end

            def stores_of(source, method)
              return [] if given_by_caller?(source)

              stores = kept_outside(method, *@source_flows.fetch(source)).keys.map { [source, it] }
              @earlier_stores.fetch(source, {}).keys.group_by(&:first).each do |created, earlier|
                stores.concat([created].product(keepers_of(method, created, earlier.map(&:last))))
              end
              stores
            end

            # The caller follows self and the arguments itself.
            def given_by_caller?(source)
              source.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode) && !@clauses.key?(source)
            end

            def keepers_of(definition, created, containers)
              _, reached, stored = flow([], containers.map { keeping_container(it, created) })
              kept_outside(definition, reached, stored).keys
            end

            # A container is a node or a variable that a store goes to, with the objects that take the stored value. A
            # method can store a value in an object that its argument only leads to, so the caller cannot tell those
            # objects from the argument.
            def container(node, objects) = [node, @references.objects_among(node, objects)]

            def whole_container(node) = [node, @references.referred_objects(node)]

            # What kept the created object before a method gave it.
            def keeping_container(keeper, created) = container(keeper, @references.referred_objects(created))

            def escapes_size = tables_size(@escapes) + stores_size(@escaped_stores)

            def tables_size(*tables) = tables.sum { |table| table.each_value.sum(&:size) }

            def stores_size(table) = table.each_value.sum { objects_size(it) }

            def objects_size(stores) = stores.each_value.sum { it.size + 1 }

            # The stores of a value are what keeps the value, each with the objects that take the value there.
            def add_objects(stores, added)
              added.each { |keeper, objects| stores[keeper] = stores.fetch(keeper, []) | objects }
            end

            # What keeps a value of the definition after a run of it. Whatever can call a block or a lambda refers to
            # it, but has no name for the variables outside it, so those become one key.
            def kept_outside(definition, reached, stored)
              return stored unless literal?(definition)

              stores, kept = stored.partition { |keeper, _| outside?(keeper, definition) }
              escapes = reached.keys.reject { inside?(it, definition) }
              add_escapes(definition, escapes, stores)
              kept << [CLOSURE, []] unless escapes.empty? && stores.empty?
              kept.to_h.compare_by_identity
            end

            def add_escapes(definition, escapes, stores)
              (@escapes[definition] ||= {}.compare_by_identity).merge!(escapes.to_h { [it, true] })
              add_objects(@escaped_stores[definition] ||= {}.compare_by_identity, stores)
            end

            def outside?(keeper, definition)
              !keeper.equal?(@root) && !keeper.equal?(CLOSURE) && !inside?(keeper, definition)
            end

            # Something uses the value of a block or a lambda when it uses the value of a node that calls it.
            def find_used_results
              loop do
                size = @used.size
                @calls.each { |call| methods_called(call).each { @used[result(it)] = true } if used?(call) }
                break if @used.size == size
              end
            end

            def used?(call)
              return false unless gives_return_value?(call)

              positions, reached, stored = flow([call], [])
              positions.any? || stored.any? || reached.each_key.any? { @used.key?(it) }
            end

            def flows_size
              tables = [@reaching, @raised, @earlier_stores, @thrown_stores]
              [@permanent, @raising_again].sum(&:size) + tables_size(*tables) + stores_size(@stored) + escapes_size
            end

            def gives_permanent?(call)
              methods_called(call).any? { permanent_reaches?(result(it)) }
            end

            def permanent_reaches?(node) = @reaching.fetch(node, {}).each_key.any? { @permanent.key?(it) }

            # A method raises the exception that its caller handles when it has a raise without an argument outside its
            # rescue clauses. The caller can read what a clause around such a raise stores in the exception.
            def find_raises_again
              @handled.fetch(nil, []).each do |node|
                next unless raises_again?(node)

                definition = definition(node)
                @raising_again[definition] = true if definition
                keep_stored_objects(throw_from(node, nil).first)
              end
            end

            def raises_again?(node)
              return true if (node in Compiler::ASTIR::BareRubyAST::RaiseExceptionNode[exception_class: nil]) &&
                             node.arguments.after.terminal?

              methods_called(node).any? { @raising_again.key?(it) }
            end

            def handling_clause(node)
              until leaves_frame?(node) || node.parent.nil?
                name = node.sub_code_block_name
                node = node.parent
                return node if node.is_a?(Compiler::ASTIR::BareRubyAST::RescueNode) && name == :statements
              end
            end

            # The tree does not tell which method raised the exception of a clause, so every clause of the class of an
            # exception that is read until the program ends can take it.
            def find_permanent_exceptions
              types = permanent_exceptions.map { exception_type(it) }
              clauses = @clauses.values.flatten
              keep_stored_objects(clauses.select { types.include?(nil) || types.include?(it.exception_class) })
            end

            # What raises an object that lasts until the program ends. A method that takes the object can raise it too.
            def permanent_exceptions
              thrown = @raised.select { |source, _| @permanent.key?(source) }.values.flat_map(&:keys)
              @raises.select { permanent_reaches?(it) } + thrown.reject { it.equal?(@root) }
            end

            def keep_stored_objects(clauses)
              clauses.filter_map(&:variable).each { @permanent[it] = true }
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one loop follows the values until they reach no new node
            def flow(values, containers, exceptions = [], clause = nil)
              positions = []
              reached = {}.compare_by_identity
              stored = {}.compare_by_identity
              values += store(containers, stored)
              until values.empty?
                carrier = values.shift
                next if reached.key?(carrier) || !carries?(carrier, clause)

                reached[carrier] = true
                read, carriers, containers, raised = destinations(carrier)
                containers.reject! { |container, _| reads_exception?(container, clause) } if clause
                positions.concat(read)
                values.concat(carriers, store(containers, stored))
                exceptions += raised
              end
              [positions, reached, stored, exceptions.to_h { [it, []] }.compare_by_identity]
            end

            # Records what keeps a value stored in the containers, and gives what the containers can come from.
            def store(containers, stored)
              with_earlier_containers(containers).flat_map do |node, objects|
                sources = container_sources(node, objects)
                literals = sources.select { literal?(it) }
                keepers, values = kept_values(sources.product([objects]) + stores_outside(literals))
                add_objects(stored, keepers)
                values + literals.flat_map { @escapes.fetch(it, {}).keys }
              end
            end

            def stores_outside(literals) = literals.flat_map { @escaped_stores.fetch(it, {}).to_a }

            # The containers and what kept them before their sources gave them.
            def with_earlier_containers(containers)
              found = {}.compare_by_identity
              until containers.empty?
                (node, objects), *containers = containers
                added = objects - found.fetch(node, [])
                next if found.key?(node) && added.empty?

                add_objects(found, [[node, added]])
                containers += (@earlier_containers[node] ||= {})[added] ||= earlier_containers(node, added)
              end
              found.to_a
            end

            # A call can give an object that only keeps the stored one, so only a stored object that leads to what takes
            # the value counts.
            def earlier_containers(node, objects)
              stores = container_sources(node, objects).flat_map { @earlier_stores.fetch(it, {}).keys }
              stores.uniq.select { |created, _| @references.leads_to?(created, objects) }
                    .map { |_, keeper| container(keeper, objects) }
            end

            def kept_values(stores)
              permanent, others = stores.partition { |source, _| source.equal?(@root) || @permanent.key?(source) }
              keepers = others.select { |source, _| keeps?(source) }
              keepers << [@root, []] if permanent.any?
              [keepers, others.map(&:first) + permanent.map(&:first).reject { it.equal?(@root) }]
            end

            # A value that only the container keeps also reaches the reads of the container, but the stored value goes
            # to it only when it leads to an object that takes the stored value.
            def container_sources(node, objects)
              sources = @reaching.fetch(node, {}).keys
              return [node, *sources] if node.equal?(@root)

              [node, *sources.select { |source| referring?(source) && @references.leads_to?(source, objects) }]
            end

            def referring?(node)
              !node.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode) || node.type.nil? ||
                ObjectReferences.reference?(node.type)
            end

            def carries?(node, clause)
              return false unless gives_reference?(node)

              clause.nil? || followed?(node, clause)
            end

            # The type of an EmbeddedStatementsNode is the type of its statements, and the value of to_s is a String.
            def gives_reference?(node)
              return true if node.is_a?(Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode)

              !(node in { type: Symbol => type }) || ObjectReferences.reference?(type)
            end

            # The handling of an exception ends with the rescue clause and its ensure clause, so nothing may use the
            # exception later. An exception that is raised again starts another handling.
            def check_exports
              @clauses.values.flatten.each { check_clause(it) }
            end

            def check_clause(clause)
              stale = stale_read(clause)
              fail_export(clause, stale.span.start_line) if stale
              @reads.fetch(clause.variable, []).each do |read|
                next unless followed?(read, clause)

                line = inside?(read, clause) ? exporting_line(read, clause) : read.span.start_line
                fail_export(clause, line) if line
              end
            end

            # InferTypes gives every rescue clause its own variable, so these reads are of another variable of the same
            # name. When the begin runs again, its ensure clause reads the exception of an earlier round. A rescue
            # clause around the begin reads the exception after the begin.
            def stale_read(clause)
              reads = @reads.values.flatten.grep(Compiler::ASTIR::BareRubyAST::LocalVariableReadNode)
              reads.find do |read|
                read.variable.name == clause.variable.name &&
                  (reads_in_ensure?(read, clause) || reads_in_outer_clause?(read, clause))
              end
            end

            def reads_in_ensure?(read, clause)
              in_ensure_clause?(read, clause.parent) && reads_earlier_round?(read, clause)
            end

            def reads_in_outer_clause?(read, clause)
              outer = read.variable.parent
              return false if !outer.is_a?(Compiler::ASTIR::BareRubyAST::RescueNode) || outer.equal?(clause)

              inside?(clause, outer) && ObjectReferences.reference?(read.type) && runs_after?(read, clause)
            end

            def in_ensure_clause?(node, begin_node)
              node = node.parent until node.nil? || node.parent.equal?(begin_node)
              !node.nil? && node.sub_code_block_name == :ensure_clause
            end

            # A variable keeps its value from the round before unless the round assigns it first.
            def reads_earlier_round?(read, clause)
              repeating_nodes(clause).any? do |node|
                inside?(read, node) && !inside?(read.variable, node) && !assigned_before?(read, node)
              end
            end

            def assigned_before?(read, repeating_node)
              node = read
              until node.equal?(repeating_node)
                previous = node.before
                until previous.terminal?
                  return true if assigns?(previous, read.variable)

                  previous = previous.before
                end
                node = node.parent
              end
              false
            end

            def assigns?(node, variable)
              node.is_a?(Compiler::ASTIR::BareRubyAST::WriteNode) &&
                node.target.after.is_a?(Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode) &&
                node.target.after.variable.equal?(variable)
            end

            # The line is the first use after the clause. An object that the program made before the clause and that the
            # clause stores the exception in is not such a use, so then the line is the read in the clause.
            def exporting_line(read, clause)
              flows = exporting_flows(read, clause)
              users = flows.flat_map { |flow| users_after(flow, clause) }
              return if users.empty? && flows.all? { |_, _, stored| stored.empty? }

              later = users.select { it.is_a?(Compiler::ASTIR::BareRubyAST::LocalVariableReadNode) || follows?(it, clause) }
              (later.min_by { @order.fetch(it) } || read).span.start_line
            end

            def users_after(flow, clause)
              positions, reached = flow
              [*positions, *reached.keys].select { uses_later?(it, clause) }
            end

            # A block or a lambda that reads the exception takes it along. Its calls give the exception only when its
            # value does.
            def exporting_flows(read, clause)
              flows = [flow([read], [], [], clause)]
              literal = definition(read)
              while inside?(literal, clause)
                called = flows.last.fetch(1).key?(result(literal))
                flows << (called ? flow([literal], [], [], clause) : closure_flow(literal, clause))
                literal = definition(literal)
              end
              flows
            end

            def closure_flow(literal, clause)
              tables = [@reaching, @stored, @earlier_stores, @earlier_containers]
              @reaching, @stored, @earlier_stores = @closure_flows
              @earlier_containers = {}.compare_by_identity
              @called = false
              flow([literal], [], [], clause)
            ensure
              @reaching, @stored, @earlier_stores, @earlier_containers = tables
              @called = true
            end

            def fail_export(clause, line)
              handled = "the exception rescued at line #{clause.span.start_line}"
              raise Compiler::Error, "#{clause.span.path}:#{line}: #{handled} is used after its rescue clause"
            end

            def uses_later?(node, clause)
              return reads_earlier_exception?(node, clause) if inside?(node, clause)
              return false if PASSING_NODES.include?(node.class)

              !node.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode) && followed?(node, clause)
            end

            def followed?(node, clause)
              case node
              when Compiler::ASTIR::BareRubyAST::RaiseExceptionNode, Compiler::ASTIR::BareRubyAST::RescueNode then false
              when Compiler::ASTIR::BareRubyAST::LocalVariableReadNode
                inside?(node, clause) ||
                  (ObjectReferences.reference?(node.type) && runs_after?(node, clause) &&
                   !reads_other_exception?(node, clause))
              else true
              end
            end

            def reads_earlier_exception?(node, clause)
              node.is_a?(Compiler::ASTIR::BareRubyAST::LocalVariableReadNode) &&
                ObjectReferences.reference?(node.type) && !reads_exception?(node, clause) &&
                reads_earlier_round?(node, clause)
            end

            # Two rescue clauses can take their exceptions in one variable.
            def reads_other_exception?(read, clause)
              @clauses.fetch(read.variable, []).any? { inside?(read, it) && !inside?(clause, it) }
            end

            def runs_after?(node, clause)
              reads_earlier_round?(node, clause) || (follows?(node, clause) && !inside?(node, clause.parent))
            end

            def follows?(node, clause) = @order.fetch(node) > @order.fetch(clause)

            # What a clause stores in its exception lives as long as the exception.
            def reads_exception?(node, clause)
              node.is_a?(Compiler::ASTIR::BareRubyAST::LocalVariableReadNode) && node.variable.equal?(clause.variable)
            end

            def repeating_nodes(clause)
              nodes = []
              node = clause.parent
              until node.nil? || node.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
                nodes << node if @retried.key?(node) || REPEATING_NODES.include?(node.class)
                node = node.parent
              end
              nodes
            end

            # The caller gives the region of the object that a NewInstanceNode creates, so the caller also gives the
            # regions of what the object stores. The variable of a rescue clause takes an exception that already exists.
            def keeps?(source)
              return false if @clauses.key?(source)

              source.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode) ||
                source.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode)
            end

            # rubocop:disable-next Metrics/MethodLength -- one case covers every node that a value reaches
            def destinations(carrier)
              case carrier
              when Compiler::ASTIR::BareRubyAST::MethodDefinitionNode, Compiler::ASTIR::BareRubyAST::ScopeNode
                [[], [], [], []]
              when Compiler::ASTIR::BareRubyAST::RaiseExceptionNode
                [[], *join([pass(carrier, nil), throw_from(carrier, carrier)])]
              # The clause stands for the exception that it takes, and its own value goes straight to the begin.
              when Compiler::ASTIR::BareRubyAST::RescueNode then clause_destinations(carrier)
              when Compiler::ASTIR::BareRubyAST::VariableDefinitionNode then variable_destinations(carrier)
              when Compiler::ASTIR::BareRubyAST::EnvironmentNode
                [ensured_nodes(carrier), @captors.fetch(carrier, []), [], []]
              when Compiler::ASTIR::BareRubyAST::NewInstanceNode
                read, carriers = value_destinations(carrier)
                [read, carriers, *pass(carrier, nil).drop(1)]
              else value_destinations(carrier)
              end
            end

            # The ensure clause after a rescue clause can read the variable of the rescue clause from its environment.
            def ensured_nodes(environment)
              clause = environment.parent
              clause.is_a?(Compiler::ASTIR::BareRubyAST::RescueNode) ? [clause.parent] : []
            end

            def variable_destinations(variable)
              reads = @reads.fetch(variable, [])
              calls, values = reads.partition do |read|
                read.is_a?(Compiler::ASTIR::BareRubyAST::CallNode) || read.is_a?(Compiler::ASTIR::BareRubyAST::SuperNode)
              end
              passed = calls.map { pass(it, nil) }
              passed += @clauses.fetch(variable, []).map { raise_again(it) }
              carriers = values + @captors.fetch(variable, []) + results(variable)
              [reads, *join([[carriers, [], []], *passed])]
            end

            # The value of a call of a closure can be anything that the closure captures.
            def results(variable)
              return [] unless @called

              @results.fetch(variable, []).select do |call|
                methods_called(call).any? { ObjectReferences.reference?(it.return_variable.type) }
              end
            end

            def clause_destinations(clause)
              [[clause.parent], *join([[[clause.variable].compact, [], []], raise_again(clause)])]
            end

            def raise_again(clause)
              join(@handled.fetch(clause, []).select { raises_again?(it) }.map { throw_from(it, clause) })
            end

            def join(destinations)
              destinations.reduce([[], [], []]) { |joined, each| joined.zip(each).map { |left, right| left + right } }
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every position of a value
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every position of a value
            def value_destinations(node)
              owner = node.parent
              name = node.sub_code_block_name
              return [[], [], [], []] unless node.after.terminal? || ELEMENT_CHAINS.include?(name)

              case [owner, name]
              in [Compiler::ASTIR::BareRubyAST::ScopeNode, :body]
                case owner.parent
                in Compiler::ASTIR::BareRubyAST::ClassNode | Compiler::ASTIR::BareRubyAST::ModuleNode |
                   Compiler::ASTIR::BareRubyAST::SingletonClassNode => definition
                  [[definition], [definition], [], []]
                in Compiler::ASTIR::BareRubyAST::MethodDefinitionNode | Compiler::ASTIR::BareRubyAST::BlockNode |
                   Compiler::ASTIR::BareRubyAST::LambdaNode => definition
                  [[], [result(definition)], [], []]
                else [[], [], [], []]
                end
              in [Compiler::ASTIR::BareRubyAST::ReturnNode[
                    target: Compiler::ASTIR::BareRubyAST::MethodDefinitionNode => method
                  ], _]
                [[], [method], [], []]
              in [
                Compiler::ASTIR::BareRubyAST::WhileNode | Compiler::ASTIR::BareRubyAST::UntilNode |
                  Compiler::ASTIR::BareRubyAST::ForNode, :statements
              ] | [
                Compiler::ASTIR::BareRubyAST::NextNode[
                  target: Compiler::ASTIR::BareRubyAST::WhileNode | Compiler::ASTIR::BareRubyAST::UntilNode |
                          Compiler::ASTIR::BareRubyAST::ForNode
                ], _
              ]
                [[], [], [], []]
              in [
                Compiler::ASTIR::BareRubyAST::NextNode | Compiler::ASTIR::BareRubyAST::ReturnNode |
                  Compiler::ASTIR::BareRubyAST::BreakNode, _
              ] if literal?(owner.target)
                literal_destinations(owner)
              in [_, :predicate | :conditions | :parts] then [[owner], [], [], []]
              in [Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode, _] then [[owner.parent], *pass(owner, nil)]
              in [Compiler::ASTIR::BareRubyAST::WhenNode, :statements] | [Compiler::ASTIR::BareRubyAST::RescueNode, _]
                [[owner.parent], [owner.parent], [], []]
              in [Compiler::ASTIR::BareRubyAST::BreakNode | Compiler::ASTIR::BareRubyAST::NextNode, _]
                [[owner.target], [owner.target], [], []]
              in [
                Compiler::ASTIR::BareRubyAST::WriteNode | Compiler::ASTIR::BareRubyAST::OrWriteNode |
                  Compiler::ASTIR::BareRubyAST::AndWriteNode, :value
              ]
                case owner.target.after
                in Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode[variable:]
                  [[owner], [owner, variable], [], []]
                in Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode
                  [[owner], [owner], [whole_container(self_variable(owner))], []]
                in Compiler::ASTIR::BareRubyAST::GlobalVariableTargetNode |
                   Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode |
                   Compiler::ASTIR::BareRubyAST::ConstantTargetNode
                  [[owner], [owner], [whole_container(@root)], []]
                else [[owner], [owner], [], []]
                end
              in [Compiler::ASTIR::BareRubyAST::ParameterNode, _] then [[], [owner.variable], [], []]
              in [Compiler::ASTIR::BareRubyAST::CallNode, :receiver] then [[owner], *pass(owner, nil)]
              in [Compiler::ASTIR::BareRubyAST::ArgumentNode, _] then [[owner.parent], *pass(owner.parent, owner)]
              in [Compiler::ASTIR::BareRubyAST::CallNode | Compiler::ASTIR::BareRubyAST::SuperNode |
                  Compiler::ASTIR::BareRubyAST::NewInstanceNode | Compiler::ASTIR::BareRubyAST::ProcCallNode, :block]
                [[owner], *pass(owner, node)]
              else [[owner], [owner], [], []]
              end
            end

            # A break from a block gives the value of the call that takes the block.
            def literal_destinations(jump)
              literal = jump.target
              broken = jump.is_a?(Compiler::ASTIR::BareRubyAST::BreakNode) &&
                       literal.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode)
              broken ? [[literal.parent], [literal.parent], [], []] : [[], [result(literal)], [], []]
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method covers every call that passes a value
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method covers every call that passes a value
            def pass(call, argument)
              methods =
                case call
                in Compiler::ASTIR::BareRubyAST::YieldNode | Compiler::ASTIR::BareRubyAST::ProcCallNode
                  literals = methods_called(call)
                  return [[call], [], []] if literals.empty?

                  literals
                in Compiler::ASTIR::BareRubyAST::CallNode | Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode
                  [call.callee, call.nil_callee]
                in Compiler::ASTIR::BareRubyAST::SuperNode | Compiler::ASTIR::BareRubyAST::NewInstanceNode |
                   Compiler::ASTIR::BareRubyAST::FailureNode |
                   Compiler::ASTIR::BareRubyAST::RaiseExceptionNode[exception_class: Symbol]
                  [call.callee]
                in Compiler::ASTIR::BareRubyAST::PrimitiveCallNode[name: :array_store]
                  return [[call], [whole_container(self_variable(call))], []]
                else return [[call], [], []]
                end
              returned = false
              containers = []
              exceptions = []
              methods.compact.each do |method|
                returned ||= gives_block?(method, argument)
                next if method.body.after.terminal?

                gives_reference = ObjectReferences.reference?(method.return_variable.type)
                passed_variables(call, method, argument).each do |variable|
                  returned ||= gives_reference && @reaching.fetch(result(method), {}).key?(variable)
                  containers.concat(passed_containers(call, method, @stored.fetch(variable, {})))
                  exceptions.concat(@raised.fetch(variable, {}).keys)
                end
              end
              if call in Compiler::ASTIR::BareRubyAST::CallNode[attribute_write: true]
                returned = argument&.after&.terminal?
              end
              returned = false if creates_receiver?(call)
              join([[returned ? [call] : [], containers, []], throw_each(call, exceptions)])
            end

            def gives_block?(method, argument)
              return false if argument.nil? || argument.is_a?(Compiler::ASTIR::BareRubyAST::ArgumentNode)

              method in { kind: :builtin_def, name: :proc | :lambda }
            end

            def passed_variables(call, method, argument)
              return [method.body.after.variables.after] unless argument
              return block_variables(method) unless argument.is_a?(Compiler::ASTIR::BareRubyAST::ArgumentNode)
              return [argument.parameter].compact if !literal?(method) && method.equal?(call.callee)

              # The tree keeps no parameter of nil_callee or of a literal for an argument, so the argument can be any
              # parameter.
              parameter_variables(method)
            end

            def passed_containers(call, method, stores)
              stores.flat_map do |keeper, objects|
                passed_values(call, method, keeper).map { container(it, objects) }
              end
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method finds the receiver and the arguments of every call
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method finds the receiver and the arguments of every call
            def passed_values(call, method, variable)
              return [@root] if variable.equal?(@root)
              return [closure(call)] if variable.equal?(CLOSURE)
              return [] unless variable.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)

              if !literal?(method) && variable.equal?(method.body.after.variables.after)
                return [call] if creates_receiver?(call)

                return [receiver(call) || self_variable(call)]
              end
              return block_values(call) if block_variables(method).any? { it.equal?(variable) }
              # An interpolated string calls to_s without arguments, and a FailureNode takes none.
              return [] unless call.sub_code_blocks.key?(:arguments)

              values = []
              argument = call.arguments.after
              until argument.terminal?
                values << argument.value.before if literal?(method) || !method.equal?(call.callee) ||
                                                   argument.parameter.equal?(variable)
                argument = argument.after
              end
              values
            end

            def block_values(call)
              return [] unless call.sub_code_blocks.key?(:block)

              call.block.after.terminal? ? [] : [call.block.before]
            end

            # Follows an exception outward from the node to the rescue clauses that take it. The exception is the node
            # that raises it, the clause that raises it again, or nil when a caller handles it.
            def throw_from(node, exception)
              type = exception_type(exception)
              clauses = []
              until node.parent.nil?
                taking = clauses_taking(node, type)
                clauses.concat(taking)
                return [clauses, [], []] if type && taking.any?

                return [clauses, [], [exception]] if leaves_frame?(node.parent)

                node = node.parent
              end
              [clauses, [], [@root]]
            end

            def throw_each(call, exceptions) = join(exceptions.map { throw_from(call, it) })

            # A raise that takes an object gives the type of the object. The type is nil when the tree does not tell it.
            def exception_type(exception)
              return if exception.nil?
              return exception.exception_class if exception.exception_class

              case exception.arguments.after.value.before
              in { type: Symbol => type } then type.name.delete_suffix("?").to_sym
              else nil
              end
            end

            # InferTypes gives a class to every clause that an exception can reach. An exception of an unknown class can
            # reach all of them.
            def clauses_taking(node, type)
              begin_node = node.parent
              return [] unless begin_node.is_a?(Compiler::ASTIR::BareRubyAST::BeginNode)
              return [] unless node.sub_code_block_name == :statements

              clauses = []
              clause = begin_node.rescue_clauses.after
              until clause.terminal?
                clauses << clause if clause.exception_class && [nil, clause.exception_class].include?(type)
                clause = clause.after
              end
              clauses
            end

            def leaves_frame?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode) ||
                node.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode) || node.is_a?(Compiler::ASTIR::BareRubyAST::LambdaNode)
            end

            def innermost_chain(nodes) = nodes.map { enclosing_chains(it) }.reduce(:&).first

            def enclosing_chains(node)
              terminals = []
              until node.parent.nil?
                terminals << node.parent.sub_code_blocks.fetch(node.sub_code_block_name)
                node = node.parent
                next unless method_parameter?(node)

                # The default value of a parameter is evaluated before the first statement of the method.
                node = node.parent.body.after
                terminals.replace([node.body])
              end
              terminals
            end

            def method_parameter?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::ParameterNode) &&
                node.parent.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
            end

            def add_created_region(method)
              new_instance = method.body.after.body.before
              return if new_instance.region

              # Not the type of the value of new, which is never when initialize never returns.
              type = self_variable(new_instance).type[/\A#<Class:(.+)>\z/, 1].to_sym
              new_instance.region = make_region(new_instance.span, type)
              @created[new_instance.region] = new_instance
              @takers[new_instance.region] = method
            end

            def add_environment_region(environment)
              region = make_region(environment.span, :"Environment{#{environment.number}}")
              @created[region] = environment
              @takers[region] = environment
            end

            def add_literal_region(literal, type)
              @calls << literal
              region = make_region(literal.span, type)
              @created[region] = literal
              @takers[region] = literal
            end

            def add_raised_region(raise_node)
              @calls << raise_node
              region = make_region(raise_node.span, raise_node.exception_class)
              @created[region] = raise_node
              @takers[region] = raise_node
            end

            def make_region(span, type)
              region = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span:, name: nil)
              region.type = type
              region
            end

            # A path that uses one region twice would put two objects in it, so each of those uses has a region in the
            # method, and the method moves the objects to its caller. A moved region changes what the callers pass, so
            # the search starts again until no path uses a region twice.
            def pass_regions
              created = created_regions
              loop do
                [@taken, @moved, @passed].each(&:clear)
                created.each { |region, stored| take_created_region(region, stored) }
                find_passed_regions
                repeated = repeated_regions
                repeated.each { repeat_region(it) }
                break if [repeated, find_holders, find_moved_captures].all?(&:empty?)
              end
            end

            def created_regions
              @created.reject { |_, node| raised_only?(node) }.transform_values { stored_in(it) }
            end

            # The handling of an exception gives its region back unless initialize stores the exception outside itself.
            def raised_only?(node)
              return false unless creates_exception?(node)

              _, containers = pass(node, nil)
              containers.all? { |container, _| container.equal?(node) }
            end

            # Only new can store the object before it returns it.
            def stored_in(node)
              return {}.compare_by_identity if takes_own_region?(node)

              flow([node], []).last(2).reduce(:merge)
            end

            # A loop can create an object while places still refer to the ones that it created before, so the call has
            # one region more than those places. The number changes what the callers pass, as a moved region does.
            def find_holders
              found = (@calls - @unbounded.keys).to_h { [it, holders(it)] }.compare_by_identity
              found.select! { |call, holders| holders.nil? || holders.size > @holders.fetch(call, []).size }
              found.each { |call, holders| holders ? @holders[call] = holders : @unbounded[call] = true }
            end

            # An environment keeps its pointer to a region outside its literal when a caller moves the environment, and
            # the caller uses that region again. So the literal creates the object in its own frame and moves it.
            def find_moved_captures
              found = @calls.flat_map { |call| moved_captures(call).map { [call, it] } }
              found.each { |call, parameter| (@repeated[call] ||= {}.compare_by_identity)[parameter] = true }
            end

            def moved_captures(call)
              captured = @passed.fetch(call, {}).select do |parameter, _regions|
                crossed_literals(call, parameter, region_flow(call, parameter)).any?
              end
              captured.select { |_, regions| regions.any? { moved_by_caller?(it, {}.compare_by_identity) } }.keys
            end

            # Whether a caller that passes the region, or a caller of that one, moves the object out of it.
            def moved_by_caller?(region, visited)
              return false if visited.key?(region)

              visited[region] = true
              method = @takers.fetch(region)
              @calls.any? do |call|
                next false unless methods_called(call).any? { it.equal?(method) }

                moved_region?(call, region) || @passed.dig(call, region).to_a.any? { moved_by_caller?(it, visited) }
              end
            end

            def moved_region?(call, parameter) = @unbounded.key?(call) || @repeated.dig(call, parameter)

            # The result is nil when no fixed number of regions is enough, or when the node has no list of places.
            def holders(call)
              flows = []
              each_region(call) { flows << [it, region_flow(call, it)] }
              flows.select! { |parameter, flow| kept_by_run?(call, parameter, flow) }
              return flows if flows.empty?
              return if creates_receiver?(call)

              places = flows.map { |parameter, flow| places_of(call, parameter, flow) }
              listed_places(call, flows, places.flatten(1).uniq) unless places.include?(nil)
            end

            def listed_places(call, flows, places)
              return places if places.empty?

              places if lists_places?(call) && flows.none? { passes_to_recursion?(call, *it) }
            end

            # Whether the call passes a region of the method around it to a method that can call that method again. The
            # method takes every region that the call chooses from, so a choice from several regions would need several
            # more for each of them.
            def passes_to_recursion?(call, parameter, flow)
              method = home(call, parameter, flow)
              _, reached, stored = flow
              outlives?(method, reached, stored) && calls_method?(@takers.fetch(parameter), method)
            end

            def lists_places?(call)
              !LITERALS.include?(call.class) && !call.is_a?(Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode)
            end

            def places_of(call, parameter, flow)
              _, reached, stored = flow
              crossed = crossed_literals(call, parameter, flow)
              return if separate_environments?(crossed, flow) || environment_in_use?(call, crossed)
              # The method that calls a literal has no name for a region outside it, so it cannot pass the bytes on.
              return if crossed.any? && parameter.type == :String

              lasting = crossed.to_h { [it, lasts?(it)] }.compare_by_identity
              @places.find(call, reached, stored, created_objects(call, parameter), lasting)
            end

            # A literal has no name for the variables in the environments of the other runs.
            def separate_environments?(crossed, flow)
              return false if crossed.empty?

              home = definition(crossed.last)
              keeping_environments(crossed, flow).any? do |environment|
                !definition(environment).equal?(home) || kept_by_loop?(environment, flow)
              end
            end

            # A run of a literal uses its environment until it ends, and no variable tells that to a run inside it.
            def environment_in_use?(call, crossed)
              call.is_a?(Compiler::ASTIR::BareRubyAST::EnvironmentNode) && crossed.any? { calls_method?(it, it) }
            end

            # The environments of the literals whose variables keep the object.
            def keeping_environments(crossed, flow)
              _, reached, stored = flow
              found = crossed.flat_map { environments_of(it) }.uniq
              found.select { |environment| environment.variables.any? { reached.key?(it) || stored.key?(it) } }
            end

            def environments_of(literal)
              environments = [literal.environment]
              environments << environments.last.outer while environments.last
              environments.compact
            end

            def lasts?(literal)
              return true unless literal.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode)

              _, reached, stored = flow([literal], [])
              stored.any? || reached.size > 1
            end

            # The literals around the call that the region is outside of. A variable that a literal captures keeps the
            # object after the run of the literal, so the region is where the variable is.
            def crossed_literals(call, parameter, flow)
              return [] if @unbounded.key?(call) || @repeated.dig(call, parameter)

              _, reached, stored = flow
              crossed = []
              literal = definition(call)
              while literal?(literal) && keeping_environments([literal], [nil, reached, stored]).any?
                crossed << literal
                literal = definition(literal)
              end
              crossed
            end

            def home(call, parameter, flow)
              crossed = crossed_literals(call, parameter, flow)
              definition(crossed.last || call)
            end

            def kept_by_run?(call, parameter, flow)
              crossed_literals(call, parameter, flow).any? || kept_by_loop?(call, flow)
            end

            def kept_by_loop?(call, flow)
              loop_node = @keepers.enclosing_loops(call).first
              return false unless loop_node

              positions, reached, stored = flow
              return true if stored.key?(@root) || outlives?(definition(call), reached, stored)

              terminal = reading_chain(call, positions, reached)
              enclosing_chains(loop_node).any? { it.equal?(terminal) }
            end

            # The nodes that create the objects that a method, a block, or a lambda moves to its caller.
            def moved_objects
              moved = {}.compare_by_identity
              @calls.each do |call|
                each_region(call) do |parameter|
                  created_objects(call, parameter).each { moved[it] = true } if moved_out?(call, parameter)
                end
              end
              moved
            end

            # The caller holds a String itself, but its bytes move.
            def moved_out?(call, parameter)
              return false unless moved_region?(call, parameter) || parameter.type == :String

              flow = region_flow(call, parameter)
              _, reached, stored = flow
              outlives?(home(call, parameter, flow), reached, stored)
            end

            # The calls of new whose objects the call puts in the region that it passes as the parameter.
            def created_objects(call, parameter, visited = {}.compare_by_identity)
              return [call] if @created.key?(parameter)
              return [] if visited.key?(parameter)

              visited[parameter] = true
              @givers.fetch(parameter).flat_map { |giver, given| created_objects(giver, given, visited) }
            end

            def take_created_region(region, stored)
              method = @takers.fetch(region)
              take_region(method, region)
              add_objects(@kept[region], stored)
              @kept[region][method] = []
            end

            # A region that a method takes adds a region to every call of the method, and the caller can take that one
            # from its own caller. The search repeats until no method takes or moves more.
            def find_passed_regions
              loop do
                size = regions_size
                @calls.each do |call|
                  each_region(call) { |parameter| keep_region(call, parameter) }
                  keep_received_region(call)
                end
                break if regions_size == size
              end
            end

            def regions_size
              @taken.each_value.sum { |parameters| parameters.sum { objects_size(@kept.fetch(it)) + 1 } } +
                @moved.each_value.sum { objects_size(it) + 1 } + escapes_size
            end

            def each_region(call, &)
              ([call] | methods_called(call)).each { |taker| @taken.fetch(taker, []).each(&) }
            end

            def repeated_regions
              passed_uses.filter_map do |region, uses|
                region if UseCounter.new(uses).maximum(@takers.fetch(region)) > 1
              end
            end

            # callee and nil_callee are never both called, so only the larger count of the two is a use.
            def passed_uses
              uses = {}.compare_by_identity
              @passed.each do |call, regions|
                callees_by_region(regions).each do |region, callees|
                  (uses[region] ||= {}.compare_by_identity)[call] = callees.tally.each_value.max
                end
              end
              uses
            end

            def callees_by_region(regions)
              callees = {}.compare_by_identity
              regions.each do |parameter, passed|
                passed.each { (callees[it] ||= []) << @takers.fetch(parameter) }
              end
              callees
            end

            def repeat_region(region)
              @passed.each do |call, regions|
                repeated = regions.select { |_, passed| passed.any? { it.equal?(region) } }
                repeated.each_key { (@repeated[call] ||= {}.compare_by_identity)[it] = true }
              end
            end

            def takes_own_region?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::EnvironmentNode) || LITERALS.include?(node.class) ||
                creates_exception?(node)
            end

            def creates_exception?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::RaiseExceptionNode) && !node.exception_class.nil?
            end

            def methods_called(call)
              return [call.callee].compact if call.is_a?(Compiler::ASTIR::BareRubyAST::RaiseExceptionNode)
              return [call] if takes_own_region?(call)
              return call.callees || [] if literal_call?(call)

              case call
              when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode
                [call.callee, call.nil_callee].compact
              else [call.callee].compact
              end
            end

            def keep_region(call, parameter)
              flow = region_flow(call, parameter)
              method = home(call, parameter, flow)
              _, reached, stored, raised = flow
              return unless outlives?(method, reached, stored)

              # The method around a loop gets the objects that the loop packs, and it moves them to its own caller.
              repeated = @unbounded.key?(call) || @repeated.dig(call, parameter)
              regions = passed_regions(call, method, parameter, flow) unless repeated
              keepers = repeated ? [moved_keepers(method)] : regions.map { @kept.fetch(it) }
              keepers.each { keep(it, method, reached, stored, raised) }
            end

            def keep_received_region(call)
              method = definition(call)
              return unless receives?(call)

              _, reached, stored, raised = received_flow(call)
              keep(moved_keepers(method), method, reached, stored, raised) if outlives?(method, reached, stored)
            end

            def outlives?(method, reached, stored)
              !method.nil? && (returned?(method, reached) || kept_outside(method, reached, stored).any?)
            end

            # The value of a block or a lambda that nothing uses keeps no object.
            def returned?(method, reached)
              reached.key?(result(method)) && (!literal?(method) || @used.key?(result(method)))
            end

            def moved_keepers(method) = @moved[method] ||= {}.compare_by_identity

            def keep(keepers, method, reached, stored, raised)
              [kept_outside(method, reached, stored), raised].each { add_objects(keepers, it) }
              keepers[method] = [] if returned?(method, reached)
            end

            def receives?(call) = methods_called(call).any? { @moved.key?(it) }

            def enclosing_method(node)
              node = node.parent until node.nil? || node.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              node
            end

            def region_flow(call, parameter) = kept_flow(call, { @takers.fetch(parameter) => @kept.fetch(parameter) })

            def received_flow(call) = kept_flow(call, @moved.slice(*methods_called(call)))

            def kept_flow(call, kept)
              destinations = kept_destinations(call, kept)
              positions, reached, stored, raised = flow(*destinations)
              aliases(call, stored.keys | destinations.fetch(1).map(&:first)).each { reached[it] = true }
              [positions, reached, stored, raised]
            end

            def kept_destinations(call, kept)
              containers = kept.flat_map { |method, keepers| passed_containers(call, method, keepers) }
              gives_object = gives_return_value?(call) || kept.key?(call)
              returned = gives_object && kept.any? { |method, keepers| keepers.key?(method) }
              raised = kept.each_value.flat_map { exceptions_among(it.keys) }
              join([[returned ? [call] : [], containers, []], throw_each(call, raised)])
            end

            # A variable can take the object from what keeps it by a way that the flow does not follow, such as another
            # read of a global variable or another parameter that refers to the same container.
            def aliases(call, holders)
              return [] if holders.empty?

              @variables.fetch(enclosing_method(call), []).select { @references.shares?(it, holders) }
            end

            def exceptions_among(keepers)
              keepers.select do |keeper|
                keeper.is_a?(Compiler::ASTIR::BareRubyAST::RaiseExceptionNode) ||
                  keeper.is_a?(Compiler::ASTIR::BareRubyAST::RescueNode)
              end
            end

            def gives_return_value?(call)
              case call
              in Compiler::ASTIR::BareRubyAST::NewInstanceNode |
                 Compiler::ASTIR::BareRubyAST::RaiseExceptionNode | Compiler::ASTIR::BareRubyAST::FailureNode |
                 Compiler::ASTIR::BareRubyAST::CallNode[attribute_write: true]
                false
              else true
              end
            end

            # A recursive call passes a region that the method around it already takes, because a new region for every
            # call would add region parameters without end.
            def passed_regions(call, method, parameter, flow)
              regions = added_regions(call, method, parameter, region_count(call, parameter, flow))
              regions.each do |region|
                take_region(method, region)
                give_region(call, parameter, region)
              end
              (@passed[call] ||= {}.compare_by_identity)[parameter] = regions
            end

            def added_regions(call, method, parameter, count)
              added = (@added[call] ||= {}.compare_by_identity)
              regions = added[parameter] ||=
                [origin_region(method, parameter) || shared_region(method, parameter)].compact
              regions << add_region(call, method, parameter) until regions.size >= count
              regions.first(count)
            end

            # A caller passes a free region to every run of a method, a block, or a lambda, so only an object that a
            # loop or a captured variable keeps needs several regions.
            def region_count(call, parameter, flow)
              kept_by_run?(call, parameter, flow) ? @holders.fetch(call, []).size + 1 : 1
            end

            def give_region(call, parameter, region)
              givers = (@givers[region] ||= [])
              given = givers.any? { |giver, passed| giver.equal?(call) && passed.equal?(parameter) }
              givers << [call, parameter] unless given
            end

            def add_region(call, method, parameter)
              region = make_region(call.span, parameter.type)
              @takers[region] = method
              @origins[region] = parameter
              region
            end

            def take_region(method, region)
              taken = (@taken[method] ||= [])
              return if taken.any? { it.equal?(region) }

              taken << region
              @kept[region] = {}.compare_by_identity
            end

            # Every call of new puts its own object in the region it takes for it, so what initialize creates needs
            # another region.
            def origin_region(method, parameter)
              until parameter.nil? || (@takers.fetch(parameter).equal?(method) && !@created.key?(parameter))
                parameter = @origins[parameter]
              end
              parameter
            end

            # The calls of one recursion pass one region, so a method that takes one of two branches needs only one.
            def shared_region(method, parameter)
              return unless calls_method?(@takers.fetch(parameter), method)

              shared = @origins.find { |added, origin| origin.equal?(parameter) && @takers.fetch(added).equal?(method) }
              shared&.first
            end

            def calls_method?(caller, method)
              visited = {}.compare_by_identity
              callers = [caller]
              until callers.empty?
                current = callers.shift
                next if visited.key?(current)

                visited[current] = true
                callers.concat(@callees.fetch(current, []))
                return true if callers.any? { it.equal?(method) }
              end
              false
            end

            def place_regions(call)
              place_created_exception(call) if creates_exception?(call) && !@taken.key?(call)
              each_region(call) do |parameter|
                regions = @passed.dig(call, parameter) || declare_regions(call, parameter)
                pass_regions_to(call, parameter, regions)
                find_loops_around(call, parameter, regions)
              end
              place_holders(call)
              call.received_region = pack_region(call, nil, received_flow(call)) if receives?(call)
            end

            # The callee creates the exception only to raise it, so the region is not a region parameter of the method.
            def place_created_exception(raise_node)
              raise_node.region = exception_region(raise_node, raise_node.exception_class)
              insert_region(innermost_chain([raise_node]), raise_node.region)
            end

            def pass_regions_to(call, parameter, regions)
              capture_regions(call, parameter, regions)
              return call.regions = regions if call.is_a?(Compiler::ASTIR::BareRubyAST::EnvironmentNode)
              return call.region = regions.first if @takers.fetch(parameter).equal?(call)

              regions.each { call.region_arguments.insert_before(region_argument(call, parameter, it)) }
            end

            # A literal finds a region outside it in the environment that keeps the variables for the object.
            def capture_regions(call, parameter, regions)
              flow = region_flow(call, parameter)
              crossed = crossed_literals(call, parameter, flow)
              return if crossed.empty?

              variables = keeping_environments(crossed, flow).first.variables
              variables.concat(regions.reject { |region| variables.any? { it.equal?(region) } })
            end

            def place_holders(call)
              return if @unbounded.key?(call)

              @holders.fetch(call, []).each { call.region_holders.insert_before(@holder_builder.build(call.span, *it)) }
            end

            def region_argument(call, parameter, region)
              Compiler::ASTIR::BareRubyAST::RegionArgumentNode.new(span: call.span, parameter:, region:)
            end

            def declare_regions(call, parameter)
              flow = region_flow(call, parameter)
              return [pack_region(call, parameter.type, flow)] if @unbounded.key?(call)

              crossed = crossed_literals(call, parameter, flow)
              Array.new(region_count(call, parameter, flow)) { declare_region(call, parameter.type, flow, crossed) }
            end

            # At the end of every run, a loop packs the objects that the next run or the nodes after the loop can read,
            # so the region of each new object is in the body.
            def pack_region(node, type, flow)
              return declare_region(node, type, flow) unless kept_by_loop?(node, flow)

              loop_node = @keepers.enclosing_loops(node).first
              chain = chain_in(loop_node, node)
              region = region_in_loop(chain, node, type, flow)
              insert_region(chain, region)
              (@packed[loop_node] ||= []) << [region, flow]
              region
            end

            # An exception that leaves the run of a loop takes its object with it, as one that leaves a method does.
            def region_in_loop(chain, node, type, flow)
              _, reached = flow
              clauses = reached.keys.grep(Compiler::ASTIR::BareRubyAST::RescueNode)
              leaving = clauses.any? { |clause| enclosing_chains(clause).none? { it.equal?(chain) } }
              leaving ? exception_region(node, type) : region_in_frame(node, type, flow)
            end

            # A begin runs its statements and its rescue clauses at different times, so each of them has its own chain.
            def chain_in(owner, node)
              chains = enclosing_chains(node)
              chains = chains.take(chains.index { it.parent.equal?(owner) } + 1)
              chains.reject { CLAUSE_CHAINS.include?(it.sub_code_block_name) }.last
            end

            # The run that makes a string puts its bytes above what the runs before left even when its String is outside
            # the loop, so every loop between the two packs the bytes.
            def find_loops_around(call, parameter, regions)
              return unless parameter.type == :String

              flow = region_flow(call, parameter)
              regions.each do |region|
                loops = @keepers.enclosing_loops(call).reject { inside?(region, it) }
                loops.each { ((@strings[it] ||= {}.compare_by_identity)[region] ||= []) << flow }
              end
            end

            def pack_loops
              pack_objects(@packed.each_key.max_by { enclosing_chains(it).size }) until @packed.empty?
              @strings.each do |loop_node, regions|
                @packing << loop_node
                regions.each { |region, flows| move_in_loop(loop_node, region, merged_flow(flows)) }
              end
            end

            # A loop packs its objects in a region outside it, and a loop around it can pack that region again.
            def pack_objects(loop_node)
              packed = @packed.delete(loop_node)
              @packing << loop_node
              flow = merged_flow(packed.map(&:last))
              loop_node.received_region = pack_region(loop_node, nil, flow)
              packed.unshift([loop_node.received_region, flow])
              packed.each { |region, kept| move_in_loop(loop_node, region, kept) }
            end

            def merged_flow(flows)
              positions, *tables = flows.transpose
              [positions.flatten(1), *tables.map { |tables| tables.reduce(&:merge) }]
            end

            # The program lists the objects outside the frame that keep a moved one, so only the variables of the frame
            # that the next run or the nodes after the loop read lead to more of them.
            def move_in_loop(loop_node, region, flow)
              _, reached, stored = flow
              kept = frame_variables(loop_node, reached).select { used_after_run?(loop_node, it) }
              add_moved_region(loop_node, region, permanent_destinations(stored) | kept)
            end

            def frame_variables(node, reached)
              frame = @keepers.enclosing_frame(node)
              variables = reached.keys.grep(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)
              variables.select { @keepers.enclosing_frame(it).equal?(frame) }
            end

            def used_after_run?(loop_node, variable)
              read_after_run?(loop_node, variable) || referred_after_run?(loop_node, variable)
            end

            def read_after_run?(loop_node, variable)
              @keepers.order(loop_node).read_after_run?(loop_node, variable)
            end

            # The generated program does not follow a Proc to its environment, so the list also has the variables of the
            # environments that something can refer to after the run.
            def referred_after_run?(loop_node, variable)
              environment = @environments.find { |found| found.variables.any? { it.equal?(variable) } }
              return false unless environment && @keepers.order(loop_node).runs_after?(loop_node, environment)

              _, reached, stored, raised = flow([environment], [])
              return true if permanent?(stored, raised) || outlives?(definition(environment), reached, stored)

              raised.any? || frame_variables(loop_node, reached).any? { read_after_run?(loop_node, it) }
            end

            def permanent_destinations(stored) = stored.key?(@root) ? [@root] : []

            def declare_region(call, type, flow, crossed = [])
              _, reached, stored, raised = flow
              method = definition(crossed.last || call)
              return declare_in_method(method, call, type, flow) if outlives?(method, reached, stored)

              region = permanent?(stored, raised) ? make_region(call.span, type) : region_in_frame(call, type, flow)
              insert_region(region_chain(call, flow, crossed), region)
              region
            end

            def region_chain(call, flow, crossed)
              _, _, stored, raised = flow
              permanent?(stored, raised) ? @root.programs : crossed_chain(call, flow, crossed)
            end

            def declare_in_method(method, call, type, flow)
              _, _, stored = flow
              region = region_in_frame(call, type, flow)
              insert_region(method.body.after.body, region)
              add_moved_region(method, region, permanent_destinations(stored))
              region
            end

            def crossed_chain(call, flow, crossed)
              positions, reached = flow
              positions += crossed + keeping_environments(crossed, flow)
              reading_chain(crossed.last || call, positions, reached)
            end

            def reading_chain(call, positions, reached)
              variables = reached.keys.grep(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)
              innermost_chain([call, *positions, *@keepers.loops(call, variables)])
            end

            # An exception can leave the frame while it keeps the object. The flow does not follow an object that a
            # method reads back from what lasts until the program ends.
            def region_in_frame(call, type, flow)
              _, _, stored, raised = flow
              leaving = !raised.empty? || (stored.key?(@root) && permanent_exceptions.any?)
              leaving ? exception_region(call, type) : make_region(call.span, type)
            end

            def permanent?(stored, raised) = stored.key?(@root) || raised.key?(@root)

            def exception_region(call, type)
              Compiler::ASTIR::BareRubyAST::ExceptionRegionNode.new(span: call.span, type:)
            end

            def insert_region(terminal, region)
              following = terminal.after
              while following.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode) ||
                    following.is_a?(Compiler::ASTIR::BareRubyAST::ExceptionRegionNode)
                following = following.after
              end
              following.insert_before(region)
            end

            def add_moved_region(owner, region, destinations)
              owner.moved_regions.insert_before(
                Compiler::ASTIR::BareRubyAST::MovedRegionNode.new(span: region.span, region:, destinations:)
              )
            end
          end
        end
      end
    end
  end
end
