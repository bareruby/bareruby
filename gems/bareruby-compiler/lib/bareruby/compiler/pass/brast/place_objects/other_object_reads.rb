# frozen_string_literal: true

require_relative "../../../pass"
require_relative "ensured_order"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Finds the reads whose variable took another object after every assignment of an exception.
          class OtherObjectReads
            def initialize(sites, keepers)
              @sites = sites
              @keepers = keepers
              @orders = {}.compare_by_identity
            end

            def find(flows)
              nodes = flows.flat_map { |_, reached| reached.keys }
              values = nodes.select { it.sub_code_block_name == :value && it.after.terminal? }
              assignments = values.map(&:parent).group_by { assigned_variable(it) }.compare_by_identity
              nodes.grep(AST::LocalVariableReadNode).reject { takes_exception?(it, assignments) }
            end

            private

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
              assigning.nil? || @sites.clauses.key?(read.variable) ||
                order(read).reads_value_of?(read, assigning)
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
