# frozen_string_literal: true

require_relative "clause_comparison"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # InferTypes makes a copy of an ensure clause for each way out of a begin or of a rescue clause. EnsurePaths
          # tells which of the copies runs on a way.
          class EnsurePaths
            JUMPS = {
              AST::ReturnNode => :return, AST::BreakNode => :break, AST::NextNode => :next, AST::RetryNode => :retry
            }.freeze

            # Each exit has the copy that a jump runs, the label before the copy, the jump and the place of its value.
            attr_reader :owner, :exits

            def initialize(owner, clauses)
              @owner = owner
              @clauses = clauses
              @exits = []
            end

            def normal = @clauses.find { it.kind == :normal }

            # A C++ program takes the first catch clause that fits, so the copy that takes every class is the last.
            def raised(chain_name)
              raised = @clauses.select { it.kind == :exception && inside_chain?(it.source, chain_name) }
              raised.partition { it.exception_class != :current }.flatten
            end

            # A block that is written in place of a call is the source of all jumps in it to the same target. A jump
            # that goes on from a call is not a node, so the search for the source starts from the parent of the jump. A
            # call in the value of a return is inside the return too, and only the nearest source is that of the jump.
            def crossed_by(jump)
              kind = JUMPS.fetch(jump.class) { jump.kind }
              clauses = @clauses.select { it.kind == kind && same_target?(it, jump) }
              sources = [jump, jump.parent, *jump.parent.each_ancestor]
              sources.filter_map { |source| clauses.find { it.source.equal?(source) } }.first
            end

            def same_way?(jump, other)
              clause = crossed_by(jump)
              others = crossed_by(other)
              return true if clause.equal?(others)

              !clause.nil? && !others.nil? && ClauseComparison.new(clause, others).same?
            end

            def add_exit(clause, label, jump, destination)
              @exits << [clause, label, jump, destination]
              @exits.last
            end

            private

            # A return of the program has no target.
            def same_target?(clause, jump)
              target = jump.target
              clause.target.equal?(target) || (clause.target.nil? && target.is_a?(AST::ProgramNode))
            end

            def inside_chain?(node, chain_name)
              node = node.parent until node.parent.equal?(@owner)
              node.sub_code_block_name == chain_name
            end
          end
        end
      end
    end
  end
end
