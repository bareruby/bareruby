# frozen_string_literal: true

require_relative "../../../pass"
require_relative "code_calls"
require_relative "running_code"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InlineBlocks
          # PossibleWays tells whether a jump can leave a source on its way to a target. The callees name only some
          # copies of a literal until the end of an expansion, so it takes the pairs of the originals and their copies.
          class PossibleWays
            def initialize(literal_pairs)
              @code_calls = CodeCalls.new
              @same_literals = {}.compare_by_identity
              add(literal_pairs)
            end

            # A copied clause makes the same calls as its original, which is in the same code, so @code_calls stays.
            def add(literal_pairs)
              # A copy can be the original of a later pair.
              literal_pairs.each do |original, copy|
                @same_literals[copy] = (@same_literals[original] ||= [original]) << copy
              end
              @codes = {}.compare_by_identity
            end

            # A jump leaves the source only if the call or the method that it ends has begun the source.
            def include?(source, target)
              return false unless running_code(source).jump_to?(target)

              ended = target.is_a?(AST::BlockNode) ? target.parent : target
              ended.nil? || running_code(ended).include?(source)
            end

            private

            def running_code(code) = @codes[code] ||= RunningCode.new(code, @code_calls, @same_literals)
          end
        end
      end
    end
  end
end
