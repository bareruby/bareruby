# frozen_string_literal: true

require "bareruby/compiler/ast_ir/bareruby_ast/tree_verifier"

module VerifiedPasses
  def run
    ast = BareRuby::Compiler::ASTIR::BareRubyAST
    returned = super
    ast::TreeVerifier.new(result.root).verify if result.is_a?(ast)
    returned
  end
end

BareRuby::Compiler::Pipeline::PASSES.each { it.prepend(VerifiedPasses) }
