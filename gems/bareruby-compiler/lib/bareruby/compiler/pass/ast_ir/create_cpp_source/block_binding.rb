# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # Tells which values of a yield or a Proc call the parameters of one block take.
          class BlockBinding
            # The values by the variable that takes each one, and the array whose elements the positional parameters
            # take instead, with its type.
            attr_reader :values, :array, :array_type

            # A block takes any number of positional arguments, unless it is the block of a lambda.
            def self.loose?(definition)
              definition.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode) &&
                !(definition.parent in { callee: { kind: :builtin_def, name: :lambda } })
            end

            def initialize(call, literal)
              @parameters = nodes(literal.positional_parameters)
              @keywords = nodes(literal.keyword_parameters)
              passed = nodes(call.arguments)
              @array_type = destructured_type(passed) if destructures?(literal)
              @array = passed.first.value.before if @array_type
              @values = [*(bind(passed) unless @array), *bind_block(call, literal)].to_h.compare_by_identity
            end

            # The values that the C++ function takes, without the ones that Ruby evaluates and drops.
            def taken = [*@values.values, *@array]

            # The parameters whose default values the block always takes. The number of elements of an array decides at
            # run time for the positional ones.
            def omitted
              [*(@parameters unless @array), *@keywords].select { default?(it) }.reject { @values.key?(it.variable) }
            end

            # Calls of the same variant reach one C++ function.
            def variant = [*@values.keys, *@array_type]

            private

            def destructures?(literal)
              BlockBinding.loose?(literal) && (@parameters.size >= 2 || literal.trailing_comma)
            end

            def destructured_type(arguments)
              return unless arguments.size == 1 && arguments.first.name.nil?

              type = value_type(arguments.first.value.before)
              type if type&.start_with?("Array[")
            end

            def value_type(node)
              case node
              in Compiler::ASTIR::BareRubyAST::WriteNode then value_type(node.value.before)
              in Compiler::ASTIR::BareRubyAST::PrimitiveCallNode[name: :array_store]
                value_type(node.arguments.before.value.before)
              in Compiler::ASTIR::BareRubyAST::PrimitiveCallNode[name: :array_element] then element_type(node)
              in { type: } then type
              else nil
              end
            end

            # An index outside the array reads nil.
            def element_type(node)
              node = node.parent until node.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              type = nodes(node.body.after.variables).find { it.name == :self }.type[/\AArray\[(.*)\]\??\z/, 1]
              type.end_with?("?") ? type : "#{type}?"
            end

            def bind(arguments)
              names, positional = arguments.partition(&:name)
              names = names.to_h { [it.name, it] }
              bound = [*filled_parameters(positional.size).zip(positional),
                       *@keywords.map { [it, names[it.variable.name]] }]
              bound.select(&:last).map { |parameter, argument| [parameter.variable, argument.value.before] }
            end

            # A yield has no way to pass a block.
            def bind_block(call, literal)
              passed = call.sub_code_blocks[:block]&.after
              return [] unless passed.is_a?(Compiler::ASTIR::BareRubyAST::BlockArgumentNode)

              nodes(literal.block_parameter).map { [it.variable, passed.expression.before] }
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
