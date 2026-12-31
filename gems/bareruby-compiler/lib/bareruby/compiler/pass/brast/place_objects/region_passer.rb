# frozen_string_literal: true

require_relative "../../../pass"
require_relative "enclosing_chains"
require_relative "node_roles"
require_relative "use_counter"
require_relative "value_stores"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # RegionPasser stays one class because every round of its search reads and writes the same tables.
          class RegionPasser # rubocop:disable Metrics/ClassLength
            # The chains that a region of a node can be in.
            attr_reader :chains

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one line makes each table that the search fills
            def initialize(sites, flows, references, keepers, places)
              @root = sites.root
              @sites = sites
              @flows = flows
              @given_flows = flows.find_with_given_closure_results
              @given = {}.compare_by_identity
              @given_uses = {}.compare_by_identity
              @references = references
              @keepers = keepers
              @places = places
              @chains = EnclosingChains.new(sites.root)
              @takers = sites.takers.dup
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
              @additions = 0
            end

            # A path that uses one region twice would put two objects in it, so each of those uses has a region in the
            # method, and the method moves the objects to its caller. A moved region changes what the callers pass, so
            # the search starts again until no path uses a region twice.
            def pass
              created = created_regions
              loop do
                [@taken, @moved, @passed].each(&:clear)
                created.each { |region, stored| take_created_region(region, stored) }
                find_passed_regions
                repeated = repeated_regions
                repeated.each { repeat_region(it) }
                break if [repeated, find_holders, find_moved_captures].all?(&:empty?)
              end
              self
            end

            def add_region_parameters
              @taken.each do |definition, parameters|
                next if NodeRoles.takes_own_region?(definition)

                parameters.each { add_region_parameter(definition, it) }
              end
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

            def each_region(call, &)
              ([call] | NodeRoles.methods_called(call)).each { |taker| @taken.fetch(taker, []).each(&) }
            end

            def receives?(call) = NodeRoles.methods_called(call).any? { @moved.key?(it) }

            # The flow follows a closure to the values of its calls only when a call of a closure can give the object
            # of the region. The flow itself tells that, and so does the node that creates the object.
            def region_flow(call, parameter)
              kept = { @takers.fetch(parameter) => @kept.fetch(parameter) }
              unless closure_gives?(call, parameter)
                flow = kept_flow(call, kept, @given_flows)
                return flow unless @given_flows.closure_gives_any?(flow.fetch(1))

                give(@given_uses[call] ||= {}.compare_by_identity, parameter)
              end
              kept_flow(call, kept, @flows)
            end

            def received_flow(call) = kept_flow(call, @moved.slice(*NodeRoles.methods_called(call)), @flows)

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

            # A caller passes a free region to every run of a method, a block, or a lambda, so only an object that a
            # loop or a captured variable keeps needs several regions.
            def region_count(call, parameter, flow)
              kept_by_run?(call, parameter, flow) ? holding_places(call).size + 1 : 1
            end

            def kept_by_loop?(call, flow)
              loop_node = @keepers.enclosing_loops(call).first
              return false unless loop_node

              positions, reached, stored = flow
              return true if stored.key?(@root) || outlives?(NodeRoles.definition(call), reached, stored)

              terminal = reading_chain(call, positions, reached)
              @chains.of(loop_node).any? { it.equal?(terminal) }
            end

            def outlives?(method, reached, stored)
              !method.nil? && (returned?(method, reached) || @flows.kept_outside(method, reached.keys, stored).any?)
            end

            def reading_chain(call, positions, reached)
              variables = reached.keys.grep(AST::VariableDefinitionNode)
              @chains.innermost([call, *positions, *@keepers.loops(call, variables)])
            end

            def takes_region?(node) = @taken.key?(node)

            def taker_of(region) = @takers.fetch(region)

            def regions_passed(call, parameter) = @passed.dig(call, parameter)

            # The places that can still refer to an object of an earlier run when the call creates the next one.
            def holding_places(call) = @holders.fetch(call, [])

            # Whether no fixed number of regions is enough for the call.
            def unbounded?(call) = @unbounded.key?(call)

            private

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
              found.select! { |call, holders| holders.nil? || holders.size > holding_places(call).size }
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
              outlives?(method, reached, stored) && @sites.calls_method?(@takers.fetch(parameter), method)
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
              call.is_a?(AST::EnvironmentNode) && crossed.any? { @sites.calls_method?(it, it) }
            end

            def lasts?(literal)
              return true unless literal.is_a?(AST::BlockNode)

              _, reached, stored = @flows.flow([literal], [])
              stored.any? || reached.size > 1
            end

            def home(call, parameter, flow)
              crossed = crossed_literals(call, parameter, flow)
              NodeRoles.definition(crossed.last || call)
            end

            def kept_by_run?(call, parameter, flow)
              crossed_literals(call, parameter, flow).any? || kept_by_loop?(call, flow)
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
              [@flows.kept_outside(method, reached.keys, stored), raised].each { add_kept_objects(keepers, it) }
              add_kept_objects(keepers, { method => [] }) if returned?(method, reached)
            end

            # A closure can give the object that the call puts in the region when it can give the object to the method
            # that takes the region, or when the flow from the call told so.
            def closure_gives?(call, parameter)
              return true if @given.key?(parameter) || @given_uses.dig(call, parameter)

              created = @sites.created[parameter]
              !created.nil? && !created.is_a?(AST::EnvironmentNode) && @given_flows.closure_gives?(created)
            end

            def give(table, region)
              return if table.key?(region)

              table[region] = true
              @additions += 1
            end

            def kept_flow(call, kept, flows)
              destinations = kept_destinations(call, kept)
              positions, reached, stored, raised = flows.flow(*destinations)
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
                give(@given, region) if closure_gives?(call, parameter)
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
              return unless @sites.calls_method?(@takers.fetch(parameter), method)

              shared = @origins.find { |added, origin| origin.equal?(parameter) && @takers.fetch(added).equal?(method) }
              shared&.first
            end
          end
        end
      end
    end
  end
end
