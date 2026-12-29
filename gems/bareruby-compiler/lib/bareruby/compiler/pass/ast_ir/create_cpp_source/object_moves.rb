# frozen_string_literal: true

require_relative "moved_types"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # ObjectMoves tells which calls choose one of several regions for the objects that they create, and which
          # objects a method or a loop moves out of its regions.
          class ObjectMoves # rubocop:disable Metrics/ClassLength -- one class tells everything about the moves
            RECEIVERS = [
              AST::CallNode, AST::SuperNode, AST::NewInstanceNode, AST::EmbeddedStatementsNode, AST::RaiseExceptionNode,
              AST::FailureNode, AST::YieldNode, AST::ProcCallNode
            ].freeze

            # A retry runs the code of its begin again.
            OWNERS = [AST::WhileNode, AST::UntilNode, AST::BeginNode].freeze

            HOLDERS = [
              AST::InstanceVariableTargetNode, AST::PrimitiveCallNode, AST::ArrayNode, AST::RangeNode,
              AST::LocalVariableTargetNode, AST::EnvironmentNode
            ].freeze

            def initialize(root)
              @nodes = descendants(root)
              @captors = captors
              @moves = @nodes.grep(AST::MovedRegionNode)
              @retried = retried_begins
              @rooms = rooms.to_h { [it, true] }.compare_by_identity
              @types = MovedTypes.new(@nodes, @moves, stores, start_types)
            end

            def any?
              return true if @types.any? || @nodes.any? { candidates(it).any? }

              @nodes.grep(AST::InterpolatedStringNode).any? { made_again?(it) }
            end

            def member_types = @types.member_types

            def holders = @types.holders

            def moved?(type) = @types.moved?(type)

            def movable?(type) = @types.movable?(type)

            def holder?(type) = @types.holder?(type)

            def movable_arrays? = @types.arrays?

            def movable_environments = @types.movable_environments

            def moves(owner) = owner.moved_regions.to_a

            # The loops and the begins move objects at the end of a run, before their code runs again.
            def repeats?(owner) = OWNERS.any? { owner.is_a?(it) } && moves(owner).any?

            # The writer moves the objects that these nodes receive into this region.
            def room?(region) = @rooms.key?(region)

            # A constant, a class variable, a global variable or an instance variable of a class keeps an object that
            # moves.
            def stored? = destinations.any?(AST::RootNode)

            # A loop of the program moves what lasts until the program ends, and the main object may keep it. A function
            # lists the main object when it stores a moved object there, but no function runs around these loops.
            def follows_main_object?
              @moves.any? { frame(it).nil? && it.destinations.any?(AST::RootNode) }
            end

            # A function lists what keeps a moved object outside its own frame, so an environment that the same function
            # makes in a region of its own needs no place in the list.
            def records?(store)
              return false unless store.records_holder

              environment = stored_environment(store)
              environment.nil? || environment.regions.any? { !in_frame?(it, frame(store)) }
            end

            # An environment takes the values of its variables when the program makes it, and later from the targets
            # that write its variables.
            def stored_environment(store)
              case store
              when AST::EnvironmentNode then store
              when AST::LocalVariableTargetNode then @captors[store.variable]
              end
            end

            # The callee moves the bytes of a string that it makes in a region of the caller.
            def receives?(node)
              return false unless RECEIVERS.any? { node.is_a?(it) }

              !node.received_region.nil? || passed_strings(node).any?
            end

            # A callee that moves nothing leaves no records. The record of an object in the list of the holders is then
            # still its link, so the caller must not read the records.
            def maybe_empty?(node)
              holders.any? && callees(node).any? { !it.frame? || moves(it).empty? }
            end

            # The code around the string runs again while the function still has the bytes that it made before.
            def made_again?(node)
              around = node.each_ancestor.find { run_again?(it) || it.frame? }
              !around.nil? && run_again?(around)
            end

            # The nodes in a method, a loop or a begin that put the bytes of the strings that it moves into a room.
            def string_makers(owner)
              strings = moves(owner).map(&:region).select { string_region?(it) }.to_h { [it, true] }.compare_by_identity
              return [] if strings.empty?

              nodes_in_frame(owner).select { |node| made_strings(node).any? { strings.key?(it) } }
            end

            # The function puts a string, or the objects that a callee moved, in the area of the exceptions.
            def raised_string?(function)
              regions = nodes_in_frame(function).grep(AST::ExceptionRegionNode)
              regions.any? { it.type.nil? || string_region?(it) }
            end

            # Tells whether an object may enter the list of the holders while the function runs. The end of a function
            # that it calls, and the end of a move, put the objects of the list there again.
            def lists_holder?(function)
              @listing ||= with_callers(@nodes.select { lists?(it) })
              @listing.key?(function)
            end

            # Tells whether an object that the list may hold enters the area of the exceptions while the function runs.
            def raises_holder?(function)
              @raising ||= with_callers(@nodes.select { raised_holder?(it) })
              @raising.key?(function)
            end

            # The regions of one candidate are passed together, one for each parameter that has a choice.
            def candidates(call)
              return environment_candidates(call) if call.is_a?(AST::EnvironmentNode)

              arguments = call.sub_code_blocks[:region_arguments]
              return [] if arguments.nil?

              regions = arguments.group_by(&:parameter).values.select { it.size > 1 }
              regions.map { |choices| choices.map(&:region) }.transpose
            end

            private

            def lists?(node)
              return false if holders.empty?

              receives?(node) || repeats?(node) || (HOLDERS.any? { node.is_a?(it) } && records?(node))
            end

            # A region without a type takes the objects that a callee moved.
            def raised_holder?(node)
              case node
              when AST::ExceptionRegionNode then node.type.nil? || holder?(node.type)
              when AST::MethodDefinitionNode then node.kind == :native_def && node.raises.any?
              else false
              end
            end

            # The functions with one of the nodes, and the functions that call them.
            def with_callers(nodes)
              waiting = nodes.map { it.frame? ? it : frame(it) }
              found = {}.compare_by_identity
              until waiting.empty?
                function = waiting.pop
                next if function.nil? || found.key?(function)

                found[function] = true
                waiting.concat(callers.fetch(function, []))
              end
              found
            end

            def callers
              return @callers if @callers

              @callers = {}.compare_by_identity
              @nodes.each { |node| callees(node).each { (@callers[it] ||= []) << frame(node) } }
              @callers
            end

            def environment_candidates(environment)
              environment.regions.size > 1 ? environment.regions.map { [it] } : []
            end

            def retried_begins
              retries = @nodes.grep(AST::RetryNode)
              retries.to_h { [it.target, true] }.compare_by_identity
            end

            def callees(node)
              many = node.respond_to?(:callees) ? node.callees.to_a : []
              one = %i[callee nil_callee].filter_map { node.public_send(it) if node.respond_to?(it) }
              paths = node.sub_code_blocks[:nil_argument_paths]
              [*many, *one, *paths&.filter_map(&:callee)]
            end

            def run_again?(node) = node.loop? || @retried.key?(node)

            def string_region?(region) = !region.nil? && region.type == :String

            def passed_strings(node)
              arguments = node.sub_code_blocks[:region_arguments]
              arguments ? arguments.map(&:region).select { string_region?(it) } : []
            end

            def made_strings(node)
              return [node.region] if node.is_a?(AST::InterpolatedStringNode)
              return moves(node).map(&:region) if OWNERS.any? { node.is_a?(it) }

              RECEIVERS.any? { node.is_a?(it) } ? passed_strings(node) : []
            end

            def nodes_in_frame(node)
              node.sub_code_blocks.each_value.flat_map(&:to_a).flat_map { it.frame? ? [] : [it, *nodes_in_frame(it)] }
            end

            def destinations = @destinations ||= @moves.flat_map(&:destinations)

            # The types of the variables that the moves start from. The self of the program is one of them.
            def start_types
              variables = destinations.grep(AST::VariableDefinitionNode)
              [*variables.map(&:type), *(:Object if follows_main_object?)]
            end

            def rooms
              owners = @nodes.select { |node| [*RECEIVERS, *OWNERS].any? { node.is_a?(it) } }
              owners.filter_map(&:received_region)
            end

            def captors
              environments = @nodes.grep(AST::EnvironmentNode)
              environments.flat_map { |found| found.variables.map { [it, found] } }.to_h.compare_by_identity
            end

            # An environment stands for the stores to its variables.
            def stores
              nodes = @nodes.select { |node| HOLDERS.any? { node.is_a?(it) } && records?(node) }
              nodes.map { stored_environment(it) || it }
            end

            def in_frame?(region, frame)
              region.sub_code_block_name != :region_parameters && frame(region).equal?(frame)
            end

            def frame(node) = node.each_ancestor.find(&:frame?)

            def descendants(node)
              children = node.sub_code_blocks.each_value.flat_map(&:to_a)
              [*children, *children.flat_map { descendants(it) }]
            end
          end
        end
      end
    end
  end
end
