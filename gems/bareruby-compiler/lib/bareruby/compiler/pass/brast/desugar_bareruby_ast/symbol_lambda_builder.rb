# frozen_string_literal: true

require_relative "../../../pass"
require_relative "../../argument_mismatch"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class DesugarBareRubyAST
          # Builds the lambda that takes the place of the Symbol in list.each(&:show), ->(receiver) { receiver.show }.
          # The one that Ruby makes takes any arguments. BareRuby has no parameter for any number of arguments, so this
          # one takes the arguments of the calls that may run it. For a call with one argument and one with two, it is
          #   ->(receiver, argument = (omitted = 1; nil)) { omitted ? receiver.show : receiver.show(argument) }
          class SymbolLambdaBuilder
            def initialize(block_argument, symbol, block_calls)
              @symbol = symbol
              @span = symbol.span
              @calls = block_calls.names_for(block_argument).select { it.include?(nil) }
              @accepted = accepted_calls(block_calls)
              @passes_block = block_calls.passes_block? && block_calls.takes_block?(symbol.value)
              @scope = AST::ScopeNode.new(span: @span)
              @lambda = AST::LambdaNode.new(span: @span, return_variable: variable(nil))
              @omissions = {}
            end

            def build
              @lambda.body.insert_before(@scope)
              add_positional_parameters
              add_keyword_parameters
              @lambda.block_parameter.insert_before(parameter(nil)) if @passes_block
              @scope.body.insert_before(body)
              @lambda
            end

            private

            # When the method accepts none of the calls, the lambda takes them all so that the call of the method fails.
            def accepted_calls(block_calls)
              accepted = @calls.select { block_calls.accept?(@symbol.value, it.drop(1)) }
              return accepted if accepted.any?

              @calls.any? ? @calls : [[nil]]
            end

            def variable(name)
              variable = AST::VariableDefinitionNode.new(span: nil, name:)
              @scope.variables.insert_before(variable)
              variable
            end

            def parameter(name) = AST::ParameterNode.new(span: @span, variable: variable(name))

            def add_positional_parameters
              least, most = @accepted.map { it.count(nil) }.minmax
              most.times { add_parameter(@lambda.positional_parameters, nil, it < least) }
            end

            def add_keyword_parameters
              keywords = @accepted.map(&:compact)
              required = keywords.reduce(:&)
              keywords.flatten.uniq.each { add_parameter(@lambda.keyword_parameters, it, required.include?(it)) }
            end

            def add_parameter(terminal, name, required)
              terminal.insert_before(required ? parameter(name) : optional_parameter(name))
            end

            # The default value records the omission in a variable, because a call may pass nil for the parameter. The
            # variable holds a number, because the type of true does not tell which branch a program never runs.
            def optional_parameter(name)
              parameter = parameter(name)
              @omissions[parameter] = variable(nil)
              write = AST::WriteNode.new(span: @span)
              write.target.insert_before(AST::LocalVariableTargetNode.new(span: @span, variable: @omissions[parameter]))
              write.value.insert_before(AST::IntegerNode.new(span: @span, value: 1))
              [write, AST::NilNode.new(span: @span)].each { parameter.value.insert_before(it) }
              parameter
            end

            # The calls with more arguments come first, so the first one whose arguments are all there is the call that
            # runs the lambda.
            def body
              taken = @calls.select { ArgumentMismatch.mismatch(@lambda, it).nil? } | [@accepted.min_by(&:size)]
              taken.sort_by(&:size).map { parameters(it) }.reduce(nil) do |shorter, parameters|
                shorter ? choice(shorter, parameters) : method_call(parameters)
              end
            end

            def parameters(names)
              positional = @lambda.positional_parameters.first(names.count(nil))
              positional + @lambda.keyword_parameters.select { names.include?(it.variable.name) }
            end

            def choice(shorter, parameters)
              omissions = parameters.filter_map { @omissions[it] }.map { read(it) }
              branch = AST::IfNode.new(span: @span)
              branch.predicate.insert_before(omissions.reduce { |left, right| either(left, right) })
              branch.statements.insert_before(shorter)
              branch.subsequent.insert_before(method_call(parameters))
              branch
            end

            def either(left, right)
              either = AST::OrNode.new(span: @span)
              either.left.insert_before(left)
              either.right.insert_before(right)
              either
            end

            def read(variable) = AST::LocalVariableReadNode.new(span: @span, variable:)

            # A name such as value= is not an assignment here, so the value is the one that the method returns.
            def method_call(parameters)
              receiver, *passed = parameters
              call = AST::CallNode.new(
                span: @span, name: @symbol.value, safe_navigation: false, forwarding: false, attribute_write: false
              )
              call.receiver.insert_before(read(receiver.variable))
              passed.each { call.arguments.insert_before(argument(it.variable)) }
              call.block.insert_before(block_argument) if @passes_block
              call
            end

            def argument(variable)
              argument = AST::ArgumentNode.new(span: @span, name: variable.name)
              argument.value.insert_before(read(variable))
              argument
            end

            def block_argument
              block_argument = AST::BlockArgumentNode.new(span: @span)
              block_argument.expression.insert_before(read(@lambda.block_parameter.first.variable))
              block_argument
            end
          end
        end
      end
    end
  end
end
