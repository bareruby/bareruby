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

      CORE_DIRECTORY = File.expand_path("../../../core", __dir__)
      # Each class comes after its superclass and the modules that it includes.
      CORE_FILES = %w[
        object/basic_object.rb
        object/kernel.rb
        object/object.rb
        object/class.rb
        object/nil_class.rb
        object/true_class.rb
        object/false_class.rb
        compar/comparable.rb
        numeric/numeric.rb
        numeric/integer.rb
        numeric/float.rb
        string/symbol.rb
        array/array.rb
      ].freeze

      attr_reader :result

      def initialize(entry_point:, core_implementations:, libraries:, int_width:)
        core_files = CORE_FILES.map { File.join(CORE_DIRECTORY, it) }
        @compile_context = {
          entry_point:, core_implementations: [*core_files, *core_implementations], libraries:, int_width:
        }.freeze
      end

      def run
        @result = PASSES.reduce(@compile_context) { |input, pass| pass.new(input).run.result }

        self
      end
    end
  end
end
