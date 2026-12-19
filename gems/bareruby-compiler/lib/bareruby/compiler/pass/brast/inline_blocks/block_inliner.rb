# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"
require_relative "call_expander"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InlineBlocks
          class BlockInliner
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
              terminals = node.deconstruct_keys(nil).values.grep(Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode)
              terminals.each do |terminal|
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

              node.block.after.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode) && !recursive?(node)
            end

            def recursive?(call)
              definition = call.parent
              definition = definition.parent until definition.nil? || definition.equal?(call.callee)
              !definition.nil? || @expanding.any? { it.equal?(call.callee) }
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
