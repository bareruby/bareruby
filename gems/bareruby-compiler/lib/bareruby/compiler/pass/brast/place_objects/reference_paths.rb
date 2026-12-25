# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"
require_relative "object_references"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Lists the paths of instance variables and elements that lead from an object to one of the given objects. The
          # list is nil when the source does not fix the number of the paths.
          class ReferencePaths
            def initialize(references, objects, hidden = [])
              @references = references
              @objects = objects
              @leading = references.leading_objects(objects, hidden)
            end

            def from(objects)
              further = longer_paths(objects)
              further && (ending(objects) + further)
            end

            # The paths of one step or more.
            def longer_paths(objects, passed = [])
              passed += objects
              paths = leading_fields(objects).map { |field| paths_through(field, objects, passed) }
              paths.flatten(1) unless paths.include?(nil)
            end

            def leads_from?(object) = @leading.key?(object)

            def leads_from_variable?(variable) = @references.objects_of(variable).any? { leads_from?(it) }

            private

            def leading_fields(objects)
              fields = objects.flat_map do |object|
                @references.fields(object).select { |field| leading_contents(object, field).any? }
              end
              fields.uniq
            end

            def leading_contents(object, field) = @references.contents(object, field).select { @leading.key?(it) }

            def paths_through(field, objects, passed)
              following = objects.flat_map { leading_contents(it, field) }
              return if following.intersect?(passed)

              further = longer_paths(following, passed)
              further && steps(objects, field)&.product(ending(following) + further)&.map { |step, path| [step, *path] }
            end

            def ending(objects) = objects.intersect?(@objects) ? [[]] : []

            def steps(objects, field)
              # No variable outside a closure can name what the closure keeps.
              return if field == :captured
              return [field] unless field == :element

              arrays = objects.select { @references.contents(it, :element).any? }
              return unless arrays.all?(Compiler::ASTIR::BareRubyAST::ArrayNode)

              (0...arrays.map { length(it) }.max).to_a
            end

            def length(array)
              count = 0
              element = array.elements.after
              until element.terminal?
                count += 1
                element = element.after
              end
              count
            end
          end
        end
      end
    end
  end
end
