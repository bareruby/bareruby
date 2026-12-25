# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"
require_relative "../captured_variables"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Makes the environments that keep the variables of a scope for the blocks and the lambdas that capture them,
          # and links each block and each lambda to the innermost environment that it uses.
          class EnvironmentBuilder
            attr_reader :environments

            def initialize(root)
              @root = root
              @homes = {}.compare_by_identity
              @environments = []
            end

            def build
              captures = CapturedVariables.new(@root)
              captures.environments.each { keep_variables(it) }
              add_scope_environments(captures.variables)
              @environments = CapturedVariables.new(@root).environments
              @environments.each.with_index(1) { |environment, number| environment.number = number }
              link_environments(captures)
              self
            end

            private

            def keep_variables(environment) = environment.variables.each { @homes[it] = environment }

            def add_scope_environments(captured)
              captured.reject { @homes.key?(it) }.group_by(&:parent).each do |scope, variables|
                ordered = variables.sort_by { position(it) }
                environment = Compiler::ASTIR::BareRubyAST::EnvironmentNode.new(span: scope.span, variables: ordered)
                statements(scope).after.insert_before(environment)
                keep_variables(environment)
              end
            end

            # A rescue clause has a variable of its own for the exception.
            def statements(scope)
              scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) ? scope.body : scope.statements
            end

            def position(node)
              count = 0
              count += 1 until (node = node.before).terminal?
              count
            end

            # An environment leads to the next one around it that a literal needs.
            def link_environments(captures)
              needed = @environments.to_h { [it, []] }.compare_by_identity
              captures.each_literal do |literal, variables|
                literal.environment, *others = from_innermost(variables.map { @homes.fetch(it) })
                needed[literal.environment].concat(others) if literal.environment
              end
              from_innermost(@environments).each { |environment| link_outer(environment, needed) }
            end

            def link_outer(environment, needed)
              environment.outer, *others = from_innermost(needed.fetch(environment))
              needed.fetch(environment.outer).concat(others) if environment.outer
            end

            def from_innermost(environments) = environments.uniq.sort_by { -depth(it) }

            def depth(node)
              count = 0
              count += 1 while (node = node.parent)
              count
            end
          end
        end
      end
    end
  end
end
