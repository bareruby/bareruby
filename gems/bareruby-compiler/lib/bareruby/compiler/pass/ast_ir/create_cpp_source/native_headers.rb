# frozen_string_literal: true

require_relative "cpp_types"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # A C++ file written by hand defines the function of every native_def row, so the headers declare the rows
          # that no call reaches and the rows that another definition replaced too.
          class NativeHeaders
            include CppTypes

            def initialize(root)
              @rows = rows(root)
            end

            def files = names.to_h { |name| [name, header(@rows.select { file_name(it) == name })] }

            def names = @rows.map { file_name(it) }.uniq

            def function_name(row) = "::#{namespace(row)}::#{row.function}"

            private

            def rows(node)
              return [node] if node in Compiler::ASTIR::BareRubyAST::MethodDefinitionNode[kind: :native_def]

              node.sub_code_blocks.each_value.flat_map { |terminal| nodes(terminal).flat_map { rows(it) } }
            end

            def nodes(terminal)
              nodes = []
              node = terminal.after
              until node.terminal?
                nodes << node
                node = node.after
              end
              nodes
            end

            def file_name(row) = "#{File.basename(row.span.path, ".rb")}.native.hpp"

            def header(rows)
              namespaces = rows.group_by { namespace(it) }.flat_map do |name, functions|
                ["namespace #{name} {", *functions.map { declaration(it) }.uniq, "}"]
              end
              "#{["#pragma once", "#include <cstdint>", "#include \"nilable.hpp\"", "", *namespaces].join("\n")}\n"
            end

            def namespace(row) = row.namespace || "BareRuby::#{class_name(row)}"

            # The self of a program is an instance of Object, and the self of the body of a class is the class.
            def class_name(row)
              scope = row.parent
              nodes(scope.variables).first.type.to_s.delete_prefix("#<Class:").delete_suffix(">")
            end

            def declaration(row)
              variables = nodes(row.body.after.variables) - [row.return_variable]
              types = variables.map(&:type).reject { valueless?(it) }.map { cpp_type(it) }
              "#{return_type(row)} #{row.function}(#{types.join(", ")});"
            end

            def instance?(_type) = false
          end
        end
      end
    end
  end
end
