# frozen_string_literal: true

require_relative "../../../pass"
require_relative "bareruby_ast_builder/source_reader"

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
                source_reader = SourceReader.new(@libraries)
                programs = source_reader.required_programs(@core_implementations)
                programs << source_reader.program(@entry_point)
                programs.each { bareruby_ast.root.programs.insert_before(it) }
                bareruby_ast
              end
            end
          end
        end
      end
    end
  end
end
