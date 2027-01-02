# frozen_string_literal: true

require "prism"
require_relative "../../../pass"
require_relative "bareruby_ast_builder/parse_tree"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateBareRubyAST
          class BareRubyASTBuilder
            attr_reader :entry_point, :core_implementations, :libraries, :int_width

            def entry_point=(entry_point)
              @entry_point = entry_point
              @brast = nil
            end

            def core_implementations=(core_implementations)
              @core_implementations = core_implementations
              @brast = nil
            end

            def libraries=(libraries)
              @libraries = libraries
              @brast = nil
            end

            def int_width=(int_width)
              @int_width = int_width
              @brast = nil
            end

            def brast
              @brast ||= begin
                bareruby_ast = AST.new
                [*@core_implementations, @entry_point].each { add_source(bareruby_ast, it) }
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
