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
            def initialize(code, code_calls, same_literals)
              @code_calls = code_calls
              @same_literals = same_literals
              @targets = {}.compare_by_identity
              @followed = { true => {}.compare_by_identity, false => {}.compare_by_identity }
              waiting = [[code, true]]
              waiting.concat(follow(*waiting.pop)) until waiting.empty?
            end

            def include?(node)
              [node, *node.each_ancestor].any? { |code| @followed.each_value.any? { it.key?(code) } }
            end

            # Whether a break or a return in this code goes to the target.
            def jump_to?(target) = @targets.key?(target)

            private

            def follow(code, any_block)
              followed = @followed.fetch(any_block)
              return [] if followed.key?(code)

              followed[code] = true
              found = @code_calls.fetch(code)
              found[:targets].each { @targets[it] = true }
              called = any_block ? found[:calls] + found[:yielded] : found[:calls]
              called.flat_map { |callee, any| @same_literals.fetch(callee, [callee]).map { [it, any] } }
            end
          end
        end
      end
    end
  end
end
