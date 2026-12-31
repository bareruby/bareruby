# frozen_string_literal: true

require_relative "../../../pass"
require_relative "node_roles"
require_relative "visited_types"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Makes a block or a lambda give nil when nothing uses its value and the object of the value ends with the
          # run that made it. The calls on the way pass the value on, and those that move objects read it.
          class UnusedResults
            def initialize(sites, flows, literals)
              @root = sites.root
              @flows = flows
              @literals = literals
              @callers = {}.compare_by_identity
              sites.calls.each do |call|
                NodeRoles.methods_called(call).each { (@callers[it] ||= []) << call }
              end
            end

            # A move does not read the objects of the types that it does not visit.
            def clear
              read = @literals.select { read_by_callers?(it, {}.compare_by_identity) }
              return if read.empty?

              types = VisitedTypes.new(@root)
              read.select { types.include?(it.return_variable.type) }.each { give_nil(it) }
              nil
            end

            private

            # A program that moves nothing on the way never reads the value, so its literals stay as they are.
            def read_by_callers?(definition, visited)
              return false if visited.key?(definition)

              visited[definition] = true
              calls = @callers.fetch(definition, []).select { NodeRoles.gives_return_value?(it) }
              calls.any? { receives?(it) || read_after?(it, visited) }
            end

            def receives?(call)
              !call.received_region.nil? || call.region_arguments.any? { it.region.type == :String }
            end

            # A definition that moves its objects reads the value that it gives.
            def read_after?(call, visited)
              definition = NodeRoles.definition(call)
              return false unless definition && gives_result?(call, definition)

              definition.moved_regions.any? || read_by_callers?(definition, visited)
            end

            def gives_result?(call, definition)
              _, reached = @flows.flow([call], [])
              reached.key?(NodeRoles.result(definition))
            end

            def give_nil(literal)
              literal.return_variable.type = AST::TypeName.nilable(literal.return_variable.type)
              jumps = literal.each_descendant.select { gives_value?(it, literal) }
              [literal.body_scope.body, *jumps.map(&:value)].each { end_with_nil(it) }
            end

            def gives_value?(node, literal)
              case node
              when AST::NextNode, AST::ReturnNode then node.target.equal?(literal)
              when AST::BreakNode then node.target.equal?(literal) && lambda?(literal)
              else false
              end
            end

            def lambda?(literal)
              literal.is_a?(AST::LambdaNode) || (literal.parent in { callee: { kind: :builtin_def, name: :lambda } })
            end

            # The statement that made the value still runs.
            def end_with_nil(terminal)
              last = terminal.before
              return if last.terminal? || !last.completes

              value = AST::NilNode.new(span: last.span)
              value.completes = true
              terminal.insert_before(value)
            end
          end
        end
      end
    end
  end
end
