# frozen_string_literal: true

require_relative "../../../pass"
require_relative "../../argument_mismatch"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class DesugarBareRubyAST
          # Finds the calls that may run a block that the program passes with &. The names of a call are the ones of its
          # arguments, with nil for each positional argument. The types are not known yet, so the name of a method
          # stands for all its definitions.
          # BlockCalls stays one class because every step from a block to its calls reads the same lists of nodes.
          class BlockCalls # rubocop:disable Metrics/ClassLength
            # The names that the methods of an attribute take, by the ending of the name of the method.
            ATTRIBUTES = {
              attr_reader: { "" => [] }, attr_writer: { "=" => [nil] }, attr_accessor: { "" => [], "=" => [nil] }
            }.freeze

            # The value after the other statements in the parentheses, as in &(count += 1; :succ).
            def self.passed_value(block_argument)
              value = block_argument.expression.last
              value.is_a?(AST::StatementsNode) ? value.body.last : value
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one method sorts the nodes of the tree into the lists that the others read
            def initialize(root)
              nodes = root.each_descendant.to_a
              @definitions = nodes.grep(AST::MethodDefinitionNode).group_by(&:name)
              @calls = nodes.grep(AST::CallNode).group_by(&:name)
              @supers = nodes.grep(AST::SuperNode).group_by { method_name(it) }
              @proc_calls = nodes.grep(AST::ProcCallNode)
              @yields = nodes.grep(AST::YieldNode).group_by(&:block_parameter)
              @reads = nodes.grep(AST::LocalVariableReadNode).group_by(&:variable)
              @assigned = nodes.grep(AST::LocalVariableTargetNode).map(&:variable)
              @instances = nodes.grep(AST::NewInstanceNode)
              passed = nodes.grep(AST::BlockArgumentNode).map { [taker(it), BlockCalls.passed_value(it)] }
              @symbols, @procs = passed.partition { |_, value| value.is_a?(AST::SymbolNode) }
              @forwarding = []
            end

            def names_for(block_argument) = names_from(taker(block_argument))

            # Whether a call of a Proc passes a block, as in proc.call(1) { 2 }.
            def passes_block? = @calls.values_at(*proc_callers).flatten.compact.any? { it.block.any? }

            # Whether the call is lambda(&:show), for the lambda method of the language.
            def passed_to_lambda?(block_argument)
              return false unless block_argument.parent in AST::CallNode[name: :lambda]

              block_argument.expression.last.is_a?(AST::SymbolNode) &&
                @definitions.fetch(:lambda, []).all? { it.kind == :builtin_def }
            end

            # A name without a definition accepts everything, so that the call in the lambda reports the missing method.
            def accept?(name, names)
              accepted = attribute_names(name)
              definitions = @definitions.fetch(name, [])
              return true if accepted.empty? && definitions.empty?

              accepted.include?(names) || definitions.any? { ArgumentMismatch.mismatch(it, names).nil? }
            end

            def takes_block?(name) = @definitions.fetch(name, []).any? { it.block_parameter.any? }

            private

            def names_from(taker)
              uses = [[], [taker]]
              seen = []
              until (takers = uses.last.uniq - seen).empty?
                seen.concat(takers)
                uses = merge([uses, *takers.map { it ? uses_in_method(it) : uses_as_proc }])
              end
              uses.first.map { |names| names.sort_by(&:to_s) }.uniq
            end

            def enclosing_method(node) = node.each_ancestor.find { it.is_a?(AST::MethodDefinitionNode) }

            def method_name(node) = enclosing_method(node)&.name

            def proc_callers = @proc_calls.map { method_name(it) }.uniq

            # The names of the calls that run the block, and the takers that get the block next.
            def merge(uses) = [uses.flat_map(&:first), uses.flat_map(&:last)]

            # The name of the method that takes the block, or nil where the program keeps the block as a Proc.
            def taker(block_argument)
              case block_argument.parent
              in AST::CallNode[name:] then name
              in AST::SuperNode then method_name(block_argument)
              in AST::NewInstanceNode then :initialize
              else nil
              end
            end

            def uses_in_method(name)
              definitions = @definitions.fetch(name, [])
              variables = definitions.flat_map { it.block_parameter.map(&:variable) }
              takers = definitions.any? { it.kind == :builtin_def } ? [nil] : []
              takers << name if @supers.fetch(name, []).any? { it.block.empty? }
              merge([[[], takers], *variables.map { uses_of_variable(it) }])
            end

            def uses_of_variable(variable)
              yielded = @yields.fetch(variable, []).flat_map { names_of(it) }
              merge([[yielded, []], *@reads.fetch(variable, []).map { uses_of_read(it) }])
            end

            def uses_of_read(read)
              case read.parent
              in AST::IfNode if read.sub_code_block_name == :predicate then [[], []]
              in AST::BlockArgumentNode => passed if passed.expression.one? then [[], [taker(passed)]]
              in AST::CallNode[name:] => call if read.sub_code_block_name == :receiver && proc_callers.include?(name)
                [names_of(call), []]
              else [[], [nil]]
              end
            end

            def uses_as_proc
              takers = @procs.reject { |_, value| own_block?(value) }.map(&:first)
              takers.concat(@symbols.map { |_, symbol| symbol.value }) if passes_block?
              [@proc_calls.flat_map { names_of(it) }, takers]
            end

            # A method that passes its own block on passes no other Proc than the ones that its callers pass.
            def own_block?(value)
              return true if value.is_a?(AST::LambdaNode)
              return false unless value.is_a?(AST::LocalVariableReadNode) && !@assigned.include?(value.variable)

              enclosing_method(value)&.block_parameter&.any? { it.variable.equal?(value.variable) }
            end

            def attribute_names(name)
              @calls.values_at(*ATTRIBUTES.keys).flatten.compact.flat_map do |declaration|
                attributes = declaration.arguments.map { it.value.first }.grep(AST::SymbolNode).map(&:value)
                ATTRIBUTES.fetch(declaration.name).select { |ending, _| written?(attributes, ending, name) }.values
              end
            end

            def written?(attributes, ending, name) = attributes.any? { :"#{it}#{ending}" == name }

            def names_of(call)
              names = call.arguments.map(&:name)
              return [names] unless call in { forwarding: true }

              method = enclosing_method(call)
              forwarded = names_to(method.name).map { it.drop(method.positional_parameters.count) }
              forwarded.map { names + it }
            end

            # The names of the calls of a method, for the arguments that its ... forwards.
            def names_to(name)
              return [] if @forwarding.include?(name)

              @forwarding.push(name)
              calls = [*@calls[name], *@supers[name], *(@instances if name == :initialize)].flat_map { names_of(it) }
              takers = @symbols.select { |_, symbol| symbol.value == name }.map(&:first)
              calls.concat(names_through_symbols(calls, takers)) if takers.any?
              @forwarding.pop
              calls
            end

            # A Symbol after & calls the method without the first argument of the block. The Proc of one Symbol may run
            # the Proc of another one, so any number of the first arguments may be gone.
            def names_through_symbols(calls, takers)
              given = calls + takers.flat_map { names_from(it) }
              given.flat_map { |names| (1..names.count(nil)).map { names.drop(it) } }
            end
          end
        end
      end
    end
  end
end
