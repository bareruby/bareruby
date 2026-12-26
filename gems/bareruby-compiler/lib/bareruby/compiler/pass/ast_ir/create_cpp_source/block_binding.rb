# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # Tells which arguments of a yield the parameters of one block take.
          class BlockBinding
            # The arguments by the variable that takes each one.
            attr_reader :arguments

            def initialize(yield_node, literal)
              @arguments = bind(nodes(yield_node.arguments), nodes(literal.positional_parameters))
            end

            # Yields of the same variant call one C++ function.
            def variant = @arguments.keys

            private

            def bind(positional, parameters)
              parameters.map(&:variable).zip(positional).to_h.compact.compare_by_identity
            end

            def nodes(terminal)
              nodes = []
              node = terminal.after
              until node.terminal?
                nodes << node
                node = node.after
              end
              nodes
            end
          end
        end
      end
    end
  end
end
