# frozen_string_literal: true

require_relative "../../../pass"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InlineBlocks
          # RunningCode is the code that can run until some code ends: the code itself and the methods, blocks and
          # lambdas that it calls.
          class RunningCode
            def initialize(code, same_literals)
              @same_literals = same_literals
              @targets = {}.compare_by_identity
              @followed = { true => {}.compare_by_identity, false => {}.compare_by_identity }
              waiting = [[code, true]]
              waiting.concat(follow(*waiting.pop)) until waiting.empty?
            end

            def include?(node) = @followed.each_value.any? { |codes| codes.each_key.any? { node.inside?(it) } }

            # Whether a break or a return in this code goes to the target.
            def jump_to?(target) = @targets.key?(target)

            private

            # Returns the code that this code calls, each with whether its yields can run any block.
            def follow(code, any_block)
              followed = @followed.fetch(any_block)
              return [] if followed.key?(code)

              followed[code] = true
              nodes = [code, *code.each_descendant]
              nodes.each { @targets[it.target] = true if leaves?(it, code) }
              nodes.flat_map { called(it, any_block) }
            end

            def leaves?(node, code)
              case node
              when AST::ReturnNode then node.target.nil? || !node.target.inside?(code)
              when AST::BreakNode then node.target.equal?(code) || !node.target.inside?(code)
              else false
              end
            end

            def called(node, any_block)
              return literals(node, any_block) if node.block_call?

              callees = %i[callee nil_callee].filter_map { node.public_send(it) if node.respond_to?(it) }
              callees.map { [it, !block_written?(node)] }
            end

            def literals(node, any_block)
              return [] if node.is_a?(AST::YieldNode) && !any_block

              node.callees.to_a.flat_map { @same_literals.fetch(it, [it]) }.map { [it, true] }
            end

            # The yields of the callee can run the blocks of all its calls, but this call runs only the block written at
            # it, and that block is in the code around the call.
            def block_written?(node) = node.sub_code_blocks[:block]&.after.is_a?(AST::BlockNode)
          end
        end
      end
    end
  end
end
