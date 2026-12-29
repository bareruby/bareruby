# frozen_string_literal: true

require_relative "cpp_lines"
require_relative "cpp_types"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # Decides the strings and the symbols that the whole program shares in C++, and writes their declarations.
          class ProgramLayout
            include CppTypes

            def initialize(nodes, nodes_by_class, name_counter, native_headers)
              @nodes = nodes
              @nodes_by_class = nodes_by_class
              @name_counter = name_counter
              @native_headers = native_headers
              @strings = {}
            end

            # The functions written by hand read the names, and the generated code uses the IDs alone.
            def symbols? = symbol_names.any? || @native_headers.symbols?

            def strings?
              nodes = [AST::StringNode, AST::InterpolatedStringNode]
              @nodes.any? { any_kind?(it, nodes) } || @native_headers.strings?
            end

            # The ID of a symbol is the index of its name. ID 0 stands for nil and has no name.
            def symbol_table_lines
              return [] unless symbols?

              entries = ["", *symbol_names].map { "{#{string_literal(it)}, #{it.bytesize}}," }
              ["const ::BareRuby::SymbolName BareRuby::symbol_names[] = {", *CppLines.nested(entries), "};", ""]
            end

            # These objects have no writer, so a chip can keep them in its read-only memory.
            def string_lines
              return [] if @strings.empty?

              definitions = @strings.map do |(_path, _offset, bytes), name|
                "const ::BareRuby::String #{name}{#{string_literal(bytes)}, #{bytes.bytesize}};"
              end
              ["namespace BareRuby::aot {", *definitions, "}", ""]
            end

            # Each evaluation of one literal gives the same object, also where a method is written once for each type of
            # its arguments, and another literal with the same content gives another object.
            def string_address(node)
              span = node.span
              name = @strings[[span.path, span.start_offset, node.value]] ||= @name_counter.numbered("string")
              "&::BareRuby::aot::#{name}"
            end

            private

            def symbol_names
              @symbol_names ||= begin
                symbols = @nodes_by_class[AST::SymbolNode]
                symbols.to_h { [it.id, it.value.name] }.sort.map(&:last)
              end
            end

            def any_kind?(node, classes) = classes.any? { node.is_a?(it) }
          end
        end
      end
    end
  end
end
