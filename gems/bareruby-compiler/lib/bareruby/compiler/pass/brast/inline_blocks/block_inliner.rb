# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"
require_relative "../captured_variables"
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
              Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode,
              Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode,
              Compiler::ASTIR::BareRubyAST::SuperNode,
              Compiler::ASTIR::BareRubyAST::NewInstanceNode,
              Compiler::ASTIR::BareRubyAST::ProcCallNode
            ].freeze

            def initialize(root)
              @root = root
              @expanding = []
            end

            def inline
              inline_children(@root)
              keep_captured_variables
              nil
            end

            private

            # Only the variables that the remaining blocks and lambdas capture need an environment.
            def keep_captured_variables
              captures = CapturedVariables.new(@root)
              captured = captures.variables.to_h { [it, true] }.compare_by_identity
              captures.environments.each do |environment|
                variables = environment.variables.select { captured.key?(it) }
                kept = Compiler::ASTIR::BareRubyAST::EnvironmentNode.new(span: environment.span, variables:)
                environment.insert_before(kept) if variables.any?
                environment.delete
              end
            end

            def inline_children(node)
              terminals(node).each do |terminal|
                child = terminal.after
                until child.terminal?
                  child = expandable?(child) ? expand(child) : inline_children(child)
                  child = child.after
                end
              end
              node
            end

            def expandable?(node)
              return false unless node in Compiler::ASTIR::BareRubyAST::CallNode[
                callee: Compiler::ASTIR::BareRubyAST::MethodDefinitionNode[kind: :def],
                nil_callee: nil,
                nil_failure_class: nil | :NoMethodError,
                safe_navigation: false
              ]

              block = node.block.after
              block.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode) && !recursive?(node) && accepted?(node) &&
                callee_expandable?(node) && block_expandable?(block, node.callee)
            end

            # A call that its callee does not accept always fails, and expanding it would hide the failure.
            def accepted?(call)
              passed = nodes(call.arguments).map(&:parameter)
              callee = call.callee
              parameters = [*nodes(callee.positional_parameters), *nodes(callee.keyword_parameters)]
              required = parameters.select { it.value.after.terminal? }.map(&:variable)
              passed.all? && (required - passed).empty?
            end

            def block_expandable?(block, definition) = yields(definition).all? { binds?(block, it) }

            def yields(definition)
              body_nodes(definition.body.after.body, false).map(&:first).grep(Compiler::ASTIR::BareRubyAST::YieldNode)
            end

            def binds?(block, yield_node)
              arguments = nodes(yield_node.arguments)
              accepts?(block, arguments.filter_map(&:name)) && !spreads?(block, arguments)
            end

            def accepts?(block, names)
              required = nodes(block.keyword_parameters).to_h { [it.variable.name, it.value.after.terminal?] }
              (names - required.keys).empty? && required.all? { |name, needed| !needed || names.include?(name) }
            end

            def spreads?(block, arguments)
              arguments.size == 1 && arguments.first.name.nil? &&
                (nodes(block.positional_parameters).size >= 2 || block.trailing_comma)
            end

            def inside?(node, ancestor)
              node = node.parent until node.nil? || node.equal?(ancestor)
              !node.nil?
            end

            def callee_expandable?(call)
              definition = call.callee
              parameter = definition.block_parameter.after
              return false if definition.forwarding || !(parameter.terminal? || parameter.variable.name.nil?)

              evaluated_terminals(call).flat_map { body_nodes(it, false) }.none? do |node, in_block|
                stops?(node, definition, in_block)
              end
            end

            # A default value moves to the call only when the call leaves its parameter out.
            def evaluated_terminals(call)
              passed = nodes(call.arguments).map(&:parameter)
              callee = call.callee
              parameters = [*nodes(callee.positional_parameters), *nodes(callee.keyword_parameters)]
              [*parameters.reject { passed.include?(it.variable) }.map(&:value), callee.body.after.body]
            end

            def body_nodes(terminal, in_block)
              found = []
              nodes(terminal).each do |node|
                next if self_scope?(node)

                found << [node, in_block]
                inner = in_block || node.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode) ||
                        node.is_a?(Compiler::ASTIR::BareRubyAST::LambdaNode)
                terminals(node).each { found.concat(body_nodes(it, inner)) }
              end
              found
            end

            def stops?(node, definition, in_block)
              case node
              when Compiler::ASTIR::BareRubyAST::ReturnNode then node.target.equal?(definition)
              when Compiler::ASTIR::BareRubyAST::YieldNode then in_block
              when Compiler::ASTIR::BareRubyAST::LocalVariableReadNode
                nodes(definition.block_parameter).any? { it.variable.equal?(node.variable) }
              else reads_self?(node)
              end
            end

            def reads_self?(node)
              case node
              when Compiler::ASTIR::BareRubyAST::PrimitiveCallNode
                %i[array_element array_store].include?(node.name)
              when Compiler::ASTIR::BareRubyAST::CallNode
                node.name == :block_given? && node.receiver.after.terminal?
              else SELF_READERS.any? { node.is_a?(it) }
              end
            end

            def self_scope?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) && (node.variables.after in { name: :self })
            end

            def terminals(node)
              node.deconstruct_keys(nil).values.grep(Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode)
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

            def recursive?(call)
              inside?(call, call.callee) || @expanding.any? { it.equal?(call.callee) }
            end

            def expand(call)
              callee = call.callee
              statements = CallExpander.new(call).expand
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
