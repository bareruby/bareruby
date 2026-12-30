# frozen_string_literal: true

require_relative "ensure_paths"
require_relative "passing_jump"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # An ensure clause that never completes ends each jump that runs it. EndingClauses tells whether such a clause
          # is on the way of a jump out of a function.
          class EndingClauses
            CLAUSES = { AST::BeginNode => :ensure_clause, AST::RescueNode => :ensure_clauses }.freeze

            def initialize(leaving_code)
              @leaving_code = leaving_code
              @ended = Hash.new { |table, node| table[node] = {}.compare_by_identity }.compare_by_identity
            end

            # Tells whether a clause ends a jump that goes from the node to the target.
            def ended?(node, target)
              @ended[node].fetch(target) do
                jump = EnsurePaths::JUMPS.key?(node.class) ? node : passing_jump(node, target)
                places = [node, *node.each_ancestor].take_while { !@leaving_code.frame?(it) }
                @ended[node][target] = places.any? { crossed_clause(it, jump)&.completes == false }
              end
            end

            private

            def passing_jump(call, target) = PassingJump.new(call, @leaving_code.kind(target), target)

            def crossed_clause(owner, jump)
              name = CLAUSES[owner.class]
              return unless name

              EnsurePaths.new(owner, owner.sub_code_blocks.fetch(name).grep(AST::EnsureNode)).crossed_by(jump)
            end
          end
        end
      end
    end
  end
end
