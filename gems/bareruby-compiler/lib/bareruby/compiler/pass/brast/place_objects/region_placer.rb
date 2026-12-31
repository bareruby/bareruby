# frozen_string_literal: true

require_relative "../../../pass"
require_relative "node_roles"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # RegionPlacer stays one class because the loops pack the regions that the calls leave in its tables.
          class RegionPlacer # rubocop:disable Metrics/ClassLength
            CLAUSE_CHAINS = %i[rescue_clauses ensure_clauses].freeze

            # The blocks and the lambdas that give an object that ends with the run that made it.
            attr_reader :packing, :ended_results

            def initialize(sites, flows, passer, keepers, holder_builder)
              @sites = sites
              @flows = flows
              @passer = passer
              @keepers = keepers
              @holder_builder = holder_builder
              @packed = {}.compare_by_identity
              @strings = {}.compare_by_identity
              @packing = []
              @ended_results = []
              @unread = []
            end

            def place
              @sites.calls.each { place_regions(it) }
              pack_loops
            end

            private

            def place_regions(call)
              place_created_exception(call) if NodeRoles.creates_exception?(call) && !@passer.takes_region?(call)
              @passer.each_region(call) do |parameter|
                regions = @passer.regions_passed(call, parameter) || declare_regions(call, parameter)
                pass_regions_to(call, parameter, regions)
                find_loops_around(call, parameter, regions)
              end
              place_holders(call)
              call.received_region = pack_region(call, nil, @passer.received_flow(call)) if @passer.receives?(call)
            end

            # The callee creates the exception only to raise it, so the region is not a region parameter of the method.
            def place_created_exception(raise_node)
              raise_node.region = exception_region(raise_node, raise_node.exception_class)
              insert_region(NodeRoles.innermost_chain([raise_node]), raise_node.region)
            end

            def pass_regions_to(call, parameter, regions)
              capture_regions(call, parameter, regions)
              return call.regions = regions if call.is_a?(AST::EnvironmentNode)
              return call.region = regions.first if @passer.taker_of(parameter).equal?(call)

              regions.each { call.region_arguments.insert_before(region_argument(call, parameter, it)) }
            end

            # A literal finds a region outside it in the environment that keeps the variables for the object.
            def capture_regions(call, parameter, regions)
              flow = @passer.region_flow(call, parameter)
              crossed = @passer.crossed_literals(call, parameter, flow)
              return if crossed.empty?

              variables = NodeRoles.keeping_environments(crossed, flow).first.variables
              variables.concat(regions.reject { |region| variables.any? { it.equal?(region) } })
            end

            def place_holders(call)
              return if @passer.unbounded?(call)

              @passer.holding_places(call).each do |place|
                call.region_holders.insert_before(@holder_builder.build(call.span, *place))
              end
            end

            def region_argument(call, parameter, region)
              AST::RegionArgumentNode.new(span: call.span, parameter:, region:)
            end

            def declare_regions(call, parameter)
              flow = @passer.region_flow(call, parameter)
              return [pack_region(call, parameter.type, flow)] if @passer.unbounded?(call)

              crossed = @passer.crossed_literals(call, parameter, flow)
              count = @passer.region_count(call, parameter, flow)
              Array.new(count) { declare_region(call, parameter.type, flow, crossed) }
            end

            # At the end of every run, a loop packs the objects that the next run or the nodes after the loop can read,
            # so the region of each new object is in the body.
            def pack_region(node, type, flow)
              return declare_region(node, type, flow) unless @passer.kept_by_loop?(node, flow)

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

              flow = @passer.region_flow(call, parameter)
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
              find_stale_variables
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
              kept, unread = frame_variables(loop_node, reached).partition { read_after_run?(loop_node, it) }
              moved = NodeRoles.add_moved_region(loop_node, region, permanent_destinations(stored) | kept)
              @unread << [loop_node, moved, unread] if region.inside?(loop_node)
            end

            # A variable that nothing reads after a run can still refer to an object that the run made in its body. A
            # loop around this one starts its moves from the variable too when another way out of that loop reads it.
            def find_stale_variables
              @unread.each do |loop_node, moved, variables|
                loops = @keepers.enclosing_loops(loop_node)
                started = loops.flat_map { it.moved_regions.flat_map(&:destinations) }
                moved.stale_variables.concat(variables.select { |variable| started.any? { it.equal?(variable) } })
              end
            end

            def frame_variables(node, reached)
              frame = @keepers.enclosing_frame(node)
              variables = reached.keys.grep(AST::VariableDefinitionNode)
              variables.select { @keepers.enclosing_frame(it).equal?(frame) }
            end

            def read_after_run?(loop_node, variable)
              @keepers.order(loop_node).read_after_run?(loop_node, variable)
            end

            def permanent_destinations(stored) = stored.key?(@sites.root) ? [@sites.root] : []

            def declare_region(call, type, flow, crossed = [])
              _, reached, stored, raised = flow
              method = NodeRoles.definition(crossed.last || call)
              return declare_in_method(method, call, type, flow) if @passer.outlives?(method, reached, stored)

              lasting = permanent?(stored, raised)
              add_ended_result(method, reached) unless lasting
              region = lasting ? NodeRoles.make_region(call.span, type) : region_in_frame(call, type, flow)
              insert_region(region_chain(call, flow, crossed), region)
              region
            end

            def add_ended_result(definition, reached)
              return unless definition&.block_literal? && reached.key?(NodeRoles.result(definition))

              @ended_results |= [definition]
            end

            def region_chain(call, flow, crossed)
              _, _, stored, raised = flow
              permanent?(stored, raised) ? @sites.root.programs : crossed_chain(call, flow, crossed)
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
              @passer.reading_chain(crossed.last || call, positions, reached)
            end

            # An exception can leave the frame while it keeps the object. The flow does not follow an object that a
            # method reads back from what lasts until the program ends.
            def region_in_frame(call, type, flow)
              _, _, stored, raised = flow
              leaving = !raised.empty? || (stored.key?(@sites.root) && @flows.permanent_exceptions.any?)
              leaving ? exception_region(call, type) : NodeRoles.make_region(call.span, type)
            end

            def permanent?(stored, raised) = stored.key?(@sites.root) || raised.key?(@sites.root)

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
