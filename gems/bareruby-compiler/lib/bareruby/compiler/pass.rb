# frozen_string_literal: true

require_relative "ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      AST = Compiler::ASTIR::BareRubyAST
    end
  end
end
