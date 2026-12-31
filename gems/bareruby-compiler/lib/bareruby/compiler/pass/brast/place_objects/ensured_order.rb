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
              unordered?(read.variable) || assigned_in?(steps_to(read), assignments)
            end

            # Such a path to a read in the clause leaves the clause on its way, so the handling of the exception ends
            # before the read.
            def reads_value_of_ended_run?(read, assignments, clause)
              variable = read.variable
              return true if unordered?(variable)

              run = @runs.fetch(clause).first
              outside = steps_to(read).keys.reject { run.cover?(it) }
              assigned_in?(steps_before(outside, variable), assignments)
            end

            private

            # The order does not tell when a block or a lambda, or something outside the frame, assigns the variable.
            def unordered?(variable) = @captured.key?(variable) || !variable.inside?(@frame)

            def steps_to(read) = steps_before([@evaluated.fetch(read)], read.variable)

            def assigned_in?(steps, assignments) = assignments.any? { steps.key?(@evaluated.fetch(it)) }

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
