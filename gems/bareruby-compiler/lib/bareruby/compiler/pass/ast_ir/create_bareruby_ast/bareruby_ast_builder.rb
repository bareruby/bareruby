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
              parse_result = Prism.parse_file(path)
              if parse_result.failure?
                # The first element is not always the first in the source. A missing end follows the error at the end of
                # the file.
                error = parse_result.errors.min_by { it.location.start_offset }
                raise Compiler::Error, "#{path}:#{error.location.start_line}: #{error.message}"
              end

              parse_tree = ParseTree.new(bareruby_ast, path, parse_result.value)
              bareruby_ast.root.programs.insert_before(parse_tree.program_node)
            end
          end
        end
      end
    end
  end
end
