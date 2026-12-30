# frozen_string_literal: true

require_relative "../../../pass"
require_relative "../../argument_mismatch"
require_relative "../captured_variables"
require_relative "call_cycles"
require_relative "call_expander"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InlineBlocks
          # BlockInliner stays one class because the conditions of a call read the callees that the traversal
          # is expanding around that call.
          class BlockInliner # rubocop:disable Metrics/ClassLength
            SELF_READERS = [
              AST::InstanceVariableReadNode,
              AST::InstanceVariableTargetNode,
              AST::SuperNode,
              AST::NewInstanceNode,
              AST::ProcCallNode
            ].freeze

            def initialize(root)
              @root = root
              @expanding = []
              @kept_literals = {}.compare_by_identity
            end

            def inline
              keep_calls_of_cycles
              inline_children(@root)
              keep_captured_variables
              nil
            end

            private

            def keep_calls_of_cycles
              calls = @root.each_descendant.select { candidate?(it) }.partition { yields_expandable?(it) }
              CallCycles.new(*calls).kept_calls.each { @kept_literals[literal(it)] = true }
            end

            # Only the variables that the remaining blocks and lambdas capture need an environment.
            def keep_captured_variables
              captures = CapturedVariables.new(@root)
              captured = captures.variables.to_h { [it, true] }.compare_by_identity
              captures.environments.each do |environment|
                variables = environment.variables.select { captured.key?(it) }
                kept = AST::EnvironmentNode.new(span: environment.span, variables:)
                environment.insert_before(kept) if variables.any?
                environment.delete
              end
            end

            def inline_children(node)
              node.sub_code_blocks.each_value do |terminal|
                child = terminal.after
                until child.terminal?
                  child = expandable?(child) ? expand(child) : inline_children(child)
                  child = child.after
                end
              end
              node
            end

            def expandable?(node)
              return false unless candidate?(node) && !@kept_literals.key?(literal(node)) && !recursive?(node)

              yields_expandable?(node)
            end

            # The conditions that the expansions of other calls do not change. The calls to keep are chosen before the
            # first expansion, while a yield can still leave a block later.
            def candidate?(node)
              return false unless node in AST::CallNode[
                callee: AST::MethodDefinitionNode[kind: :def],
                nil_callee: nil,
                nil_failure_class: nil | :NoMethodError,
                safe_navigation: false
              ]

              literal(node) && accepted?(node) && callee_expandable?(node)
            end

            # A lambda that a program writes after & stays a value. The lambda that DesugarBareRubyAST makes for a
            # Symbol, as in list.each(&:show), is the only literal with a positional parameter without a name.
            def literal(call)
              block = call.block.after
              return (block if block.is_a?(AST::BlockNode)) unless block.is_a?(AST::BlockArgumentNode)

              value = block.expression.after
              value if value.is_a?(AST::LambdaNode) && value.positional_parameters.any? { it.variable.name.nil? }
            end

            # A call that its callee does not accept always fails, and expanding it would hide the failure.
            def accepted?(call)
              call.arguments.all?(&:parameter) && omitted_parameters(call).none? { it.value.after.terminal? }
            end

            def omitted_parameters(call)
              passed = call.arguments.map(&:parameter)
              parameters = call.callee.positional_parameters.to_a + call.callee.keyword_parameters.to_a
              parameters.reject { passed.include?(it.variable) }
            end

            # An expanded call does not evaluate the default value of a parameter that it passes an argument for.
            def evaluated_terminals(call) = [*omitted_parameters(call).map(&:value), call.callee.body_scope.body]

            # A yield in a block runs the block of the method when that inner block runs.
            def yields_expandable?(call)
              found = evaluated_nodes(call).select { |node, _| node.is_a?(AST::YieldNode) }
              found.all? { |yield_node, in_block| !in_block && binds?(literal(call), yield_node) }
            end

            def evaluated_nodes(call) = evaluated_terminals(call).flat_map { body_nodes(it, false) }

            def binds?(block, yield_node)
              arguments = yield_node.arguments.to_a
              return ArgumentMismatch.mismatch(block, arguments.map(&:name)).nil? if block.is_a?(AST::LambdaNode)

              accepts?(block, arguments.filter_map(&:name)) && !spreads?(block, arguments)
            end

            def accepts?(block, names)
              required = block.keyword_parameters.to_h { [it.variable.name, it.value.after.terminal?] }
              (names - required.keys).empty? && required.all? { |name, needed| !needed || names.include?(name) }
            end

            def spreads?(block, arguments)
              arguments.size == 1 && arguments.first.name.nil? &&
                (block.positional_parameters.count >= 2 || block.trailing_comma)
            end

            def callee_expandable?(call)
              definition = call.callee
              parameter = definition.block_parameter.after
              return false if definition.forwarding || !(parameter.terminal? || parameter.variable.name.nil?)

              evaluated_nodes(call).none? { |node, _| stops?(node, definition) }
            end

            def body_nodes(terminal, in_block)
              found = []
              terminal.each do |node|
                next if self_scope?(node)

                found << [node, in_block]
                inner = in_block || node.block_literal?
                node.sub_code_blocks.each_value { found.concat(body_nodes(it, inner)) }
              end
              found
            end

            def stops?(node, definition)
              case node
              when AST::ReturnNode then node.target.equal?(definition)
              when AST::LocalVariableReadNode
                definition.block_parameter.any? { it.variable.equal?(node.variable) }
              else reads_self?(node)
              end
            end

            def reads_self?(node)
              case node
              when AST::PrimitiveCallNode
                %i[array_element array_store].include?(node.name)
              when AST::CallNode
                node.name == :block_given? && node.receiver.after.terminal?
              else SELF_READERS.any? { node.is_a?(it) }
              end
            end

            def self_scope?(node)
              node.is_a?(AST::ScopeNode) && (node.variables.after in { name: :self })
            end

            def recursive?(call)
              call.inside?(call.callee) || @expanding.any? { it.equal?(call.callee) }
            end

            # The second literal of a pair can be the first one of a later pair.
            def keep_copied_calls(copies)
              copies.each { |original, copy| @kept_literals[copy] = true if @kept_literals.key?(original) }
            end

            def replace_block_argument(call)
              block = literal(call)
              call.block.after.replace(block.detach) unless block.equal?(call.block.after)
            end

            def expand(call)
              callee = call.callee
              replace_block_argument(call)
              expander = CallExpander.new(call)
              statements = expander.expand
              keep_copied_calls(expander.copies)
              call.replace(statements)
              @expanding.push(callee)
              inline_children(statements)
              @expanding.pop
              statements
            end
          end
        end
      end
    end
  end
end
