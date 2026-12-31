# frozen_string_literal: true

require_relative "../../../pass"
require_relative "ended_jumps"
require_relative "node_roles"
require_relative "object_references"
require_relative "value_stores"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # ValueFlows stays one class because its searches follow a value through the same tables, and each of them
          # writes what the next one reads.
          class ValueFlows # rubocop:disable Metrics/ClassLength
            ELEMENT_CHAINS = %i[elements conditions rescue_clauses parts].freeze
            # Stands for every variable outside a block or a lambda that keeps an object from inside it.
            CLOSURE = :closure
            # The sources whose flow tells whether a call of a block or a lambda can give them. The others are the
            # exceptions and what lasts until the program ends, which every call can give.
            GIVEN_BY_FLOW = [
              AST::NewInstanceNode, AST::BlockNode, AST::LambdaNode, AST::ArrayNode, AST::RangeNode,
              AST::InterpolatedStringNode, AST::CallNode, AST::SuperNode, AST::YieldNode, AST::ProcCallNode,
              AST::VariableDefinitionNode
            ].freeze
            REPEATING_NODES = [AST::WhileNode, AST::UntilNode, AST::ForNode, AST::BlockNode, AST::LambdaNode].freeze
            # InferTypes copies a rescue clause for each class and an ensure clause for each way out of the statements.
            # A run of a begin evaluates at most one node of all these chains together.
            COPIED_CHAINS = %i[rescue_clauses ensure_clauses ensure_clause].freeze

            attr_reader :additions

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one line makes each table that the search fills
            def initialize(sites, running_raises, references)
              @root = sites.root
              @sites = sites
              @running_raises = running_raises
              @references = references
              @ended_jumps = EndedJumps.new(sites)
              @reaching = {}.compare_by_identity
              @stored = {}.compare_by_identity
              @source_flows = {}.compare_by_identity
              @earlier_stores = {}.compare_by_identity
              @thrown_stores = {}.compare_by_identity
              @earlier_containers = {}.compare_by_identity
              @permanent = sites.permanent.dup
              @raised = {}.compare_by_identity
              @raising_again = {}.compare_by_identity
              @escapes = {}.compare_by_identity
              @escaped_stores = {}.compare_by_identity
              @used = {}.compare_by_identity
              @destinations = {}.compare_by_identity
              @store_destinations = {}
              @keeper_flows = {}
              @closure_results_included = false
              @full_flows = nil
              @given = {}.compare_by_identity
              @given_positions = {}.compare_by_identity
              @additions = 0
            end

            # Follows a block or a lambda only where it goes itself.
            def find
              repeat_flows
              self
            end

            # Gives other flows that also follow a block or a lambda to the values of its calls. What they add to the
            # raised exceptions, to the escapes, and to what lasts until the program ends is also added to these flows.
            def find_with_closure_results
              flows = dup
              flows.include_closure_results
              @destinations.clear
              @store_destinations.clear
              flows
            end

            # Gives other flows that follow a block or a lambda to the values of its calls only from what a call of a
            # block or a lambda can give. The flows that receive this message follow all the others there too.
            def find_with_given_closure_results
              flows = dup
              flows.include_given_closure_results(self)
              flows
            end

            # A super hands on the block that the caller gives, which flows from the variable itself. A Proc that the
            # method assigns to the variable flows from its own literal, so it does not go to the super.
            def given_destinations(source)
              NodeRoles.join([[[source], [], []], *@sites.supers_of(source).map { pass(it, source) }])
            end

            # Whether the value of a call of a block or a lambda can be the object of the source, or lead to it.
            def closure_gives?(source)
              @given.key?(source) || !GIVEN_BY_FLOW.include?(source.class) || @sites.clauses.key?(source)
            end

            # Whether a value that reached the nodes can be the value of a call of a block or a lambda.
            def closure_gives_any?(reached)
              reached.each_key.any? { literal_result?(it) || @given_positions.key?(it) }
            end

            # A flow of an exception of a clause leaves out the reads that take another object.
            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one loop follows the values until they reach no new node
            def flow(values, containers, exceptions = [], clause = nil, other_reads = {})
              positions = []
              reached = {}.compare_by_identity
              stored = {}.compare_by_identity
              values += store(containers, stored)
              until values.empty?
                carrier = values.shift
                next if reached.key?(carrier) || !carries?(carrier, clause, other_reads)

                destinations = known_destinations(carrier)
                next unless destinations

                reached[carrier] = true
                read, carriers, containers, raised = destinations
                containers = containers.reject { |node, _| NodeRoles.reads_exception?(node, clause) } if clause
                positions.concat(read)
                values.concat(carriers, store(containers, stored))
                exceptions += raised
              end
              [positions, reached, stored, exceptions.to_h { [it, []] }.compare_by_identity]
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method covers every call that passes a value
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method covers every call that passes a value
            def pass(call, argument)
              methods =
                case call
                in AST::YieldNode | AST::ProcCallNode
                  literals = NodeRoles.methods_called(call)
                  return [[call], [], []] if literals.empty?

                  literals
                in AST::CallNode | AST::EmbeddedStatementsNode
                  [call.callee, call.nil_callee]
                in AST::SuperNode | AST::NewInstanceNode | AST::FailureNode |
                   AST::RaiseExceptionNode[exception_class: Symbol]
                  [call.callee]
                in AST::PrimitiveCallNode[name: :array_store]
                  return [[call], [whole_container(call.enclosing_self_variable)], []]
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
                  returned ||= gives_reference && @reaching.fetch(NodeRoles.result(method), {}).key?(variable)
                  containers.concat(passed_containers(call, method, @stored.fetch(variable, {})))
                  exceptions.concat(@raised.fetch(variable, {}).keys)
                end
              end
              if call in AST::CallNode[attribute_write: true]
                returned = argument&.after&.terminal?
              end
              returned = false if NodeRoles.creates_receiver?(call)
              NodeRoles.join([[returned ? [call] : [], containers, []], throw_each(call, exceptions)])
            end

            def passed_containers(call, method, stores)
              stores.flat_map do |keeper, objects|
                passed_values(call, method, keeper).map { container(it, objects) }
              end
            end

            def throw_each(call, exceptions) = NodeRoles.join(exceptions.map { throw_from(call, it) })

            # What keeps a value of the definition after a run of it. Whatever can call a block or a lambda refers to
            # it, but has no name for the variables outside it, so those become one key.
            def kept_outside(definition, nodes, stored)
              return stored unless definition&.block_literal?

              stores, kept = stored.partition { |keeper, _| outside?(keeper, definition) }
              add_escapes(definition, nodes, stores)
              escaped = @escapes.fetch(definition)
              kept << [CLOSURE, []] if stores.any? || nodes.any? { escaped.key?(it) }
              kept.to_h.compare_by_identity
            end

            # What raises an object that lasts until the program ends. A method that takes the object can raise it too.
            def permanent_exceptions
              thrown = @raised.select { |source, _| @permanent.key?(source) }.values.flat_map(&:keys)
              @sites.raises.select { permanent_reaches?(it) } + thrown.reject { it.equal?(@root) }
            end

            def followed?(node, clause)
              return false if NodeRoles.in_unused_clause?(node)

              case node
              when AST::RaiseExceptionNode, AST::RescueNode then false
              when AST::LocalVariableReadNode
                node.inside?(clause) ||
                  (ObjectReferences.reference?(node.type) && runs_after?(node, clause) &&
                   !reads_other_exception?(node, clause))
              else true
              end
            end

            # A variable keeps its value from the round before unless the round assigns it first.
            def reads_earlier_round?(read, clause)
              repeating_nodes(clause).any? do |node|
                read.inside?(node) && !read.variable.inside?(node) && !assigned_before?(read, node)
              end
            end

            def runs_after?(node, clause)
              reads_earlier_round?(node, clause) || follows?(node, clause)
            end

            # The node is after the clause in one run of the statements around both.
            def follows?(node, clause)
              @sites.order.fetch(node) > @sites.order.fetch(clause) && !in_other_copy?(node, clause)
            end

            def in_other_copy?(node, clause)
              branch = [clause, *clause.each_ancestor].find { node.inside?(it.parent) }
              COPIED_CHAINS.include?(branch.sub_code_block_name)
            end

            # Something uses the value that the definition gives.
            def used_result?(definition) = @used.key?(NodeRoles.result(definition))

            protected

            def include_closure_results
              tables = [@reaching, @stored, @earlier_stores]
              @reaching, @stored, @earlier_stores = tables.map { |table| table.transform_values(&:dup) }
              @earlier_containers = {}.compare_by_identity
              @destinations = {}.compare_by_identity
              @store_destinations = {}
              @closure_results_included = true
              repeat_flows
              find_used_results
            end

            # The tables that the flows only read stay the ones of the flows that follow every closure, which have
            # all that these flows could add to them.
            def include_given_closure_results(full_flows)
              @full_flows = full_flows
              @reaching, @stored, @raised, @source_flows = Array.new(4) { {}.compare_by_identity }
              @earlier_containers = {}.compare_by_identity
              @destinations = {}.compare_by_identity
              @store_destinations = {}
              @keeper_flows = {}
              @closure_results_included = false
              repeat_given_flows
            end

            private

            def repeat_given_flows
              loop do
                additions = @additions
                [@earlier_containers, @store_destinations].each(&:clear)
                @sites.sources.each { find_flow(it) }
                @sites.calls.each { give_through(it) }
                break if @additions == additions
              end
            end

            # An object stored in a container is read wherever the container is read, so a value also flows to every
            # source that the container can come from. The search repeats until no source reaches more.
            def repeat_flows
              loop do
                additions = @additions
                [@earlier_containers, @store_destinations].each(&:clear)
                @sites.sources.each { find_flow(it) }
                @sites.calls.each { add_key(@permanent, it) if gives_permanent?(it) }
                find_earlier_stores
                find_raises_again
                find_permanent_exceptions
                break if @additions == additions
              end
            end

            def find_flow(source)
              flows = flows_of(source)
              _, reached, containers, raised = flows.flow(*flows.given_destinations(source))
              replace_objects(@raised, source, raised)
              nodes = reached.keys
              @source_flows[source] = [nodes, containers]
              replace_objects(@stored, source, kept_outside(NodeRoles.definition(source), nodes, containers))
              add_carriers(source, nodes + earlier_flow(source, flows))
            end

            def add_carriers(source, carriers)
              give(source) if carriers.any? { literal_result?(it) }
              carriers.each { add_reaching(it, source) }
            end

            # The flows that follow every closure have the flow of a source that a call of a closure can give.
            def flows_of(source) = @full_flows && closure_gives?(source) ? @full_flows : self

            def give(source)
              return if @full_flows.nil? || closure_gives?(source)

              @given[source] = true
              @destinations.clear
              @additions += 1
            end

            def literal_result?(node) = node.is_a?(AST::ScopeNode) && node.parent.block_literal?

            # A call gives what its method gives. A method gives its argument to its caller in a way that the flow of
            # the argument does not follow when a closure in the method gives the parameter, so a closure can give
            # what the call passes to that parameter too.
            def give_through(call)
              NodeRoles.methods_called(call).reject { it.equal?(call) }.each do |method|
                give(call) if @reaching.fetch(NodeRoles.result(method), {}).each_key.any? { closure_gives?(it) }
                given_variables(method).each { give_passed(passed_values(call, method, it)) }
              end
            end

            def give_passed(values)
              values.each do |node|
                @given_positions[node] = true
                @reaching.fetch(node, {}).each_key { give(it) }
              end
            end

            def given_variables(method)
              variables = NodeRoles.parameter_variables(method) + NodeRoles.block_variables(method)
              variables << method.body_scope.variables.after unless method.block_literal?
              variables.select { @given.key?(it) }
            end

            # A call gives back an argument when its method does.
            def add_reaching(carrier, source)
              added = add_key(@reaching[carrier] ||= {}.compare_by_identity, source)
              return unless added && given_by_caller?(source)

              @destinations.clear if carrier.is_a?(AST::MethodDefinitionNode) || carrier.is_a?(AST::ScopeNode)
            end

            # A search ends when a round adds nothing to its tables, so the methods that write to the tables count what
            # they add. The result is nil when the table already has the key.
            def add_key(table, key)
              return if table.key?(key)

              table[key] = true
              @store_destinations.clear
              @additions += 1
            end

            def replace_objects(table, source, stores)
              known = table.fetch(source, {})
              @additions += 1 if ValueStores.objects_size(stores) > ValueStores.objects_size(known)
              @destinations.clear if given_by_caller?(source) && stores.to_a != known.to_a
              table[source] = stores
            end

            # Where the object of the source goes from what kept it before the source gave it.
            def earlier_flow(source, flows)
              earlier = @earlier_stores.fetch(source, {}).keys
              containers = earlier.map { |created, keeper| keeping_container(keeper, created) }
              _, reached, stored = flows.flow([], containers)
              nodes = reached.keys
              kept_outside(NodeRoles.definition(source), nodes, stored)
              nodes
            end

            # A method can store an object before it gives the object to its caller as a value or as an exception. The
            # caller does not see that store, so what the caller stores in the object also goes to the keepers here.
            def find_earlier_stores
              @raised.each { |source, exceptions| add_thrown_stores(source, exceptions.keys) }
              @sites.calls.each do |call|
                NodeRoles.methods_called(call).reject { it.equal?(call) }.each do |method|
                  add_given_stores(call, method)
                  add_rescued_stores(call, method)
                end
              end
              @keeper_flows.clear
            end

            def add_thrown_stores(source, exceptions)
              method = NodeRoles.definition(source)
              return if method.nil? || exceptions.empty?

              stores = stores_of(source, method)
              add_stores(@thrown_stores, method, exceptions.product(stores).map(&:flatten))
            end

            def add_given_stores(call, method)
              return if NodeRoles.creates_receiver?(call)

              @reaching.fetch(NodeRoles.result(method), {}).each_key do |source|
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
                reached.each_key { add_earlier_stores(it, created, containers) if @sites.clauses.key?(it) }
                add_passed_stores(call, exceptions | raised.keys, created, containers)
              end
            end

            def add_passed_stores(call, exceptions, created, containers)
              method = NodeRoles.definition(call)
              return if method.nil?

              stores = exceptions.product([created], keepers_of(method, created, containers))
              add_stores(@thrown_stores, method, stores)
            end

            def add_earlier_stores(source, created, containers)
              add_stores(@earlier_stores, source, containers.map { [created, it] })
            end

            def add_stores(table, node, stores)
              added = (table[node] ||= {})
              stores.each { add_key(added, it) }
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
              source.is_a?(AST::VariableDefinitionNode) && !@sites.clauses.key?(source)
            end

            # Many stores have the same containers, so each flow stays in a table until find_earlier_stores ends. A
            # flow can miss what this round adds after it. That round is never the last one, and the last round adds
            # nothing, so all of its flows come from the final tables. kept_outside still runs every time, because it
            # also records what escapes from the definition.
            def keepers_of(definition, created, containers)
              containers = containers.map { keeping_container(it, created) }
              nodes, stored = @keeper_flows[containers] ||= flow_from(containers)
              kept_outside(definition, nodes, stored).keys
            end

            # The nodes and the containers that a value stored in the containers goes to. The nodes are an array because
            # a table of many flows takes much more memory with a Hash in each of them.
            def flow_from(containers)
              _, reached, stored = flow([], containers)
              [reached.keys, stored]
            end

            # A container is a node or a variable that a store goes to, with the objects that take the stored value. A
            # method can store a value in an object that its argument only leads to, so the caller cannot tell those
            # objects from the argument.
            def container(node, objects) = [node, @references.objects_among(node, objects)]

            def whole_container(node) = [node, @references.referred_objects(node)]

            # What kept the created object before a method gave it.
            def keeping_container(keeper, created) = container(keeper, @references.referred_objects(created))

            # Most of the nodes that escape are already in the table, and to find them there takes less time than to
            # walk to their ancestors.
            def add_escapes(definition, nodes, stores)
              escaped = (@escapes[definition] ||= {}.compare_by_identity)
              nodes.each { add_key(escaped, it) unless escaped.key?(it) || it.inside?(definition) }
              add_kept_objects(@escaped_stores[definition] ||= {}.compare_by_identity, stores)
            end

            def outside?(keeper, definition)
              !keeper.equal?(@root) && !keeper.equal?(CLOSURE) && !keeper.inside?(definition)
            end

            # Something uses the value of a block or a lambda when it uses the value of a node that calls it.
            def find_used_results
              loop do
                size = @used.size
                @sites.calls.each do |call|
                  NodeRoles.methods_called(call).each { @used[NodeRoles.result(it)] = true } if used?(call)
                end
                break if @used.size == size
              end
            end

            def used?(call)
              return false unless NodeRoles.gives_return_value?(call)

              positions, reached, stored = flow([call], [])
              positions.any? || stored.any? || reached.each_key.any? { @used.key?(it) }
            end

            def gives_permanent?(call)
              NodeRoles.methods_called(call).any? { permanent_reaches?(NodeRoles.result(it)) }
            end

            def permanent_reaches?(node) = @reaching.fetch(node, {}).each_key.any? { @permanent.key?(it) }

            # A method raises the exception that its caller handles when it has a raise without an argument outside its
            # rescue clauses. The caller can read what a clause around such a raise stores in the exception.
            def find_raises_again
              @sites.handled_by(nil).each do |node|
                next unless raises_again?(node)

                definition = NodeRoles.definition(node)
                added = add_key(@raising_again, definition) if definition
                @destinations.clear if added
                keep_stored_objects(throw_from(node, nil).first)
              end
            end

            def raises_again?(node)
              return true if (node in AST::RaiseExceptionNode[exception_class: nil]) && node.arguments.after.terminal?

              NodeRoles.methods_called(node).any? { @raising_again.key?(it) }
            end

            # The tree does not tell which method raised the exception of a clause, so every clause of the class of an
            # exception that is read until the program ends can take it.
            def find_permanent_exceptions
              types = permanent_exceptions.map { ObjectReferences.exception_type(it) }
              clauses = @sites.clauses.values.flatten
              keep_stored_objects(clauses.select { types.include?(nil) || types.include?(it.exception_class) })
            end

            def keep_stored_objects(clauses)
              clauses.filter_map(&:variable).each { add_key(@permanent, it) }
            end

            # Records what keeps a value stored in the containers, and gives what the containers can come from. Many
            # nodes store values in the same containers, so the result stays in a table until one of the tables that it
            # comes from changes.
            def store(containers, stored)
              keepers, values = @store_destinations[containers] ||= store_destinations(containers)
              ValueStores.add_objects(stored, keepers)
              values
            end

            def store_destinations(containers)
              stored = {}.compare_by_identity
              followed = []
              values = with_earlier_containers(containers).flat_map do |node, objects|
                keepers, carriers = container_destinations(node, objects, followed)
                ValueStores.add_objects(stored, keepers)
                carriers
              end
              [stored.to_a, values.uniq]
            end

            # Several containers can come from one block or lambda. It gives the same destinations to each of them, so
            # only the first one takes them.
            def container_destinations(node, objects, followed)
              sources = container_sources(node, objects)
              literals = sources.select(&:block_literal?) - followed
              followed.concat(literals)
              keepers, values = kept_values(sources.product([objects]) + stores_outside(literals))
              [keepers, values + literals.flat_map { @escapes.fetch(it, {}).keys }]
            end

            def stores_outside(literals) = literals.flat_map { @escaped_stores.fetch(it, {}).to_a }

            # The containers and what kept them before their sources gave them.
            def with_earlier_containers(containers)
              found = {}.compare_by_identity
              remaining = containers.dup
              until remaining.empty?
                node, objects = remaining.shift
                added = objects - found.fetch(node, [])
                next if found.key?(node) && added.empty?

                ValueStores.add_objects(found, [[node, added]])
                remaining.concat((@earlier_containers[node] ||= {})[added] ||= earlier_containers(node, added))
              end
              found.to_a
            end

            # A call can give an object that only keeps the stored one, so only a stored object that leads to what takes
            # the value counts. One keeper can have many stored objects and is still one container.
            def earlier_containers(node, objects)
              stores = container_sources(node, objects).flat_map { @earlier_stores.fetch(it, {}).keys }
              stores = stores.select { |created, _| @references.leads_to?(created, objects) }
              stores.map(&:last).uniq.map { container(it, objects) }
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
              !node.is_a?(AST::VariableDefinitionNode) || node.type.nil? || ObjectReferences.reference?(node.type)
            end

            def carries?(node, clause, other_reads)
              clause.nil? || (!other_reads.key?(node) && followed?(node, clause))
            end

            # The type of an EmbeddedStatementsNode is the type of its statements, and the value of to_s is a String.
            def gives_reference?(node)
              return true if node.is_a?(AST::EmbeddedStatementsNode)

              !(node in { type: Symbol => type }) || ObjectReferences.reference?(type)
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
              node.is_a?(AST::WriteNode) &&
                node.target.after.is_a?(AST::LocalVariableTargetNode) &&
                node.target.after.variable.equal?(variable)
            end

            # Two rescue clauses can take their exceptions in one variable.
            def reads_other_exception?(read, clause)
              @sites.clauses_of(read.variable).any? { read.inside?(it) && !clause.inside?(it) }
            end

            def repeating_nodes(clause)
              nodes = []
              node = clause.parent
              until node.nil? || node.is_a?(AST::MethodDefinitionNode)
                nodes << node if @sites.retried.key?(node) || REPEATING_NODES.include?(node.class)
                node = node.parent
              end
              nodes
            end

            # The caller gives the region of the object that a NewInstanceNode creates, so the caller also gives the
            # regions of what the object stores. The variable of a rescue clause takes an exception that already exists.
            def keeps?(source)
              return false if @sites.clauses.key?(source)

              source.is_a?(AST::VariableDefinitionNode) || source.is_a?(AST::NewInstanceNode)
            end

            # The searches ask for the same nodes again and again, so the destinations stay in a table until one of the
            # other tables that they come from changes. The result is nil when the node gives no reference.
            def known_destinations(carrier)
              @destinations.fetch(carrier) do
                @destinations[carrier] = gives_reference?(carrier) ? destinations(carrier) : nil
              end
            end

            # rubocop:disable-next Metrics/MethodLength -- one case covers every node that a value reaches
            def destinations(carrier)
              case carrier
              when AST::MethodDefinitionNode, AST::ScopeNode
                [[], [], [], []]
              when AST::RaiseExceptionNode then raise_destinations(carrier)
              # The clause stands for the exception that it takes, and its own value goes straight to the begin.
              when AST::RescueNode then clause_destinations(carrier)
              when AST::VariableDefinitionNode then variable_destinations(carrier)
              when AST::EnvironmentNode
                [ensured_nodes(carrier), @sites.captors_of(carrier), [], []]
              when AST::NewInstanceNode
                read, carriers = value_destinations(carrier)
                [read, carriers, *pass(carrier, nil).drop(1)]
              else value_destinations(carrier)
              end
            end

            # A raise that the program never runs takes no exception out of its method.
            def raise_destinations(raise_node)
              return [[], [], [], []] unless @running_raises.include?(raise_node)

              [[], *NodeRoles.join([pass(raise_node, nil), throw_from(raise_node, raise_node)])]
            end

            # The ensure clause after a rescue clause can read the variable of the rescue clause from its environment.
            def ensured_nodes(environment)
              clause = environment.parent
              clause.is_a?(AST::RescueNode) ? [clause.parent] : []
            end

            def variable_destinations(variable)
              reads = @sites.reads_of(variable)
              calls, values = reads.partition { it.is_a?(AST::CallNode) || it.is_a?(AST::SuperNode) }
              passed = calls.map { pass(it, nil) }
              passed += @sites.clauses_of(variable).map { raise_again(it) }
              carriers = values + @sites.captors_of(variable) + results(variable)
              [reads, *NodeRoles.join([[carriers, [], []], *passed])]
            end

            # The value of a call of a closure can be anything that the closure captures.
            def results(variable)
              return [] unless @closure_results_included

              @sites.results_of(variable).select do |call|
                NodeRoles.methods_called(call).any? { ObjectReferences.reference?(it.return_variable.type) }
              end
            end

            def clause_destinations(clause)
              [[clause.parent], *NodeRoles.join([[[clause.variable].compact, [], []], raise_again(clause)])]
            end

            def raise_again(clause)
              NodeRoles.join(@sites.handled_by(clause).select { raises_again?(it) }.map { throw_from(it, clause) })
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every position of a value
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every position of a value
            def value_destinations(node)
              owner = node.parent
              name = node.sub_code_block_name
              return [[], [], [], []] unless node.after.terminal? || ELEMENT_CHAINS.include?(name)
              return [[], [], [], []] if @ended_jumps.include?(owner)

              case [owner, name]
              in [AST::ScopeNode, :body]
                case owner.parent
                in AST::ClassNode | AST::ModuleNode | AST::SingletonClassNode => definition
                  [[definition], [definition], [], []]
                in AST::MethodDefinitionNode | AST::BlockNode | AST::LambdaNode => definition
                  [[], [NodeRoles.result(definition)], [], []]
                else [[], [], [], []]
                end
              in [AST::ReturnNode[target: AST::MethodDefinitionNode => method], _]
                [[], [method], [], []]
              in [AST::WhileNode | AST::UntilNode | AST::ForNode, :statements] |
                 [AST::NextNode[target: AST::WhileNode | AST::UntilNode | AST::ForNode], _]
                [[], [], [], []]
              in [AST::NextNode | AST::ReturnNode | AST::BreakNode, _] if owner.target&.block_literal?
                literal_destinations(owner)
              in [AST::CaseNode, :predicate] then [[owner], @sites.subjects_of(owner), [], []]
              in [_, :predicate | :conditions | :parts] then [[owner], [], [], []]
              in [AST::EmbeddedStatementsNode, _] then [[owner.parent], *pass(owner, nil)]
              in [AST::WhenNode, :statements] | [AST::RescueNode, _]
                [[owner.parent], [owner.parent], [], []]
              in [AST::BreakNode | AST::NextNode, _]
                [[owner.target], [owner.target], [], []]
              in [AST::WriteNode | AST::OrWriteNode | AST::AndWriteNode, :value]
                case owner.target.after
                in AST::LocalVariableTargetNode[variable:]
                  [[owner], [owner, variable], [], []]
                in AST::InstanceVariableTargetNode
                  [[owner], [owner], [whole_container(owner.enclosing_self_variable)], []]
                in AST::GlobalVariableTargetNode | AST::ClassVariableTargetNode | AST::ConstantTargetNode
                  [[owner], [owner], [whole_container(@root)], []]
                else [[owner], [owner], [], []]
                end
              in [AST::ParameterNode, _] then [[], [owner.variable], [], []]
              in [AST::CallNode, :receiver] then [[owner], *pass(owner, nil)]
              in [AST::ArgumentNode, _] then [[owner.parent], *pass(owner.parent, owner)]
              in [AST::CallNode | AST::SuperNode | AST::NewInstanceNode | AST::ProcCallNode, :block]
                [[owner], *pass(owner, node)]
              else [[owner], [owner], [], []]
              end
            end

            # A break from a block gives the value of the call that takes the block.
            def literal_destinations(jump)
              literal = jump.target
              broken = jump.is_a?(AST::BreakNode) && literal.is_a?(AST::BlockNode)
              broken ? [[literal.parent], [literal.parent], [], []] : [[], [NodeRoles.result(literal)], [], []]
            end

            def gives_block?(method, argument)
              return false if argument.nil? || argument.is_a?(AST::ArgumentNode)

              method in { kind: :builtin_def, name: :proc | :lambda }
            end

            def passed_variables(call, method, argument)
              return [method.body_scope.variables.after] unless argument
              return NodeRoles.block_variables(method) unless argument.is_a?(AST::ArgumentNode)
              return [argument.parameter].compact if !method.block_literal? && method.equal?(call.callee)

              # The tree keeps no parameter of nil_callee or of a literal for an argument, so the argument can be any
              # parameter.
              NodeRoles.parameter_variables(method)
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method finds the receiver and the arguments of every call
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method finds the receiver and the arguments of every call
            def passed_values(call, method, variable)
              return [@root] if variable.equal?(@root)
              return [NodeRoles.closure(call)] if variable.equal?(CLOSURE)
              return [] unless variable.is_a?(AST::VariableDefinitionNode)

              if !method.block_literal? && variable.equal?(method.body_scope.variables.after)
                return [call] if NodeRoles.creates_receiver?(call)

                return [NodeRoles.receiver(call) || call.enclosing_self_variable]
              end
              return block_values(call) if NodeRoles.block_variables(method).any? { it.equal?(variable) }
              # An interpolated string calls to_s without arguments, and a FailureNode takes none.
              return [] unless call.sub_code_blocks.key?(:arguments)

              taking = call.arguments.select do |argument|
                method.block_literal? || !method.equal?(call.callee) || argument.parameter.equal?(variable)
              end
              taking.map { it.value.before }
            end

            def block_values(call)
              return [] unless call.sub_code_blocks.key?(:block)

              call.block.after.terminal? ? NodeRoles.handed_block_variables(call) : [call.block.before]
            end

            # Follows an exception outward from the node to the rescue clauses that take it. The exception is the node
            # that raises it, the clause that raises it again, or nil when a caller handles it.
            def throw_from(node, exception)
              type = ObjectReferences.exception_type(exception)
              clauses = []
              until node.parent.nil?
                taking = clauses_taking(node, type)
                clauses.concat(taking)
                return [clauses, [], []] if type && taking.any?

                return [clauses, [], [exception]] if node.parent.frame?

                node = node.parent
              end
              [clauses, [], [@root]]
            end

            # InferTypes gives a class to every clause that an exception can reach. An exception of an unknown class can
            # reach all of them. The regions that several clauses use are declared before the clauses in the same chain.
            def clauses_taking(node, type)
              begin_node = node.parent
              return [] unless begin_node.is_a?(AST::BeginNode)
              return [] unless node.sub_code_block_name == :statements

              clauses = begin_node.rescue_clauses.grep(AST::RescueNode)
              clauses.select { it.exception_class && [nil, it.exception_class].include?(type) }
            end

            def add_kept_objects(stores, added)
              size = ValueStores.objects_size(stores)
              ValueStores.add_objects(stores, added)
              return unless ValueStores.objects_size(stores) > size

              @store_destinations.clear
              @additions += 1
            end
          end
        end
      end
    end
  end
end
