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

      def initialize(entry_point)
        @entry_point = entry_point
      end

      def run
        @result = PASSES.reduce(@entry_point) { |input, pass| pass.new(input).run.result }

        self
      end
    end
  end
end
