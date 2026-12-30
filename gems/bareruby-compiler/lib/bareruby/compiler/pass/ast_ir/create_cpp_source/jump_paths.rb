# frozen_string_literal: true

require_relative "passing_jump"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # The value of a jump that an ensure clause ends goes nowhere. InferTypes leaves the type of such a value out
          # of the type at the target, so no variable of that type can hold it. JumpPaths follows each jump through the
          # calls and tells whether its value arrives.
          class JumpPaths
            def initialize(leaving_code)
              @leaving_code = leaving_code
              @passing = Hash.new { |table, call| table[call] = {}.compare_by_identity }.compare_by_identity
              @calls = leaving_code.jumps.to_h { [it, following_calls(it, it)] }.compare_by_identity
            end

            # Tells whether the value of the jump arrives at the target.
            def arrives?(jump)
              return !@leaving_code.ended?(jump, jump.target) unless @leaving_code.leaves?(jump)

              arrival?(jump, @calls.fetch(jump))
            end

            # Tells whether the value of any jump arrives at the target.
            def takes_value?(target)
              @leaving_code.jumps.any? { @leaving_code.target(it).equal?(target) && arrives?(it) }
            end

            # Tells whether the value of a jump to the target that comes out of the call arrives there.
            def passes?(call, target)
              @passing[call].fetch(target) do
                jumps = @leaving_code.jumps_out(call).select { @leaving_code.target(it).equal?(target) }
                @passing[call][target] = jumps.any? { arrival?(it, [call, *following_calls(it, call)]) }
              end
            end

            # Tells whether a call that the jump ends also ends with a jump whose value arrives at the target.
            def read?(jump)
              return true if jump.is_a?(PassingJump)

              @calls.fetch(jump).any? { passes?(it, @leaving_code.target(jump)) }
            end

            private

            def arrival?(jump, calls)
              target = @leaving_code.target(jump)
              calls.any? { @leaving_code.arrives?(it, target) && !@leaving_code.ended?(it, target) }
            end

            # The calls that the jump ends after it leaves the place of the node.
            def following_calls(jump, node)
              calls = {}.compare_by_identity
              waiting = [node]
              while (place = waiting.shift)
                next unless goes_on?(jump, place)

                found = @leaving_code.calls_ended_by(jump, @leaving_code.frame(place)).reject { calls.key?(it) }
                found.each { calls[it] = true }
                waiting.concat(found)
              end
              calls.keys
            end

            def goes_on?(jump, place)
              target = @leaving_code.target(jump)
              return false if @leaving_code.ended?(place, target)

              place.equal?(jump) || !@leaving_code.arrives?(place, target) || @leaving_code.repeated?(target)
            end
          end
        end
      end
    end
  end
end
