# frozen_string_literal: true

require_relative "../../../pass"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Tells whether a move in the program visits the objects of a type. A move visits the objects that it moves
          # and the objects that lead to them, and it finds both by their types. A Proc leads to every variable that
          # an environment keeps, since its type does not tell the environment.
          class VisitedTypes
            INSTANCE_VARIABLES = [AST::InstanceVariableReadNode, AST::InstanceVariableTargetNode].freeze

            def initialize(root)
              @members = Hash.new { |members, type| members[type] = [] }
              @captured = []
              @moved = []
              root.each_descendant { collect(it) }
              @moved = @moved.compact.map { AST::TypeName.non_nil(it) }.uniq
            end

            def include?(type) = reached_types([type], []).intersect?(@moved)

            private

            def collect(node)
              case node
              when AST::MovedRegionNode then @moved << node.region.type
              when AST::EnvironmentNode then @captured |= node.variables.filter_map(&:type)
              when *INSTANCE_VARIABLES
                @members[node.enclosing_self_variable.type] |= [node.type].compact
              end
            end

            def reached_types(types, visited)
              types = types.map { AST::TypeName.non_nil(it) }.uniq - visited
              return visited if types.empty?

              reached_types(types.flat_map { parts_of(it) }, visited + types)
            end

            def parts_of(type)
              return [AST::TypeName.element(type)] if AST::TypeName.array?(type)
              return AST::TypeName.ends(type) if AST::TypeName.range?(type)
              return @captured if AST::TypeName.proc?(type)

              @members.fetch(type, [])
            end
          end
        end
      end
    end
  end
end
