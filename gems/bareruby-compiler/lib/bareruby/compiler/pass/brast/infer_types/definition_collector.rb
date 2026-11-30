# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InferTypes
          class DefinitionCollector
            def initialize(root)
              @root = root
              @definitions = {}
              @lexical_classes = []
            end

            def collect
              @definitions
            end
          end
        end
      end
    end
  end
end
