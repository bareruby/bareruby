# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # Tells which element of an array each parameter of a block takes. Ruby gives elements to the parameters
          # without a default value first, and an array that is too short leaves them nil.
          class ElementBinding
            # The block names the C++ variables that hold the counts.
            def initialize(parameters, array, nilable)
              @parameters = parameters
              @optional = parameters.reject { it.value.after.terminal? }
              @array = array
              @nilable = nilable
              @length = yield "length"
              @taken = yield "taken" if @optional.any? && !@optional.last.equal?(parameters.last)
            end

            # The number of the elements and the number of the ones left for the parameters with a default value, which
            # only the parameters after those need.
            def counts
              length = "#{"#{@array} == nullptr ? 0 : " if @nilable}#{@array}->length"
              @taken ? { @length => length, @taken => count_taken } : { @length => length }
            end

            def condition(parameter)
              return "#{@taken} > #{place(@optional, parameter)}" if @taken && place(@optional, parameter)

              "#{@length} > #{position(parameter)}"
            end

            def element(parameter) = "#{@array}->elements[#{position(parameter)}]"

            # Nil in place of the array is the value of the first parameter, so that one takes no default value then.
            def default_condition(parameter)
              "#{@array} != nullptr" if @nilable && @optional == @parameters && parameter.equal?(@parameters.first)
            end

            private

            def count_taken
              required = @parameters.size - @optional.size
              "#{@length} < #{required} ? 0 : " \
                "#{@length} < #{@parameters.size} ? #{@length} - #{required} : #{@optional.size}"
            end

            def position(parameter)
              index = place(@parameters, parameter)
              return index unless @taken && index > place(@parameters, @optional.last)

              "#{index - @optional.size} + #{@taken}"
            end

            def place(parameters, parameter) = parameters.index { it.equal?(parameter) }
          end
        end
      end
    end
  end
end
