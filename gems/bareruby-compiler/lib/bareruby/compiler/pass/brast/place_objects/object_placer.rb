# frozen_string_literal: true

require_relative "../../../pass"
require_relative "environment_builder"
require_relative "holder_records"
require_relative "holding_places"
require_relative "loop_keepers"
require_relative "node_roles"
require_relative "object_references"
require_relative "placement_sites"
require_relative "region_holder_builder"
require_relative "running_raises"
require_relative "running_variables"
require_relative "stack_positions"
require_relative "use_counter"
require_relative "value_flows"
require_relative "value_stores"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # ObjectPlacer stays one class because the search for the returned and stored parameters, the check of the
          # rescued exceptions, and the placement of the regions follow a value through the same tables.
          class ObjectPlacer # rubocop:disable Metrics/ClassLength
            CLAUSE_CHAINS = %i[rescue_clauses ensure_clauses].freeze

            # These nodes only pass a value on, so an exception that reaches one of them is not used there.
            PASSING_NODES = [
              AST::ClassNode,
              AST::ModuleNode,
              AST::SingletonClassNode,
              AST::BeginNode,
              AST::IfNode,
              AST::UnlessNode,
              AST::CaseNode,
              AST::AndNode,
              AST::OrNode,
              AST::RescueModifierNode,
              AST::WhileNode,
              AST::UntilNode,
              AST::ForNode,
              AST::WriteNode,
              AST::OrWriteNode,
              AST::AndWriteNode
            ].freeze

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one line makes each table that the placement reads
            def initialize(root)
              @root = root
              @running_raises = RunningRaises.new(root)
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
              @additions = 0
              RunningVariables.new(root).add
              EnvironmentBuilder.new(root).build
              @keepers = LoopKeepers.new
              @references = ObjectReferences.new(root)
              @places = HoldingPlaces.new(@references, @keepers, root)
              @holder_builder = RegionHolderBuilder.new(@references)
            end

            def place
              @sites = PlacementSites.new(@root, @running_raises).collect
              @direct_flows = ValueFlows.new(@sites, @running_raises, @references).find
              @flows = @direct_flows.find_with_closure_results
              check_exports
              pass_regions
              add_region_parameters
              place_all_regions
              StackPositions.new(@root, @sites.calls + @packing).restore
              HolderRecords.new(@root, @references, moved_objects).mark
            end

            private

            def place_all_regions
              @sites.calls.each { place_regions(it) }
              pack_loops
            end

            def add_region_parameters
              @taken.each do |definition, parameters|
                next if NodeRoles.takes_own_region?(definition)

                parameters.each { add_region_parameter(definition, it) }
              end
            end

            # The caller holds a String itself, but its bytes stay in the frame of the definition until it moves them.
            def add_region_parameter(definition, region)
              definition.region_parameters.insert_before(region)
              NodeRoles.add_moved_region(definition, region, []) if region.type == :String
            end

            def add_kept_objects(stores, added)
              size = ValueStores.objects_size(stores)
              ValueStores.add_objects(stores, added)
              @additions += 1 if ValueStores.objects_size(stores) > size
            end

            # The handling of an exception ends with the rescue clause and its ensure clause, so nothing may use the
            # exception later. An exception that is raised again starts another handling.
            def check_exports
              @sites.clauses.values.flatten.each { check_clause(it) }
            end

            def check_clause(clause)
              stale = stale_read(clause)
              fail_export(clause, stale.span.start_line) if stale
              @sites.reads_of(clause.variable).each do |read|
                next unless @flows.followed?(read, clause)

                line = read.inside?(clause) ? exporting_line(read, clause) : read.span.start_line
                fail_export(clause, line) if line
              end
            end

            # InferTypes gives every rescue clause its own variable, so these reads are of another variable of the same
            # name. When the begin runs again, its ensure clause reads the exception of an earlier round. A rescue
            # clause around the begin reads the exception after the begin.
            def stale_read(clause)
              reads = @sites.reads.values.flatten.grep(AST::LocalVariableReadNode)
              reads.find do |read|
                read.variable.name == clause.variable.name &&
                  (reads_in_ensure?(read, clause) || reads_in_outer_clause?(read, clause))
              end
            end

            def reads_in_ensure?(read, clause)
              in_ensure_clause?(read, clause.parent) && @flows.reads_earlier_round?(read, clause)
            end

            def reads_in_outer_clause?(read, clause)
              outer = read.variable.parent
              return false if !outer.is_a?(AST::RescueNode) || outer.equal?(clause)

              clause.inside?(outer) && ObjectReferences.reference?(read.type) && @flows.runs_after?(read, clause)
            end

            def in_ensure_clause?(node, begin_node)
              child = [node, *node.each_ancestor].find { it.parent.equal?(begin_node) }
              child&.sub_code_block_name == :ensure_clause
            end

            # The line is the first use after the clause. An object that the program made before the clause and that the
            # clause stores the exception in is not such a use, so then the line is the read in the clause.
            def exporting_line(read, clause)
              flows = exporting_flows(read, clause)
              users = flows.flat_map { |flow| users_after(flow, clause) }
              return if users.empty? && flows.all? { |_, _, stored| stored.empty? }

              later = users.select { it.is_a?(AST::LocalVariableReadNode) || @flows.follows?(it, clause) }
              (later.min_by { @sites.order.fetch(it) } || read).span.start_line
            end

            def users_after(flow, clause)
              positions, reached = flow
              [*positions, *reached.keys].select { uses_later?(it, clause) }
            end

            # A block or a lambda that reads the exception takes it along. Its calls give the exception only when its
            # value does.
            def exporting_flows(read, clause)
              flows = [@flows.flow([read], [], [], clause)]
              literal = NodeRoles.definition(read)
              while literal&.inside?(clause)
                called = flows.last.fetch(1).key?(NodeRoles.result(literal))
                flows << (called ? @flows : @direct_flows).flow([literal], [], [], clause)
                literal = NodeRoles.definition(literal)
              end
              flows
            end

            def fail_export(clause, line)
              handled = "the exception rescued at line #{clause.span.start_line}"
              raise Compiler::Error, "#{clause.span.path}:#{line}: #{handled} is used after its rescue clause"
            end

            def uses_later?(node, clause)
              return reads_earlier_exception?(node, clause) if node.inside?(clause)
              return false if PASSING_NODES.include?(node.class)

              !node.is_a?(AST::VariableDefinitionNode) && @flows.followed?(node, clause)
            end

            def reads_earlier_exception?(node, clause)
              node.is_a?(AST::LocalVariableReadNode) &&
                ObjectReferences.reference?(node.type) && !NodeRoles.reads_exception?(node, clause) &&
                @flows.reads_earlier_round?(node, clause)
            end

            # A path that uses one region twice would put two objects in it, so each of those uses has a region in the
            # method, and the method moves the objects to its caller. A moved region changes what the callers pass, so
            # the search starts again until no path uses a region twice.
            def pass_regions
              @takers = @sites.takers.dup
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
              @sites.created.reject { |_, node| raised_only?(node) }.transform_values { stored_in(it) }
            end

            # The handling of an exception gives its region back unless initialize stores the exception outside itself.
            def raised_only?(node)
              return false unless NodeRoles.creates_exception?(node)

              _, containers = @flows.pass(node, nil)
              containers.all? { |container, _| container.equal?(node) }
            end

            # Only new can store the object before it returns it.
            def stored_in(node)
              return {}.compare_by_identity if NodeRoles.takes_own_region?(node)

              @flows.flow([node], []).last(2).reduce(:merge)
            end

            # A loop can create an object while places still refer to the ones that it created before, so the call has
            # one region more than those places. The number changes what the callers pass, as a moved region does.
            def find_holders
              found = (@sites.calls - @unbounded.keys).to_h { [it, holders(it)] }.compare_by_identity
              found.select! { |call, holders| holders.nil? || holders.size > @holders.fetch(call, []).size }
              found.each { |call, holders| holders ? @holders[call] = holders : @unbounded[call] = true }
            end

            # An environment keeps its pointer to a region outside its literal when a caller moves the environment, and
            # the caller uses that region again. So the literal creates the object in its own frame and moves it.
            def find_moved_captures
              found = @sites.calls.flat_map { |call| moved_captures(call).map { [call, it] } }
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
              @sites.calls.any? do |call|
                next false unless NodeRoles.methods_called(call).any? { it.equal?(method) }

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
              return if NodeRoles.creates_receiver?(call)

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
              !NodeRoles::OBJECT_LITERALS.include?(call.class) && !call.is_a?(AST::EmbeddedStatementsNode)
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

              home = NodeRoles.definition(crossed.last)
              NodeRoles.keeping_environments(crossed, flow).any? do |environment|
                !NodeRoles.definition(environment).equal?(home) || kept_by_loop?(environment, flow)
              end
            end

            # A run of a literal uses its environment until it ends, and no variable tells that to a run inside it.
            def environment_in_use?(call, crossed)
              call.is_a?(AST::EnvironmentNode) && crossed.any? { calls_method?(it, it) }
            end

            def lasts?(literal)
              return true unless literal.is_a?(AST::BlockNode)

              _, reached, stored = @flows.flow([literal], [])
              stored.any? || reached.size > 1
            end

            # The literals around the call that the region is outside of. A variable that a literal captures keeps the
            # object after the run of the literal, so the region is where the variable is.
            def crossed_literals(call, parameter, flow)
              return [] if @unbounded.key?(call) || @repeated.dig(call, parameter)

              _, reached, stored = flow
              crossed = []
              literal = NodeRoles.definition(call)
              while literal&.block_literal? && NodeRoles.keeping_environments([literal], [nil, reached, stored]).any?
                crossed << literal
                literal = NodeRoles.definition(literal)
              end
              crossed
            end

            def home(call, parameter, flow)
              crossed = crossed_literals(call, parameter, flow)
              NodeRoles.definition(crossed.last || call)
            end

            def kept_by_run?(call, parameter, flow)
              crossed_literals(call, parameter, flow).any? || kept_by_loop?(call, flow)
            end

            def kept_by_loop?(call, flow)
              loop_node = @keepers.enclosing_loops(call).first
              return false unless loop_node

              positions, reached, stored = flow
              return true if stored.key?(@root) || outlives?(NodeRoles.definition(call), reached, stored)

              terminal = reading_chain(call, positions, reached)
              NodeRoles.enclosing_chains(loop_node).any? { it.equal?(terminal) }
            end

            # The nodes that create the objects that a method, a block, or a lambda moves to its caller.
            def moved_objects
              moved = {}.compare_by_identity
              @sites.calls.each do |call|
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
              return [call] if @sites.created.key?(parameter)
              return [] if visited.key?(parameter)

              visited[parameter] = true
              @givers.fetch(parameter).flat_map { |giver, given| created_objects(giver, given, visited) }
            end

            def take_created_region(region, stored)
              method = @takers.fetch(region)
              take_region(method, region)
              add_kept_objects(@kept[region], stored)
              add_kept_objects(@kept[region], { method => [] })
            end

            # A region that a method takes adds a region to every call of the method, and the caller can take that one
            # from its own caller. The search repeats until no method takes or moves more.
            def find_passed_regions
              loop do
                additions = @additions + @flows.additions
                @sites.calls.each do |call|
                  each_region(call) { |parameter| keep_region(call, parameter) }
                  keep_received_region(call)
                end
                break if @additions + @flows.additions == additions
              end
            end

            def each_region(call, &)
              ([call] | NodeRoles.methods_called(call)).each { |taker| @taken.fetch(taker, []).each(&) }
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
              method = NodeRoles.definition(call)
              return unless receives?(call)

              _, reached, stored, raised = received_flow(call)
              keep(moved_keepers(method), method, reached, stored, raised) if outlives?(method, reached, stored)
            end

            def outlives?(method, reached, stored)
              !method.nil? && (returned?(method, reached) || @flows.kept_outside(method, reached, stored).any?)
            end

            # The value of a block or a lambda that nothing uses keeps no object.
            def returned?(method, reached)
              reached.key?(NodeRoles.result(method)) && (!method.block_literal? || @flows.used_result?(method))
            end

            def moved_keepers(method)
              @moved.fetch(method) do
                @additions += 1
                @moved[method] = {}.compare_by_identity
              end
            end

            def keep(keepers, method, reached, stored, raised)
              [@flows.kept_outside(method, reached, stored), raised].each { add_kept_objects(keepers, it) }
              add_kept_objects(keepers, { method => [] }) if returned?(method, reached)
            end

            def receives?(call) = NodeRoles.methods_called(call).any? { @moved.key?(it) }

            def region_flow(call, parameter) = kept_flow(call, { @takers.fetch(parameter) => @kept.fetch(parameter) })

            def received_flow(call) = kept_flow(call, @moved.slice(*NodeRoles.methods_called(call)))

            def kept_flow(call, kept)
              destinations = kept_destinations(call, kept)
              positions, reached, stored, raised = @flows.flow(*destinations)
              aliases(call, stored.keys | destinations.fetch(1).map(&:first)).each { reached[it] = true }
              [positions, reached, stored, raised]
            end

            def kept_destinations(call, kept)
              containers = kept.flat_map { |method, keepers| @flows.passed_containers(call, method, keepers) }
              gives_object = NodeRoles.gives_return_value?(call) || kept.key?(call)
              returned = gives_object && kept.any? { |method, keepers| keepers.key?(method) }
              raised = kept.each_value.flat_map { exceptions_among(it.keys) }
              NodeRoles.join([[returned ? [call] : [], containers, []], @flows.throw_each(call, raised)])
            end

            # A variable can take the object from what keeps it by a way that the flow does not follow, such as another
            # read of a global variable or another parameter that refers to the same container.
            def aliases(call, holders)
              return [] if holders.empty?

              @sites.variables_in(NodeRoles.enclosing_method(call)).select { @references.shares?(it, holders) }
            end

            def exceptions_among(keepers)
              keepers.select { it.is_a?(AST::RaiseExceptionNode) || it.is_a?(AST::RescueNode) }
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
              region = NodeRoles.make_region(call.span, parameter.type)
              @takers[region] = method
              @origins[region] = parameter
              region
            end

            def take_region(method, region)
              taken = (@taken[method] ||= [])
              return if taken.any? { it.equal?(region) }

              taken << region
              @kept[region] = {}.compare_by_identity
              @additions += 1
            end

            # Every call of new puts its own object in the region it takes for it, so what initialize creates needs
            # another region.
            def origin_region(method, parameter)
              until parameter.nil? || (@takers.fetch(parameter).equal?(method) && !@sites.created.key?(parameter))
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
                callers.concat(@sites.callees_of(current))
                return true if callers.any? { it.equal?(method) }
              end
              false
            end

            def place_regions(call)
              place_created_exception(call) if NodeRoles.creates_exception?(call) && !@taken.key?(call)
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
              insert_region(NodeRoles.innermost_chain([raise_node]), raise_node.region)
            end

            def pass_regions_to(call, parameter, regions)
              capture_regions(call, parameter, regions)
              return call.regions = regions if call.is_a?(AST::EnvironmentNode)
              return call.region = regions.first if @takers.fetch(parameter).equal?(call)

              regions.each { call.region_arguments.insert_before(region_argument(call, parameter, it)) }
            end

            # A literal finds a region outside it in the environment that keeps the variables for the object.
            def capture_regions(call, parameter, regions)
              flow = region_flow(call, parameter)
              crossed = crossed_literals(call, parameter, flow)
              return if crossed.empty?

              variables = NodeRoles.keeping_environments(crossed, flow).first.variables
              variables.concat(regions.reject { |region| variables.any? { it.equal?(region) } })
            end

            def place_holders(call)
              return if @unbounded.key?(call)

              @holders.fetch(call, []).each { call.region_holders.insert_before(@holder_builder.build(call.span, *it)) }
            end

            def region_argument(call, parameter, region)
              AST::RegionArgumentNode.new(span: call.span, parameter:, region:)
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
              clauses = reached.keys.grep(AST::RescueNode)
              leaving = clauses.any? { |clause| NodeRoles.enclosing_chains(clause).none? { it.equal?(chain) } }
              leaving ? exception_region(node, type) : region_in_frame(node, type, flow)
            end

            # A begin runs its statements and its rescue clauses at different times, so each of them has its own chain.
            def chain_in(owner, node)
              chains = NodeRoles.enclosing_chains(node)
              chains = chains.take(chains.index { it.parent.equal?(owner) } + 1)
              chains.reject { CLAUSE_CHAINS.include?(it.sub_code_block_name) }.last
            end

            # The run that makes a string puts its bytes above what the runs before left even when its String is outside
            # the loop, so every loop between the two packs the bytes.
            def find_loops_around(call, parameter, regions)
              return unless parameter.type == :String

              flow = region_flow(call, parameter)
              regions.each do |region|
                loops = @keepers.enclosing_loops(call).reject { region.inside?(it) }
                loops.each { ((@strings[it] ||= {}.compare_by_identity)[region] ||= []) << flow }
              end
            end

            def pack_loops
              pack_objects(@packed.each_key.max_by { NodeRoles.enclosing_chains(it).size }) until @packed.empty?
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
              kept = frame_variables(loop_node, reached).select { read_after_run?(loop_node, it) }
              NodeRoles.add_moved_region(loop_node, region, permanent_destinations(stored) | kept)
            end

            def frame_variables(node, reached)
              frame = @keepers.enclosing_frame(node)
              variables = reached.keys.grep(AST::VariableDefinitionNode)
              variables.select { @keepers.enclosing_frame(it).equal?(frame) }
            end

            def read_after_run?(loop_node, variable)
              @keepers.order(loop_node).read_after_run?(loop_node, variable)
            end

            def permanent_destinations(stored) = stored.key?(@root) ? [@root] : []

            def declare_region(call, type, flow, crossed = [])
              _, reached, stored, raised = flow
              method = NodeRoles.definition(crossed.last || call)
              return declare_in_method(method, call, type, flow) if outlives?(method, reached, stored)

              lasting = permanent?(stored, raised)
              region = lasting ? NodeRoles.make_region(call.span, type) : region_in_frame(call, type, flow)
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
              insert_region(method.body_scope.body, region)
              NodeRoles.add_moved_region(method, region, permanent_destinations(stored))
              region
            end

            def crossed_chain(call, flow, crossed)
              positions, reached = flow
              positions += crossed + NodeRoles.keeping_environments(crossed, flow)
              reading_chain(crossed.last || call, positions, reached)
            end

            def reading_chain(call, positions, reached)
              variables = reached.keys.grep(AST::VariableDefinitionNode)
              NodeRoles.innermost_chain([call, *positions, *@keepers.loops(call, variables)])
            end

            # An exception can leave the frame while it keeps the object. The flow does not follow an object that a
            # method reads back from what lasts until the program ends.
            def region_in_frame(call, type, flow)
              _, _, stored, raised = flow
              leaving = !raised.empty? || (stored.key?(@root) && @flows.permanent_exceptions.any?)
              leaving ? exception_region(call, type) : NodeRoles.make_region(call.span, type)
            end

            def permanent?(stored, raised) = stored.key?(@root) || raised.key?(@root)

            def exception_region(call, type)
              AST::ExceptionRegionNode.new(span: call.span, type:)
            end

            def insert_region(terminal, region)
              following = terminal.after
              while following.is_a?(AST::VariableDefinitionNode) || following.is_a?(AST::ExceptionRegionNode)
                following = following.after
              end
              following.insert_before(region)
            end
          end
        end
      end
    end
  end
end
