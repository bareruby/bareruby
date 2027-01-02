# frozen_string_literal: true

require_relative "pass/ast_ir/create_bareruby_ast"
require_relative "pass/brast/desugar_bareruby_ast"
require_relative "pass/brast/infer_types"
require_relative "pass/brast/inline_blocks"
require_relative "pass/brast/convert_symbols_to_ids"
require_relative "pass/brast/trace_reachable_code"
require_relative "pass/brast/place_objects"
require_relative "pass/ast_ir/create_cpp_source"

module BareRuby
  module Compiler
    class Pipeline
      PASSES = [
        Pass::ASTIR::CreateBareRubyAST,
        Pass::BRAST::DesugarBareRubyAST,
        Pass::BRAST::InferTypes,
        Pass::BRAST::InlineBlocks,
        Pass::BRAST::ConvertSymbolsToIDs,
        Pass::BRAST::TraceReachableCode,
        Pass::BRAST::PlaceObjects,
        Pass::ASTIR::CreateCppSource
      ].freeze

      attr_reader :result

      def initialize(entry_point:, core_implementations:, libraries:, int_width:)
        @compile_context = { entry_point:, core_implementations:, libraries:, int_width: }.freeze
      end

      def run
        @result = PASSES.reduce(@compile_context) { |input, pass| pass.new(input).run.result }

        self
      end
    end
  end
end
