# frozen_string_literal: true

require_relative "../../../pass"
require_relative "../../ast_ir/create_cpp_source/ensure_paths"
require_relative "../../ast_ir/create_cpp_source/passing_jump"
require_relative "node_roles"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Finds the jumps whose value needs no region from the target, because an ensure clause that never completes
          # ends them on every way there. EnsurePaths of CreateCppSource finds the copy of the clause that a jump runs,
          # because the C++ evaluates the same copy.
          class EndedJumps
            CLAUSES = { AST::BeginNode => :ensure_clause, AST::RescueNode => :ensure_clauses }.freeze

            def initialize(sites)
              @sites = sites
              @found = {}.compare_by_identity
            end

            def include?(node)
              return false unless ASTIR::CreateCppSource::EnsurePaths::JUMPS.key?(node.class)

              @found.fetch(node) { @found[node] = ended_on_every_way?(node) && !leaves_recursion?(node) }
            end

            private

            def ended_on_every_way?(jump)
              places = places_of(jump) { ended_around?(it, jump) }
              places.any? { ended_around?(it, jump) } &&
                places.all? { ended_around?(it, jump) || calls_around(it, jump).any? }
            end

            # Every run of a method that calls itself would have a region of its own for the value. The target has one
            # region for all of the runs, so such a value stays there.
            def leaves_recursion?(jump)
              definitions = places_of(jump) { false }.map { NodeRoles.definition(it) }
              definitions.any? { @sites.calls_method?(it, it) }
            end

            # The jump and the calls that it goes on from, up to its target or to the places where the block is true.
            def places_of(jump)
              places = [jump]
              places.each do |place|
                next if yield(place)

                places.concat(calls_around(place, jump).reject { |call| places.any? { it.equal?(call) } })
              end
            end

            # A jump out of a block goes on from the calls of the block, and then from the calls of what is around each
            # of them. Not every one of these calls takes the jump on, so a jump can seem to arrive but never the other
            # way around.
            def calls_around(place, jump)
              arrives?(place, jump) ? [] : @sites.callers_of(NodeRoles.definition(place))
            end

            # Tells whether a clause between the place and the end of the method, the block, or the lambda around it
            # ends the jump.
            def ended_around?(place, jump)
              kind = ASTIR::CreateCppSource::EnsurePaths::JUMPS.fetch(jump.class)
              way = place.equal?(jump) ? jump : ASTIR::CreateCppSource::PassingJump.new(place, kind, jump.target)
              place.each_ancestor do |owner|
                return false if owner.frame?
                return true if crossed_clause(owner, way)&.completes == false
              end
              false
            end

            def crossed_clause(owner, way)
              name = CLAUSES[owner.class]
              return unless name

              clauses = owner.sub_code_blocks.fetch(name).grep(AST::EnsureNode)
              ASTIR::CreateCppSource::EnsurePaths.new(owner, clauses).crossed_by(way)
            end

            def arrives?(place, jump)
              target = jump.target
              return place.equal?(target.parent) if ends_call?(jump)

              frame = target.nil? || target.frame? ? target : NodeRoles.definition(target)
              NodeRoles.definition(place).equal?(frame)
            end

            # A break from a block ends the call that takes the block, and one from a lambda ends the lambda.
            def ends_call?(jump)
              jump.is_a?(AST::BreakNode) && jump.target.is_a?(AST::BlockNode) &&
                !(jump.target.parent in { callee: { kind: :builtin_def, name: :lambda } })
            end
          end
        end
      end
    end
  end
end
