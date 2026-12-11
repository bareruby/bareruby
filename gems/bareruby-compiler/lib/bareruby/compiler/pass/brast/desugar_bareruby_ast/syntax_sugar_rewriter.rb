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
              rewrite_children(@root) { rescue_modifier(it) }
              rewrite_children(@root) { inheritance(it) }
              rewrite_children(@root) { attribute_write(it) }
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

            def rescue_modifier(node)
              case node
              in Compiler::ASTIR::BareRubyAST::RescueModifierNode[span:, expression:, rescue_expression:]
                begin_node = Compiler::ASTIR::BareRubyAST::BeginNode.new(span:)
                rescue_node = Compiler::ASTIR::BareRubyAST::RescueNode.new(span:, variable: nil)
                move_chain(expression, begin_node.statements)
                move_chain(rescue_expression, rescue_node.statements)
                begin_node.rescue_clauses.insert_before(rescue_node)
                begin_node
              else node
              end
            end

            def inheritance(node)
              return node unless node in Compiler::ASTIR::BareRubyAST::ClassNode[span:, superclass:, body:]
              return node if superclass.after.terminal?

              call = Compiler::ASTIR::BareRubyAST::CallNode.new(span:, name: :include, safe_navigation: false,
                                                                forwarding: false, attribute_write: false)
              argument = Compiler::ASTIR::BareRubyAST::ArgumentNode.new(span:, name: nil)
              move_chain(superclass, argument.value)
              call.arguments.insert_before(argument)
              body.after.body.insert_after(call)
              node
            end

            # rubocop:disable-next Metrics/MethodLength -- one case builds the call for each kind of target of an assignment
            def attribute_write(node)
              return node unless node in Compiler::ASTIR::BareRubyAST::WriteNode[span:, target:, value:]

              case target.after
              in Compiler::ASTIR::BareRubyAST::AttributeTargetNode[name:, safe_navigation:, receiver:]
                call = Compiler::ASTIR::BareRubyAST::CallNode.new(span:, name: :"#{name}=", safe_navigation:,
                                                                  forwarding: false, attribute_write: true)
              in Compiler::ASTIR::BareRubyAST::IndexTargetNode[receiver:, arguments:]
                call = Compiler::ASTIR::BareRubyAST::CallNode.new(span:, name: :[]=, safe_navigation: false,
                                                                  forwarding: false, attribute_write: true)
                move_chain(arguments, call.arguments)
              else return node
              end
              move_chain(receiver, call.receiver)
              argument = Compiler::ASTIR::BareRubyAST::ArgumentNode.new(span:, name: nil)
              move_chain(value, argument.value)
              call.arguments.insert_before(argument)
              call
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
