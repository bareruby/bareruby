# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"
require_relative "evaluation_order"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Finds which loops keep an object after a run of their body.
          class LoopKeepers
            def initialize
              @orders = {}.compare_by_identity
            end

            # A loop keeps the object when the next run of its body can read a variable that refers to it.
            def loops(call, variables)
              enclosing_loops(call).select { |node| variables.any? { order(call).read_from_start?(node, it) } }
            end

            # The loops whose body can run again after the node. Retry runs the statements of a begin again, and a
            # rescue clause can run again after them. Retry skips the ensure clauses of its begin, so nothing in the
            # begin runs again after one of them.
            def enclosing_loops(node)
              frame = enclosing_frame(node)
              loops = []
              until node.equal?(frame)
                name = node.sub_code_block_name
                node = node.parent
                node = node.parent if name == :ensure_clauses
                loops << node if repeats?(node, name) && order(node).starts_again?(node)
              end
              loops
            end

            def order(call)
              frame = enclosing_frame(call)
              @orders[frame] ||= EvaluationOrder.new(frame)
            end

            def enclosing_frame(node)
              node = node.parent
              node = node.parent until node.parent.nil? || frame?(node)
              node
            end

            private

            def frame?(node)
              case node
              when Compiler::ASTIR::BareRubyAST::MethodDefinitionNode, Compiler::ASTIR::BareRubyAST::BlockNode,
                   Compiler::ASTIR::BareRubyAST::LambdaNode
                true
              else false
              end
            end

            def repeats?(node, name)
              case node
              when Compiler::ASTIR::BareRubyAST::WhileNode, Compiler::ASTIR::BareRubyAST::UntilNode then true
              when Compiler::ASTIR::BareRubyAST::ForNode then name == :statements
              when Compiler::ASTIR::BareRubyAST::BeginNode then %i[statements rescue_clauses].include?(name)
              else false
              end
            end
          end
        end
      end
    end
  end
end
