# frozen_string_literal: true

require_relative "cpp_types"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # ObjectMoves tells which calls choose one of several regions for the objects that they create, and which
          # objects a method or a loop moves out of its regions.
          class ObjectMoves # rubocop:disable Metrics/ClassLength -- one class tells everything about the moves
            include CppTypes

            INSTANCE_VARIABLES = [
              Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode,
              Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode
            ].freeze

            RECEIVERS = [
              Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode,
              Compiler::ASTIR::BareRubyAST::NewInstanceNode, Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode,
              Compiler::ASTIR::BareRubyAST::RaiseExceptionNode, Compiler::ASTIR::BareRubyAST::FailureNode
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
              Compiler::ASTIR::BareRubyAST::ArrayNode, Compiler::ASTIR::BareRubyAST::RangeNode
            ].freeze

            LITERALS = [Compiler::ASTIR::BareRubyAST::ArrayNode, Compiler::ASTIR::BareRubyAST::RangeNode].freeze

            BLOCK_CALLS = [Compiler::ASTIR::BareRubyAST::YieldNode, Compiler::ASTIR::BareRubyAST::ProcCallNode].freeze

            # The type of each instance variable, found by the type of its object and its name.
            attr_reader :member_types

            # The types of the objects that the program lists while it runs, since they take an object that moves.
            attr_reader :holders

            def initialize(root)
              @nodes = descendants(root)
              @member_types = types_of_members
              @moves = @nodes.grep(Compiler::ASTIR::BareRubyAST::MovedRegionNode)
              @retried = retried_begins
              @rooms = rooms.to_h { [it, true] }.compare_by_identity
              @moved_types = @moves.filter_map { it.region.type }.map { non_nil_type(it) }.uniq
              @types = holding_types(@moved_types)
              @holders = holder_types
            end

            def any?
              return true if @types.any? || @nodes.any? { candidates(it).any? }

              @nodes.grep(Compiler::ASTIR::BareRubyAST::InterpolatedStringNode).any? { made_again?(it) }
            end

            # An object of this type may leave the region where the program made it.
            def moved?(type) = @moved_types.include?(type)

            # A move visits the objects of these types, since they are moved or lead to an object that is.
            def movable?(type) = !type.nil? && leads_to?(type, @types)

            def movable_arrays?
              types = @nodes.filter_map { it.type if it.respond_to?(:type) }.uniq
              types.any? { array?(it) && movable?(it) }
            end

            def moves(owner) = chain(owner.moved_regions)

            # The loops and the begins move objects at the end of a run, before their code runs again.
            def repeats?(owner) = OWNERS.any? { owner.is_a?(it) } && moves(owner).any?

            # The writer moves the objects that these nodes receive into this region.
            def room?(region) = @rooms.key?(region)

            # A constant, a class variable, a global variable or an instance variable of a class keeps an object that
            # moves.
            def stored? = destinations.any?(Compiler::ASTIR::BareRubyAST::RootNode)

            def holder?(type) = !type.nil? && @holders.include?(non_nil_type(type))

            # The callee moves the bytes of a string that it makes in a region of the caller.
            def receives?(node)
              return false unless RECEIVERS.any? { node.is_a?(it) }

              !node.received_region.nil? || passed_strings(node).any?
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
              arguments = call.sub_code_blocks[:region_arguments]
              return [] if arguments.nil? || BLOCK_CALLS.any? { call.is_a?(it) }

              regions = chain(arguments).group_by(&:parameter).values.select { it.size > 1 }
              regions.map { |choices| choices.map(&:region) }.transpose
            end

            private

            def retried_begins
              retries = @nodes.grep(Compiler::ASTIR::BareRubyAST::RetryNode)
              retries.to_h { [it.target, true] }.compare_by_identity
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

            def holder_types
              stores = @nodes.select { |node| HOLDERS.any? { node.is_a?(it) } && node.records_holder }
              types = stores.map { |node| LITERALS.any? { node.is_a?(it) } ? node.type : self_type(node) }
              types.map { non_nil_type(it) }.uniq.reject { class_value?(it) }.select { movable?(it) }
            end

            def types_of_members
              variables = @nodes.select { |node| node.type if INSTANCE_VARIABLES.any? { node.is_a?(it) } }
              variables.to_h { [[self_type(it), it.name], it.type] }
            end

            def self_type(node)
              parent = node.parent
              scope = parent.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode) ? parent.body.after : parent
              return self_type(parent) unless scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode)

              case scope.variables.after
              in { name: :self, type: } then type
              else self_type(parent)
              end
            end

            def holding_types(types)
              holders = @member_types.filter_map { |(holder, _name), type| holder if leads_to?(type, types) }
              (holders - types).empty? ? types : holding_types(types | holders)
            end

            def leads_to?(type, types)
              type = non_nil_type(type)
              types.include?(type) || part_types(type).any? { leads_to?(it, types) }
            end

            def part_types(type)
              return [element_type(type)] if array?(type)

              range?(type) ? end_types(type) : []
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
