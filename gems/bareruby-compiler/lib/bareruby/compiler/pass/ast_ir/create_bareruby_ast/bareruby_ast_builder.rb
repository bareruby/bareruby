# frozen_string_literal: true

require "prism"
require_relative "../../../ast_ir/bareruby_ast"
require_relative "bareruby_ast_builder/parse_tree"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateBareRubyAST
          class BareRubyASTBuilder
            attr_reader :entry_point

            def entry_point=(entry_point)
              @entry_point = entry_point
              @brast = nil
            end

            def brast
              @brast ||= begin
                bareruby_ast = Compiler::ASTIR::BareRubyAST.new
                add_source(bareruby_ast, @entry_point)
                bareruby_ast
              end
            end

            private

            def add_source(bareruby_ast, path)
              prism_program = Prism.parse_file(path).value
              parse_tree = ParseTree.new(bareruby_ast, path, prism_program)
              bareruby_ast.root.programs.insert_before(parse_tree.program_node)
            end
          end
        end
      end
    end
  end
end
