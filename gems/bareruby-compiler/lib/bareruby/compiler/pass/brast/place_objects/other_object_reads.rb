# frozen_string_literal: true

require_relative "../../../pass"
require_relative "ensured_order"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Finds the reads whose variable took another object after every assignment of an exception. Also
          # leaves out the reads whose variable has an exception only while its rescue clause handles it.
          class OtherObjectReads
            def initialize(sites, keepers)
              @sites = sites
              @keepers = keepers
              @orders = {}.compare_by_identity
            end

            def find(flows)
              assignments = assignments_in(flows)
              reads = flows.flat_map { |_, reached| reached.keys.grep(AST::LocalVariableReadNode) }
              reads.reject { |read| takes_exception?(read, assignments) { order(read).reads_value_of?(read, it) } }
            end

            # The handling of an exception goes on in the run of the clause that takes it, so a read in the clause is a
            # use after the clause only when an earlier run gave the exception to its variable.
            def reject_handled(users, flows, clause)
              inside, outside = users.partition { it.inside?(clause) }
              return outside if inside.empty?

              assignments = assignments_in(flows)
              outside + inside.select do |read|
                takes_exception?(read, assignments) { order(read).reads_value_of_ended_run?(read, it, clause) }
              end
            end

            private

            def assignments_in(flows)
              values = flows.flat_map { |_, reached| reached.keys }
              values.select! { it.sub_code_block_name == :value && it.after.terminal? }
              values.map(&:parent).group_by { assigned_variable(it) }.compare_by_identity
            end

            def assigned_variable(node)
              case node
              when AST::ParameterNode then node.variable
              when AST::WriteNode, AST::OrWriteNode, AST::AndWriteNode
                target = node.target.after
                target.variable if target.is_a?(AST::LocalVariableTargetNode)
              end
            end

            # The variable of a rescue clause takes its exception without an assignment.
            def takes_exception?(read, assignments)
              assigning = assignments[read.variable]
              assigning.nil? || @sites.clauses.key?(read.variable) || yield(assigning)
            end

            def order(read)
              frame = @keepers.enclosing_frame(read)
              @orders[frame] ||= EnsuredOrder.new(frame)
            end
          end
        end
      end
    end
  end
end
