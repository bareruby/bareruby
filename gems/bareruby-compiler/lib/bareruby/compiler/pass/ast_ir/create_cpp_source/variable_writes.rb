# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # VariableWrites tells which local variables the program may write while it evaluates a node.
          class VariableWrites
            def initialize(call_graph)
              @call_graph = call_graph
              @writes = call_graph.nodes.grep(AST::LocalVariableTargetNode).concat(call_graph.nodes.grep(AST::RescueNode))
              @writes = @writes.reject { it.completes.nil? }.group_by(&:variable).compare_by_identity
              @writers = {}.compare_by_identity
            end

            def writes?(node, variable)
              return false unless @writes.key?(variable)

              writes_itself?(node, variable) ||
                [node, *@call_graph.nodes_in_frame(node)].any? { calls_writer?(it, variable) }
            end

            # Tells whether a function that the node calls writes the variable, itself or through its own calls.
            def calls_writer?(node, variable)
              writers = writers(variable)
              writers.any? && @call_graph.callees(node).any? { writers.key?(it) }
            end

            private

            def writes_itself?(node, variable)
              frame = @call_graph.frame(node)
              @writes.fetch(variable).any? { it.inside?(node) && @call_graph.frame(it).equal?(frame) }
            end

            # Each call of the function that has the variable makes another one, so its own writes do not count.
            def writers(variable)
              @writers[variable] ||= begin
                owner = @call_graph.frame(variable)
                @call_graph.with_callers(@writes.fetch(variable, []).reject { @call_graph.frame(it).equal?(owner) })
              end
            end
          end
        end
      end
    end
  end
end
