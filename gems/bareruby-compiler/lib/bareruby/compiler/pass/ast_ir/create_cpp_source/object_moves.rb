# frozen_string_literal: true

require_relative "cpp_types"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # ObjectMoves tells which calls choose one of several regions for the objects that they create, and which
          # objects a method or a loop moves out of its regions.
          class ObjectMoves
            include CppTypes

            INSTANCE_VARIABLES = [
              Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode,
              Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode
            ].freeze

            RECEIVERS = [
              Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode,
              Compiler::ASTIR::BareRubyAST::NewInstanceNode, Compiler::ASTIR::BareRubyAST::WhileNode,
              Compiler::ASTIR::BareRubyAST::UntilNode, Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode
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
              @moves = moved(@nodes.grep(Compiler::ASTIR::BareRubyAST::MovedRegionNode))
              @rooms = rooms.to_h { [it, true] }.compare_by_identity
              @types = holding_types(@moves.filter_map { it.region.type }.map { non_nil_type(it) }.uniq)
              @holders = holder_types
            end

            def any? = @types.any? || @nodes.any? { candidates(it).any? }

            # A move visits the objects of these types, since they are moved or lead to an object that is.
            def movable?(type) = !type.nil? && leads_to?(type, @types)

            def movable_arrays?
              types = @nodes.filter_map { it.type if it.respond_to?(:type) }.uniq
              types.any? { array?(it) && movable?(it) }
            end

            def moves(owner) = moved(chain(owner.moved_regions))

            # The writer moves the objects that these calls and loops receive into this region.
            def room?(region) = @rooms.key?(region)

            # A constant, a class variable, a global variable or an instance variable of a class keeps an object that
            # moves.
            def stored? = destinations.any?(Compiler::ASTIR::BareRubyAST::RootNode)

            def holder?(type) = !type.nil? && @holders.include?(non_nil_type(type))

            # The object that a method took as this parameter keeps an object that moves, whatever the parameter is now.
            def keeps_argument?(parameter) = destinations.any? { it.equal?(parameter) } && assigned?(parameter)

            # The regions of one candidate are passed together, one for each parameter that has a choice.
            def candidates(call)
              arguments = call.sub_code_blocks[:region_arguments]
              return [] if arguments.nil? || BLOCK_CALLS.any? { call.is_a?(it) }

              regions = chain(arguments).group_by(&:parameter).values.select { it.size > 1 }
              regions.map { |choices| choices.map(&:region) }.transpose
            end

            private

            # The bytes of a string have no region, so a String that moves without them would lead to freed memory.
            def moved(nodes) = nodes.reject { it.region.type == :String }

            def destinations = @destinations ||= @moves.flat_map(&:destinations)

            def assigned?(variable)
              @nodes.grep(Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode).any? { it.variable.equal?(variable) }
            end

            def rooms
              owners = @nodes.select { |node| RECEIVERS.any? { node.is_a?(it) } }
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
