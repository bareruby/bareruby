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
                  child = expand(child) if expandable?(child)
                  inline_children(child)
                  child = child.after
                end
              end
            end

            def expandable?(node)
              (node in Compiler::ASTIR::BareRubyAST::CallNode[
                callee: Compiler::ASTIR::BareRubyAST::MethodDefinitionNode[kind: :def]
              ]) && node.block.after.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode)
            end

            def expand(call)
              statements = CallExpander.new(call).expand
              call.replace(statements)
              statements
            end
          end
        end
      end
    end
  end
end
