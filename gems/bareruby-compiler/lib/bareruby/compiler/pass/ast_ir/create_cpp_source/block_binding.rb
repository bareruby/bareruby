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
              @parameters = nodes(literal.positional_parameters)
              @keywords = nodes(literal.keyword_parameters)
              @arguments = bind(nodes(yield_node.arguments))
            end

            # The parameters whose default values the block takes.
            def omitted
              [*@parameters, *@keywords].select { default?(it) }.reject { @arguments.key?(it.variable) }
            end

            # Yields of the same variant call one C++ function.
            def variant = @arguments.keys

            private

            def bind(arguments)
              names, positional = arguments.partition(&:name)
              names = names.to_h { [it.name, it] }
              bound = [*filled_parameters(positional.size).zip(positional),
                       *@keywords.map { [it, names[it.variable.name]] }]
              bound.select(&:last).to_h { |parameter, argument| [parameter.variable, argument] }.compare_by_identity
            end

            # Ruby gives values to the parameters without a default value first.
            def filled_parameters(count)
              optional = @parameters.select { default?(it) }
              omitted = optional.drop([count - (@parameters.size - optional.size), 0].max)
              @parameters.reject { |parameter| omitted.any? { it.equal?(parameter) } }
            end

            def default?(parameter) = !parameter.value.after.terminal?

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
