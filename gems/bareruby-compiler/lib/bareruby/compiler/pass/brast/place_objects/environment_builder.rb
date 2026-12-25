# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Makes the environments that keep the variables of a scope for the blocks and the lambdas that capture them,
          # and links each block and each lambda to the innermost environment that it uses.
          # EnvironmentBuilder stays one class because every step reads the variables that each literal captures.
          class EnvironmentBuilder # rubocop:disable Metrics/ClassLength
            attr_reader :environments

            def initialize(root)
              @root = root
              @captured = {}.compare_by_identity
              @homes = {}.compare_by_identity
              @environments = []
            end

            def build
              find_captures(@root)
              each_node(@root) { |node| keep_variables(node) if node.is_a?(environment_class) }
              add_scope_environments
              number_environments
              link_environments
              self
            end

            private

            def environment_class = Compiler::ASTIR::BareRubyAST::EnvironmentNode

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
              each_node(root) do |literal|
                next unless literal?(literal)

                used = {}.compare_by_identity
                each_node(literal) { |node| variables_of(node).each { |variable| used[variable] = true } }
                @captured[literal] = used.keys.reject { inside?(it, literal) }
              end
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
              when Compiler::ASTIR::BareRubyAST::YieldNode then [node.block_parameter]
              when Compiler::ASTIR::BareRubyAST::CallNode then call_variables(node)
              when Compiler::ASTIR::BareRubyAST::SuperNode, Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode,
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

            def keep_variables(environment) = environment.variables.each { @homes[it] = environment }

            def add_scope_environments
              captured = @captured.values.flatten(1).uniq.reject { @homes.key?(it) }
              captured.group_by(&:parent).each do |scope, variables|
                ordered = variables.sort_by { position(it) }
                environment = environment_class.new(span: scope.span, variables: ordered)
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

            def number_environments
              each_node(@root) { @environments << it if it.is_a?(environment_class) }
              @environments.each.with_index(1) { |environment, number| environment.number = number }
            end

            # An environment leads to the next one around it that a literal needs.
            def link_environments
              needed = @environments.to_h { [it, []] }.compare_by_identity
              @captured.each do |literal, variables|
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
