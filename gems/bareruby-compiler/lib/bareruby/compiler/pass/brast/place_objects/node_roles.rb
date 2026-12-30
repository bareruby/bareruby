# frozen_string_literal: true

require_relative "../../../pass"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          module NodeRoles
            OBJECT_LITERALS = [AST::ArrayNode, AST::RangeNode, AST::InterpolatedStringNode].freeze

            module_function

            # The variable that refers to the block or the lambda that the node calls.
            def closure(node)
              node.is_a?(AST::YieldNode) ? node.block_parameter : node.enclosing_self_variable
            end

            # The method, the block, or the lambda around the node.
            # The flows ask for the definition of every source again and again, and each_ancestor.find would make an
            # Enumerator each time.
            def definition(node)
              node.each_ancestor { return it if it.frame? }
              nil
            end

            # A literal is a value itself, so its scope stands for the value that its body gives.
            def result(definition) = definition.block_literal? ? definition.body.after : definition

            def receiver(call)
              terminal =
                case call
                when AST::CallNode then call.receiver
                when AST::EmbeddedStatementsNode then call.body
                else return
                end
              terminal.before unless terminal.after.terminal?
            end

            # These nodes call initialize of the object that they create.
            def creates_receiver?(call)
              call.is_a?(AST::NewInstanceNode) || call.is_a?(AST::RaiseExceptionNode)
            end

            # The case whose value the node stands for.
            def subject_case(subject) = subject.each_ancestor.find { it.is_a?(AST::CaseNode) }

            def block_variables(method)
              parameter = method.block_parameter.after
              parameter.terminal? ? [] : [parameter.variable]
            end

            def parameter_variables(method)
              [method.positional_parameters, method.keyword_parameters].flat_map { it.map(&:variable) }
            end

            # What a clause stores in its exception lives as long as the exception.
            def reads_exception?(node, clause)
              node.is_a?(AST::LocalVariableReadNode) && node.variable.equal?(clause.variable)
            end

            # InferTypes gives no class to a rescue clause that no exception reaches, so nothing in the clause runs.
            def in_unused_clause?(node)
              node.each_ancestor { return true if it.is_a?(AST::RescueNode) && it.exception_class.nil? }
              false
            end

            def join(destinations)
              destinations.reduce([[], [], []]) { |joined, each| joined.zip(each).map { |left, right| left + right } }
            end

            def innermost_chain(nodes) = nodes.map { enclosing_chains(it) }.reduce(:&).first

            def enclosing_chains(node)
              terminals = []
              until node.parent.nil?
                terminals << node.parent.sub_code_blocks.fetch(node.sub_code_block_name)
                node = node.parent
                next unless method_parameter?(node)

                # The default value of a parameter is evaluated before the first statement of the method.
                node = node.parent.body.after
                terminals.replace([node.body])
              end
              terminals
            end

            def method_parameter?(node)
              node.is_a?(AST::ParameterNode) && node.parent.is_a?(AST::MethodDefinitionNode)
            end

            def make_region(span, type)
              region = AST::VariableDefinitionNode.new(span:, name: nil)
              region.type = type
              region
            end

            # The environments of the literals whose variables keep the object.
            def keeping_environments(crossed, flow)
              _, reached, stored = flow
              found = crossed.flat_map { environments_of(it) }.uniq
              found.select { |environment| environment.variables.any? { reached.key?(it) || stored.key?(it) } }
            end

            def environments_of(literal)
              environments = [literal.environment]
              environments << environments.last.outer while environments.last
              environments.compact
            end

            def takes_own_region?(node)
              node.is_a?(AST::EnvironmentNode) || OBJECT_LITERALS.include?(node.class) || creates_exception?(node)
            end

            def creates_exception?(node)
              node.is_a?(AST::RaiseExceptionNode) && !node.exception_class.nil?
            end

            def methods_called(call)
              return [call.callee].compact if call.is_a?(AST::RaiseExceptionNode)
              return [call] if takes_own_region?(call)
              return call.callees || [] if call.block_call?

              case call
              when AST::CallNode, AST::EmbeddedStatementsNode
                [call.callee, call.nil_callee].compact
              else [call.callee].compact
              end
            end

            def enclosing_method(node) = node.each_ancestor.find { it.is_a?(AST::MethodDefinitionNode) }

            def gives_return_value?(call)
              case call
              in AST::NewInstanceNode | AST::RaiseExceptionNode | AST::FailureNode |
                 AST::CallNode[attribute_write: true]
                false
              else true
              end
            end

            def add_moved_region(owner, region, destinations)
              moved = AST::MovedRegionNode.new(span: region.span, region:, destinations:)
              owner.moved_regions.insert_before(moved)
              moved
            end
          end
        end
      end
    end
  end
end
