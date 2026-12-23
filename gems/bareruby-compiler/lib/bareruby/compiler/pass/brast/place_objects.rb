# frozen_string_literal: true

require_relative "place_objects/object_placer"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          attr_reader :result

          def initialize(bareruby_ast)
            @result = bareruby_ast
          end

          def run
            ObjectPlacer.new(@result.root).place

            self
          end
        end
      end
    end
  end
end
