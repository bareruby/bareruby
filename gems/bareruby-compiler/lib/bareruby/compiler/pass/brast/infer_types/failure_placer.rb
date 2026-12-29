# frozen_string_literal: true

require_relative "../../../pass"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InferTypes
          class FailurePlacer
            def initialize(root, failures, failing_nodes)
              @root = root
              @failures = failures
              @failing_nodes = failing_nodes
            end

            def place
              definitions = @failures.to_h { |name, raise_node| [name, failure_definition(name, raise_node)] }
              definitions.each_value { @root.failures.insert_before(it) }
              @failing_nodes.each do |node, class_names|
                definitions.values_at(*class_names).compact.each do |callee|
                  node.failures.insert_before(AST::FailureNode.new(span: node.span, callee:))
                end
              end
              nil
            end

            private

            # An expression that raises an exception such as NameError without a raise calls this definition. Its only
            # statement raises the exception. CreateCppSource finds the definition by the class that the expression
            # fails with, so the name is not the class of the raised exception when the two differ.
            # rubocop:disable-next Metrics/MethodLength -- one method builds the whole definition
            def failure_definition(name, raise_node)
              scope = AST::ScopeNode.new(span: nil)
              self_variable = AST::VariableDefinitionNode.new(span: nil, name: :self)
              self_variable.type = :Object
              scope.variables.insert_before(self_variable)
              return_variable = AST::VariableDefinitionNode.new(span: nil, name: nil)
              return_variable.type = :never
              scope.variables.insert_before(return_variable)
              scope.body.insert_before(raise_node)
              attributes = { span: nil, name:, kind: :failure, function: nil, namespace: nil, forwarding: false }
              definition = AST::MethodDefinitionNode.new(**attributes, return_variable:)
              definition.body.insert_before(scope)
              definition
            end
          end
        end
      end
    end
  end
end
