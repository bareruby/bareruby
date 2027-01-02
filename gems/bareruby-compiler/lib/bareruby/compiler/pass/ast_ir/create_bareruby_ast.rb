# frozen_string_literal: true

require_relative "create_bareruby_ast/bareruby_ast_builder"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateBareRubyAST
          attr_reader :result

          def initialize(compile_context)
            @compile_context = compile_context
          end

          def run
            brast_builder = BareRubyASTBuilder.new
            brast_builder.entry_point = @compile_context.fetch(:entry_point)
            brast_builder.core_implementations = @compile_context.fetch(:core_implementations)
            brast_builder.libraries = @compile_context.fetch(:libraries)
            brast_builder.int_width = @compile_context.fetch(:int_width)
            @result = brast_builder.brast

            self
          end
        end
      end
    end
  end
end
