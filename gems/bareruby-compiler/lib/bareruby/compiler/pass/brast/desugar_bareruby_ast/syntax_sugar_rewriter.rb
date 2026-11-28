# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class DesugarBareRubyAST
          class SyntaxSugarRewriter
            def initialize(root)
              @root = root
            end

            def rewrite
              rewrite_children(@root) { conditionals(it) }
              nil
            end

            private

            # The sub code blocks come from deconstruct_keys instead of one case per node class,
            # so that a new node class does not need a change here.
            def rewrite_children(node, &rule)
              terminals = node.deconstruct_keys(nil).values.grep(Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode)
              terminals.each do |terminal|
                child = terminal.after
                until child.terminal?
                  rewrite_children(child, &rule)
                  rewritten = rule.call(child)
                  child.replace(rewritten) unless rewritten.equal?(child)
                  child = rewritten.after
                end
              end
            end

            def conditionals(node)
              case node
              in Compiler::ASTIR::BareRubyAST::UnlessNode[span:, predicate:, statements:, else_clause:]
                if_node = Compiler::ASTIR::BareRubyAST::IfNode.new(span:)
                move_chain(predicate, if_node.predicate)
                move_chain(else_clause, if_node.statements)
                move_chain(statements, if_node.subsequent)
                if_node
              else node
              end
            end

            def move_chain(from_terminal, to_terminal)
              node = from_terminal.after
              until node.terminal?
                following = node.after
                to_terminal.insert_before(node.detach)
                node = following
              end
              nil
            end
          end
        end
      end
    end
  end
end
