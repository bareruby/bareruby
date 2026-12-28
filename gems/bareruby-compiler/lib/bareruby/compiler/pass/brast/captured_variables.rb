# frozen_string_literal: true

require_relative "../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        # Finds the variables outside each block and each lambda that its nodes use, and the environments in the tree.
        class CapturedVariables
          attr_reader :environments

          def initialize(root)
            @captured = {}.compare_by_identity
            @environments = []
            find_captures(root)
          end

          def variables = @captured.values.flatten(1).uniq

          def each_literal(&) = @captured.each(&)

          private

          def each_node(node, &)
            yield node
            node.sub_code_blocks.each_value do |terminal|
              child = terminal.after
              until child.terminal?
                following = child.after
                each_node(child, &)
                child = following
              end
            end
          end

          def find_captures(root)
            each_node(root) do |node|
              @environments << node if node.is_a?(Compiler::ASTIR::BareRubyAST::EnvironmentNode)
              @captured[node] = variables_used_in(node).reject { inside?(it, node) } if literal?(node)
            end
          end

          def variables_used_in(literal)
            used = {}.compare_by_identity
            each_node(literal) { |node| variables_of(node).each { |variable| used[variable] = true } }
            used.keys
          end

          def literal?(node)
            node.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode) || node.is_a?(Compiler::ASTIR::BareRubyAST::LambdaNode)
          end

          def inside?(node, ancestor)
            node = node.parent until node.nil? || node.equal?(ancestor)
            !node.nil?
          end

          # rubocop:disable-next Metrics/MethodLength -- one case covers every node that uses a variable
          def variables_of(node)
            case node
            when Compiler::ASTIR::BareRubyAST::LocalVariableReadNode,
                 Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode, Compiler::ASTIR::BareRubyAST::ForNode,
                 Compiler::ASTIR::BareRubyAST::RescueNode
              [node.variable].compact
            when Compiler::ASTIR::BareRubyAST::ReturnNode, Compiler::ASTIR::BareRubyAST::BreakNode
              [node.running_variable].compact
            when Compiler::ASTIR::BareRubyAST::YieldNode then [node.block_parameter]
            when Compiler::ASTIR::BareRubyAST::CallNode then call_variables(node)
            when Compiler::ASTIR::BareRubyAST::SuperNode then super_variables(node)
            when Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode,
                 Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode,
                 Compiler::ASTIR::BareRubyAST::PrimitiveCallNode
              [self_variable(node)]
            else []
            end
          end

          # The compiler makes proc, lambda, and block_given? itself, so they do not read self.
          def call_variables(call)
            return [] unless call.receiver.after.terminal?

            case call.callee
            in { kind: :builtin_def, name: :proc | :lambda } then []
            in { kind: :builtin_def, name: :block_given? } then method_block(call)
            else [self_variable(call)]
            end
          end

          # A super without a block hands on the block of the method around it.
          def super_variables(node)
            [self_variable(node), *(method_block(node) if node.block.after.terminal?)]
          end

          def method_block(node)
            node = node.parent until node.nil? || node.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
            parameter = node&.block_parameter&.after
            parameter.nil? || parameter.terminal? ? [] : [parameter.variable]
          end

          def self_variable(node)
            scope = node.parent
            until scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) && (scope.variables.after in { name: :self })
              scope = scope.parent
              scope = scope.body.after if scope.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
            end
            scope.variables.after
          end
        end
      end
    end
  end
end
