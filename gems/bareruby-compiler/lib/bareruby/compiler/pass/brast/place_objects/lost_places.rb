# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"
require_relative "possible_writes"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Finds the places that can stop leading to an object while a caller can still refer to what keeps it. The
          # path of a.b.c leads to another object after an assignment to a or to b of a, and the caller can have the
          # object that kept c before in a variable.
          class LostPlaces
            def initialize(references, keepers)
              @references = references
              @keepers = keepers
              @writes = {}.compare_by_identity
              @given = {}.compare_by_identity
            end

            # Whether that can happen to one of the places between two objects that the call creates.
            def any?(call, crossed, places)
              frame = @keepers.enclosing_frame(call)
              # Nothing calls the program, so no other frame refers to its objects.
              return false if frame.parent.nil? || crossed.any?

              writes = writes_in(@keepers.enclosing_loops(call).last)
              places.any? { |base, path| lost?(frame, writes, base, path) }
            end

            private

            def writes_in(node) = @writes[node] ||= PossibleWrites.new(@references, node)

            def lost?(frame, writes, base, path)
              objects = referred_objects(base)
              replaced = writes.variable?(base)
              path.any? do |step|
                name = step.is_a?(Integer) ? :element : step
                next true if replaced && writes.field?(objects.select { given_objects(frame).key?(it) }, name)

                replaced ||= writes.replaces?(objects, name)
                objects = objects.flat_map { @references.contents(it, name) }.uniq
                false
              end
            end

            def referred_objects(base)
              base.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode) ? @references.objects_of(base) : [base]
            end

            # The objects that a caller of the frame can refer to.
            def given_objects(frame)
              @given[frame] ||= begin
                objects = given_variables(frame).flat_map { @references.objects_of(it) }
                kept = @references.kept_objects(objects + @references.permanent_objects)
                kept.to_h { [it, true] }.compare_by_identity
              end
            end

            def given_variables(frame)
              variables = [frame.body.after.variables.after]
              [frame.positional_parameters, frame.keyword_parameters, frame.block_parameter].each do |terminal|
                parameter = terminal.after
                until parameter.terminal?
                  variables << parameter.variable
                  parameter = parameter.after
                end
              end
              variables
            end
          end
        end
      end
    end
  end
end
