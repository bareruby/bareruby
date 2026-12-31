# frozen_string_literal: true

require_relative "../../../pass"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Gives the chains around a node from the innermost to the outermost.
          class EnclosingChains
            def initialize(root)
              @retried = {}.compare_by_identity
              root.each_descendant { @retried[it.target] = true if it.is_a?(AST::RetryNode) }
            end

            def innermost(nodes) = nodes.map { of(it) }.reduce(:&).first

            def of(node)
              terminals = []
              until node.parent.nil?
                terminals << node.parent.sub_code_blocks.fetch(node.sub_code_block_name)
                node = node.parent
                next unless node.is_a?(AST::ParameterNode)

                # The default value of a parameter is evaluated before the first statement of the body.
                drop_chains_run_once(terminals) if node.parent.is_a?(AST::MethodDefinitionNode)
                node = node.parent.body_scope
                terminals << node.body
              end
              terminals
            end

            private

            # What a loop, a block, or a lambda in the default value makes keeps the chain that runs with it.
            def drop_chains_run_once(terminals)
              terminals.pop until terminals.empty? || runs_apart?(terminals.last.parent)
            end

            # Whether what is in the node can run again, or at another time than what is around the node.
            def runs_apart?(node) = node.frame? || node.loop? || @retried.key?(node)
          end
        end
      end
    end
  end
end
