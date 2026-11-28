# frozen_string_literal: true

require_relative "desugar_bareruby_ast/syntax_sugar_rewriter"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class DesugarBareRubyAST
          attr_reader :result

          def initialize(bareruby_ast)
            @result = bareruby_ast
          end

          def run
            SyntaxSugarRewriter.new(@result.root).rewrite

            self
          end
        end
      end
    end
  end
end
