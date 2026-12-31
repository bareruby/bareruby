# frozen_string_literal: true

require_relative "../../../pass"
require_relative "raising_nodes"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InlineBlocks
          # ClauseRemover takes ensure clauses out of the tree. An exception raised in such a clause runs the clauses
          # around it, and they still have to run when another node raises an exception of the same class.
          class ClauseRemover
            def remove(clauses)
              left = clauses.flat_map { ways_from(it) }.to_h.compare_by_identity
              clauses.each(&:delete)
              left.each do |way, statements|
                node = RaisingNodes.new(way.exception_class).find(statements)
                way.source = node if node
              end
              nil
            end

            # The clauses that a jump or an exception from the node can run in its method.
            def clauses_around(node)
              node.each_ancestor.flat_map do |ancestor|
                case ancestor
                when AST::BeginNode then ancestor.ensure_clause.to_a
                when AST::RescueNode then ancestor.ensure_clauses.to_a
                else []
                end
              end
            end

            private

            # Each way comes with the statements that the exception leaves.
            def ways_from(clause)
              ways = clauses_around(clause).select { it.kind == :exception && it.source.inside?(clause) }
              ways.map { |way| [way, statements_left(clause, way.parent)] }
            end

            def statements_left(node, owner)
              node = node.parent until node.parent.equal?(owner)
              owner.sub_code_blocks.fetch(node.sub_code_block_name)
            end
          end
        end
      end
    end
  end
end
