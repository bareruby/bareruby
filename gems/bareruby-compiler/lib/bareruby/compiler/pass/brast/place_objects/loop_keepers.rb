# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"
require_relative "evaluation_order"
require_relative "object_references"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Finds which loops keep an object after a run of their body, and which places can still refer to an earlier
          # object when a loop creates the next one.
          class LoopKeepers
            # These nodes evaluate every operand before they use the first one.
            OPERATORS = [
              Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode,
              Compiler::ASTIR::BareRubyAST::NewInstanceNode, Compiler::ASTIR::BareRubyAST::YieldNode,
              Compiler::ASTIR::BareRubyAST::ProcCallNode, Compiler::ASTIR::BareRubyAST::PrimitiveCallNode,
              Compiler::ASTIR::BareRubyAST::RaiseExceptionNode, Compiler::ASTIR::BareRubyAST::ArrayNode,
              Compiler::ASTIR::BareRubyAST::CaseNode
            ].freeze

            def initialize(root)
              @references = ObjectReferences.new(root)
              @orders = {}.compare_by_identity
            end

            # A loop keeps the object when the next run of its body can read a variable that refers to it.
            def loops(call, variables)
              enclosing_loops(call).select { |node| variables.any? { order(call).read_from_start?(node, it) } }
            end

            # The variables that can still be read after the call and can refer to one of the objects.
            def holders(call, variables, objects)
              waiting = waiting_values(call).grep(Compiler::ASTIR::BareRubyAST::LocalVariableReadNode).map(&:variable)
              variables.select do |variable|
                @references.objects_of(variable).intersect?(objects) &&
                  (waiting.include?(variable) || order(call).read_after?(call, variable))
              end
            end

            # Retry runs only the statements of a begin again.
            def enclosing_loops(node)
              frame = enclosing_frame(node)
              loops = []
              until node.equal?(frame)
                name = node.sub_code_block_name
                node = node.parent
                loops << node if repeats?(node, name)
              end
              loops
            end

            private

            def order(call)
              frame = enclosing_frame(call)
              @orders[frame] ||= EvaluationOrder.new(frame)
            end

            # The values that the nodes around the call evaluate before the call and use after it.
            def waiting_values(call)
              frame = enclosing_frame(call)
              values = []
              node = call
              until node.equal?(frame)
                owner = node.parent
                values.concat(earlier_operands(owner, node)) if OPERATORS.any? { owner.is_a?(it) }
                node = owner
              end
              values
            end

            def earlier_operands(owner, node)
              terminals = owner.sub_code_blocks.take_while { |name, _| name != node.sub_code_block_name }.map(&:last)
              operands = terminals.reject { it.after.terminal? }.map(&:before)
              earlier = node.before
              until earlier.terminal?
                operands << (earlier.is_a?(Compiler::ASTIR::BareRubyAST::ArgumentNode) ? earlier.value.before : earlier)
                earlier = earlier.before
              end
              operands
            end

            def enclosing_frame(node)
              node = node.parent
              node = node.parent until node.parent.nil? || frame?(node)
              node
            end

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
              else
                name == :statements && (node.is_a?(Compiler::ASTIR::BareRubyAST::ForNode) ||
                                        node.is_a?(Compiler::ASTIR::BareRubyAST::BeginNode))
              end
            end
          end
        end
      end
    end
  end
end
