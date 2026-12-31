# frozen_string_literal: true

require_relative "../../../pass"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InlineBlocks
          # CodeCalls finds the calls and the jumps in a piece of code. Many ways run the same methods and blocks, so it
          # looks at each code once.
          class CodeCalls
            def initialize
              @found = {}.compare_by_identity
            end

            # targets: the targets of the breaks and returns that leave the code.
            # calls: the methods, blocks and lambdas that the code calls, each with whether its yields run any block.
            # yielded: the same for the blocks that the yields in the code run.
            def fetch(code) = @found[code] ||= find([code, *code.each_descendant], code)

            private

            def find(nodes, code)
              yields, others = nodes.partition { it.is_a?(AST::YieldNode) }
              {
                targets: nodes.select { leaves?(it, code) }.map(&:target),
                calls: others.flat_map { it.block_call? ? literals(it) : methods(it) }.uniq,
                yielded: yields.flat_map { literals(it) }.uniq
              }.freeze
            end

            def leaves?(node, code)
              case node
              when AST::ReturnNode then node.target.nil? || !node.target.inside?(code)
              when AST::BreakNode then node.target.equal?(code) || !node.target.inside?(code)
              else false
              end
            end

            def methods(node)
              callees = %i[callee nil_callee].filter_map { node.public_send(it) if node.respond_to?(it) }
              callees.map { [it, !block_written?(node)] }
            end

            def literals(node) = node.callees.to_a.map { [it, true] }

            # The yields of the callee can run the blocks of all its calls, but this call runs only the block written at
            # it, and that block is in the code around the call.
            def block_written?(node) = node.sub_code_blocks[:block]&.after.is_a?(AST::BlockNode)
          end
        end
      end
    end
  end
end
