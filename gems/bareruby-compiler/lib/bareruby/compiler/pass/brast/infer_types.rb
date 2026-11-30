# frozen_string_literal: true

require_relative "infer_types/definition_collector"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InferTypes
          attr_reader :result

          def initialize(bareruby_ast)
            @result = bareruby_ast
          end

          def run
            DefinitionCollector.new(@result.root).collect

            self
          end
        end
      end
    end
  end
end
