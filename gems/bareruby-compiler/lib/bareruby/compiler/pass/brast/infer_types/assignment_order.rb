# frozen_string_literal: true

require_relative "../../../pass"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InferTypes
          class AssignmentOrder
            def assigned_before_reads?(variable, clause)
              catch(:read_before_write) do
                assignment_state(clause.statements, variable, false)
                true
              end
            end

            private

            def assignment_state(terminal, variable, state)
              terminal.reduce(state) { |current, node| assignment_node_state(node, variable, current) }
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every kind of node that decides whether a variable is assigned before it is read
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every kind of node that decides whether a variable is assigned before it is read
            def assignment_node_state(node, variable, state)
              case node
              in AST::LocalVariableReadNode if node.variable.equal?(variable)
                throw :read_before_write, false if state == false
                state
              in AST::WriteNode[target:] if target.after in { variable: ^variable }
                assignment_state(node.value, variable, state) == :never ? :never : true
              in AST::IfNode
                predicate_state = assignment_state(node.predicate, variable, state)
                join_assignment_states([assignment_state(node.statements, variable, predicate_state),
                                        assignment_state(node.subsequent, variable, predicate_state)])
              in AST::AndNode | AST::OrNode
                left_state = assignment_state(node.left, variable, state)
                assignment_state(node.right, variable, left_state)
                left_state
              in AST::CaseNode
                predicate_state = assignment_state(node.predicate, variable, state)
                states = []
                node.conditions.each do |when_node|
                  assignment_state(when_node.conditions, variable, predicate_state)
                  states << assignment_state(when_node.statements, variable, predicate_state)
                end
                join_assignment_states([*states, assignment_state(node.else_clause, variable, predicate_state)])
              in AST::WhileNode | AST::UntilNode
                if node.begin_modifier
                  assignment_state(node.predicate, variable, assignment_state(node.statements, variable, state))
                  state
                else
                  predicate_state = assignment_state(node.predicate, variable, state)
                  assignment_state(node.statements, variable, predicate_state)
                  predicate_state
                end
              in AST::BeginNode
                body_state = assignment_state(node.statements, variable, state)
                states = [node.else_clause ? assignment_state(node.else_clause, variable, body_state) : body_state]
                node.rescue_clauses.each do |clause|
                  assignment_state(clause.exceptions, variable, state)
                  states << assignment_state(clause.statements, variable, state)
                end
                joined = join_assignment_states(states)
                ensure_state = assignment_state(node.ensure_clause, variable, state)
                [joined, ensure_state].include?(:never) ? :never : joined || ensure_state
              in AST::BreakNode | AST::NextNode | AST::ReturnNode
                assignment_state(node.value, variable, state)
                :never
              in AST::RaiseExceptionNode
                assignment_state(node.arguments, variable, state)
                :never
              in AST::RetryNode then :never
              in AST::CallNode if node.safe_navigation
                receiver_state = assignment_state(node.receiver, variable, state)
                %i[arguments block nil_argument_paths].each do |name|
                  assignment_state(node.sub_code_blocks[name], variable, receiver_state)
                end
                receiver_state
              else
                node.sub_code_blocks.each_value.reduce(state) do |current, terminal|
                  assignment_state(terminal, variable, current)
                end
              end
            end

            def join_assignment_states(states)
              ending = states.reject { it == :never }
              ending.empty? ? :never : ending.all?
            end
          end
        end
      end
    end
  end
end
