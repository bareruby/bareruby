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
              Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode,
              Compiler::ASTIR::BareRubyAST::NewInstanceNode, Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode,
              Compiler::ASTIR::BareRubyAST::RaiseExceptionNode, Compiler::ASTIR::BareRubyAST::FailureNode,
              Compiler::ASTIR::BareRubyAST::YieldNode, Compiler::ASTIR::BareRubyAST::ProcCallNode
            ].freeze

            LOOPS = [Compiler::ASTIR::BareRubyAST::WhileNode, Compiler::ASTIR::BareRubyAST::UntilNode].freeze

            # A retry runs the code of its begin again.
            OWNERS = [*LOOPS, Compiler::ASTIR::BareRubyAST::BeginNode].freeze

            FRAMES = [
              Compiler::ASTIR::BareRubyAST::MethodDefinitionNode, Compiler::ASTIR::BareRubyAST::BlockNode,
              Compiler::ASTIR::BareRubyAST::LambdaNode
            ].freeze

            HOLDERS = [
              Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode, Compiler::ASTIR::BareRubyAST::PrimitiveCallNode,
              Compiler::ASTIR::BareRubyAST::ArrayNode, Compiler::ASTIR::BareRubyAST::RangeNode,
              Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode, Compiler::ASTIR::BareRubyAST::EnvironmentNode
            ].freeze

            def initialize(root)
              @nodes = descendants(root)
              @captors = captors
              @moves = @nodes.grep(Compiler::ASTIR::BareRubyAST::MovedRegionNode)
              @retried = retried_begins
              @rooms = rooms.to_h { [it, true] }.compare_by_identity
              @types = MovedTypes.new(@nodes, @moves, stores)
            end

            def any?
              return true if @types.any? || @nodes.any? { candidates(it).any? }

              @nodes.grep(Compiler::ASTIR::BareRubyAST::InterpolatedStringNode).any? { made_again?(it) }
            end

            def member_types = @types.member_types

            def holders = @types.holders

            def moved?(type) = @types.moved?(type)

            def movable?(type) = @types.movable?(type)

            def holder?(type) = @types.holder?(type)

            def movable_arrays? = @types.arrays?

            def movable_environments = @types.movable_environments

            def moves(owner) = chain(owner.moved_regions)

            # The loops and the begins move objects at the end of a run, before their code runs again.
            def repeats?(owner) = OWNERS.any? { owner.is_a?(it) } && moves(owner).any?

            # The writer moves the objects that these nodes receive into this region.
            def room?(region) = @rooms.key?(region)

            # A constant, a class variable, a global variable or an instance variable of a class keeps an object that
            # moves.
            def stored? = destinations.any?(Compiler::ASTIR::BareRubyAST::RootNode)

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
              when Compiler::ASTIR::BareRubyAST::EnvironmentNode then store
              when Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode then @captors[store.variable]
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
              holders.any? && callees(node).any? { |callee| FRAMES.none? { callee.is_a?(it) } || moves(callee).empty? }
            end

            # The code around the string runs again while the function still has the bytes that it made before.
            def made_again?(node)
              node = node.parent until node.nil? || run_again?(node) || FRAMES.any? { node.is_a?(it) }
              !node.nil? && run_again?(node)
            end

            # The nodes in a method, a loop or a begin that put the bytes of the strings that it moves into a room.
            def string_makers(owner)
              strings = moves(owner).map(&:region).select { string_region?(it) }.to_h { [it, true] }.compare_by_identity
              return [] if strings.empty?

              nodes_in_frame(owner).select { |node| made_strings(node).any? { strings.key?(it) } }
            end

            # The function puts a string, or the objects that a callee moved, in the area of the exceptions.
            def raised_string?(function)
              regions = nodes_in_frame(function).grep(Compiler::ASTIR::BareRubyAST::ExceptionRegionNode)
              regions.any? { it.type.nil? || string_region?(it) }
            end

            # The regions of one candidate are passed together, one for each parameter that has a choice.
            def candidates(call)
              return environment_candidates(call) if call.is_a?(Compiler::ASTIR::BareRubyAST::EnvironmentNode)

              arguments = call.sub_code_blocks[:region_arguments]
              return [] if arguments.nil?

              regions = chain(arguments).group_by(&:parameter).values.select { it.size > 1 }
              regions.map { |choices| choices.map(&:region) }.transpose
            end

            private

            def environment_candidates(environment)
              environment.regions.size > 1 ? environment.regions.map { [it] } : []
            end

            def retried_begins
              retries = @nodes.grep(Compiler::ASTIR::BareRubyAST::RetryNode)
              retries.to_h { [it.target, true] }.compare_by_identity
            end

            def callees(node)
              many = node.respond_to?(:callees) ? node.callees.to_a : []
              one = %i[callee nil_callee].filter_map { node.public_send(it) if node.respond_to?(it) }
              paths = node.sub_code_blocks[:nil_argument_paths]
              [*many, *one, *(chain(paths).filter_map(&:callee) if paths)]
            end

            def run_again?(node) = LOOPS.any? { node.is_a?(it) } || @retried.key?(node)

            def string_region?(region) = !region.nil? && region.type == :String

            def passed_strings(node)
              arguments = node.sub_code_blocks[:region_arguments]
              arguments ? chain(arguments).map(&:region).select { string_region?(it) } : []
            end

            def made_strings(node)
              return [node.region] if node.is_a?(Compiler::ASTIR::BareRubyAST::InterpolatedStringNode)
              return moves(node).map(&:region) if OWNERS.any? { node.is_a?(it) }

              RECEIVERS.any? { node.is_a?(it) } ? passed_strings(node) : []
            end

            def nodes_in_frame(node)
              node.sub_code_blocks.each_value.flat_map { chain(it) }.flat_map do |child|
                FRAMES.any? { child.is_a?(it) } ? [] : [child, *nodes_in_frame(child)]
              end
            end

            def destinations = @destinations ||= @moves.flat_map(&:destinations)

            def rooms
              owners = @nodes.select { |node| [*RECEIVERS, *OWNERS].any? { node.is_a?(it) } }
              owners.filter_map(&:received_region)
            end

            def captors
              environments = @nodes.grep(Compiler::ASTIR::BareRubyAST::EnvironmentNode)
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

            def frame(node)
              node = node.parent
              node = node.parent until node.nil? || FRAMES.any? { node.is_a?(it) }
              node
            end

            def descendants(node)
              children = node.sub_code_blocks.each_value.flat_map { chain(it) }
              [*children, *children.flat_map { descendants(it) }]
            end

            def chain(terminal)
              nodes = []
              node = terminal.after
              until node.terminal?
                nodes << node
                node = node.after
              end
              nodes
            end
          end
        end
      end
    end
  end
end
