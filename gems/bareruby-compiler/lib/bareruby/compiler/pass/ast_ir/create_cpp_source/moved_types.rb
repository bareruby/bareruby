# frozen_string_literal: true

require_relative "cpp_types"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # MovedTypes tells the types of the objects that move and of the objects that lead to them. The environment of
          # a closure is one of these objects.
          class MovedTypes # rubocop:disable Metrics/ClassLength -- one class follows every type to its members
            include CppTypes

            INSTANCE_VARIABLES = [
              Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode,
              Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode
            ].freeze

            FRAMES = [
              Compiler::ASTIR::BareRubyAST::MethodDefinitionNode, Compiler::ASTIR::BareRubyAST::BlockNode,
              Compiler::ASTIR::BareRubyAST::LambdaNode
            ].freeze

            STORAGES = [
              Compiler::ASTIR::BareRubyAST::GlobalVariableTargetNode,
              Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode, Compiler::ASTIR::BareRubyAST::ConstantTargetNode
            ].freeze

            LITERALS = [Compiler::ASTIR::BareRubyAST::ArrayNode, Compiler::ASTIR::BareRubyAST::RangeNode].freeze

            # The type of each instance variable, found by the type of its object and its name, and the type of each
            # captured variable, found by the type of its environment and the variable.
            attr_reader :member_types

            # The types of the objects that the program lists while it runs, since they take an object that moves.
            attr_reader :holders

            def initialize(nodes, moves, stores)
              @nodes = nodes
              @moves = moves
              @moved_types = moves.filter_map { it.region.type }.map { non_nil_type(it) }.uniq
              @environments = nodes.grep(Compiler::ASTIR::BareRubyAST::EnvironmentNode)
              find_types(stores)
              return if environments_followed?

              # An environment that no move reaches needs no pointer for the moves.
              @environments = []
              find_types(stores)
            end

            def any? = @types.any?

            # An object of this type may leave the region where the program made it.
            def moved?(type) = @moved_types.include?(type)

            # A move visits the objects of these types, since they are moved or lead to an object that is.
            def movable?(type) = !type.nil? && leads_to?(type, @types)

            def holder?(type) = !type.nil? && @holders.include?(non_nil_type(type))

            # A move follows a Proc to one of these environments.
            def movable_environments = @environments.select { movable?(environment_type(it)) }

            def arrays?
              types = @nodes.filter_map { it.type if it.respond_to?(:type) }.uniq
              types.any? { array?(it) && movable?(it) }
            end

            private

            def find_types(stores)
              @member_types = types_of_members
              @types = holding_types(@moved_types)
              @holders = holder_types(stores)
            end

            def environments_followed?
              types = @environments.map { environment_type(it) }
              types.any? && types.intersect?(followed_types(start_types.uniq, []))
            end

            # The types of the values that the moves start from.
            def start_types
              destinations = @moves.flat_map(&:destinations)
              variables = destinations.grep(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)
              values = @moves.map(&:parent).uniq(&:object_id).flat_map { value_types(it) }
              raised = @nodes.grep(Compiler::ASTIR::BareRubyAST::RaiseExceptionNode).map(&:exception_class)
              stored = destinations.any?(Compiler::ASTIR::BareRubyAST::RootNode) ? stored_types : []
              [*@moved_types, *@holders, *variables.map(&:type), *values, *raised, *stored].compact
            end

            # A return inside a loop takes the value of the method out of the loop.
            def value_types(owner)
              return [owner.return_variable.type] if FRAMES.any? { owner.is_a?(it) }
              return [] if owner.parent.nil?

              [*(owner.type if owner.respond_to?(:type)), *value_types(owner.parent)]
            end

            def stored_types
              targets = @nodes.select { |node| STORAGES.any? { node.is_a?(it) } }
              [*targets.map(&:type), *@member_types.keys.map(&:first).select { class_value?(it) }]
            end

            def followed_types(types, visited)
              types = types.map { non_nil_type(it) }.uniq - visited
              return visited if types.empty?

              members = @member_types.select { |(holder, _name), _type| types.include?(holder) }.values
              followed_types([*members, *types.flat_map { part_types(it) }], visited + types)
            end

            def holder_types(stores)
              types = stores.map { holder_type(it) }
              types.map { non_nil_type(it) }.uniq.reject { class_value?(it) }.select { movable?(it) }
            end

            def holder_type(store)
              case store
              when *LITERALS then store.type
              when Compiler::ASTIR::BareRubyAST::EnvironmentNode then environment_type(store)
              else self_type(store)
              end
            end

            def types_of_members
              variables = @nodes.select { |node| node.type if INSTANCE_VARIABLES.any? { node.is_a?(it) } }
              captured = @environments.map { environment_members(it) }
              variables.to_h { [[self_type(it), it.name], it.type] }.merge(*captured)
            end

            def environment_members(environment)
              type = environment_type(environment)
              variables = environment.variables.select { it.sub_code_block_name == :variables && it.type }
              members = variables.to_h { [[type, it], it.type] }
              members[[type, :outer]] = environment_type(environment.outer) if environment.outer
              members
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
              return @environments.map { environment_type(it) } if proc?(type)

              range?(type) ? end_types(type) : []
            end
          end
        end
      end
    end
  end
end
