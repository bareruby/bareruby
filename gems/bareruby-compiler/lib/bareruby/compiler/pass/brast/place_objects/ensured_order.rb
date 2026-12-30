# frozen_string_literal: true

require_relative "../../../pass"
require_relative "evaluation_order"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Tells which assignments a read can take its value from. No path of this order skips an ensure clause that
          # the program evaluates. The placement keeps the paths of EvaluationOrder, because a string that a loop keeps
          # for fewer runs can move to the frame of the caller, which then takes more stack.
          class EnsuredOrder < EvaluationOrder
            # A path goes from one of the assignments to the read without another assignment of the variable.
            def reads_value_of?(read, assignments)
              variable = read.variable
              return true if @captured.key?(variable) || !variable.inside?(@frame)

              steps = steps_before([@evaluated.fetch(read)], variable)
              assignments.any? { steps.key?(@evaluated.fetch(it)) }
            end

            private

            # The statements and each rescue clause have ensure clauses of their own, so a path goes through the ensure
            # clauses of only one of them.
            def begin_paths(node)
              @started[node] = step
              raised = []
              ensure_paths(node, node.ensure_clause.to_a) { raised = unrescued_paths(node) }
              rescued_paths(node, raised)
              start_again(node, jumps_to(node, :retry))
            end

            # Only a retry of their begin skips the clauses.
            def ensure_paths(node, clauses, &)
              jumps = @jumps.size
              steps = interrupted_steps(&)
              return if clauses.empty?

              again, left = @jumps.slice!(jumps..).partition { |target, _, _| target.equal?(node) }
              branches(clauses, from: steps, skipped: false) { chain(it.statements) }
              @jumps.concat(again, left.map { |target, kind, _| [target, kind, @arriving] })
            end
          end
        end
      end
    end
  end
end
