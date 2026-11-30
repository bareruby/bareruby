# frozen_string_literal: true

require_relative "infer_types/definition_collector"
require_relative "infer_types/type_inferrer"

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
            definitions = DefinitionCollector.new(@result.root).collect
            TypeInferrer.new(@result.root, definitions).infer

            self
          end
        end
      end
    end
  end
end
