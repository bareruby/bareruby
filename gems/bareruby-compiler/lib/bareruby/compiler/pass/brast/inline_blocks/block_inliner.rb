# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"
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
              nil
            end

            private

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
                safe_navigation: false
              ]

              block = node.block.after
              block.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode) && !recursive?(node) &&
                callee_expandable?(node.callee) && block_expandable?(block, node.callee)
            end

            def block_expandable?(block, definition)
              return false unless [block.keyword_parameters, block.block_parameter].all? { it.after.terminal? }
              return false unless yields(definition).all? { binds?(block, it) }

              body_nodes(block.body.after.body, false).none? { |node, _| leaves?(node, block) }
            end

            def yields(definition)
              body_nodes(definition.body.after.body, false).map(&:first).grep(Compiler::ASTIR::BareRubyAST::YieldNode)
            end

            def binds?(block, yield_node)
              arguments = nodes(yield_node.arguments)
              accepts?(block, arguments.filter_map(&:name)) && !spreads?(block, arguments) &&
                arguments.count { it.name.nil? } >= nodes(block.positional_parameters).size
            end

            def accepts?(block, names)
              required = nodes(block.keyword_parameters).to_h { [it.variable.name, it.value.after.terminal?] }
              (names - required.keys).empty? && required.all? { |name, needed| !needed || names.include?(name) }
            end

            def spreads?(block, arguments)
              arguments.size == 1 && arguments.first.name.nil? &&
                (nodes(block.positional_parameters).size >= 2 || block.trailing_comma)
            end

            def leaves?(node, block)
              case node
              when Compiler::ASTIR::BareRubyAST::LocalVariableReadNode,
                   Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode then true
              when Compiler::ASTIR::BareRubyAST::BreakNode, Compiler::ASTIR::BareRubyAST::NextNode,
                   Compiler::ASTIR::BareRubyAST::ReturnNode, Compiler::ASTIR::BareRubyAST::RetryNode
                !inside?(node.target, block.body.after)
              else false
              end
            end

            def inside?(node, ancestor)
              node = node.parent until node.nil? || node.equal?(ancestor)
              !node.nil?
            end

            def callee_expandable?(definition)
              parameter = definition.block_parameter.after
              return false if definition.forwarding || !(parameter.terminal? || parameter.variable.name.nil?)

              body_nodes(definition.body.after.body, false).none? do |node, in_block|
                stops?(node, definition, in_block)
              end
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
