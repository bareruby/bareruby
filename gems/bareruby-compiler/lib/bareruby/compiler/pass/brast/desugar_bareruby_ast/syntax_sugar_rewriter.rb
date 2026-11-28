# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class DesugarBareRubyAST
          class SyntaxSugarRewriter
            def initialize(root)
              @root = root
            end

            def rewrite
              nil
            end
          end
        end
      end
    end
  end
end
