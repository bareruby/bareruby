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

            # The classes whose instances the functions take or return, and the classes around them.
            attr_reader :exposed_types

            def initialize(root)
              @rows = rows(root)
              @ancestors = class_nodes(root).to_h { [it.ancestors.first, it.ancestors] }
              @exposed_types = collect_exposed_types
            end

            def exposed?(type) = @exposed_types.include?(type)

            # The classes from the one farthest from the type, since a data member belongs to the first that has it.
            def exposed_ancestors(type) = (ancestors(type).drop(1) & @exposed_types).reverse

            def ancestors(type) = @ancestors.fetch(type, [type])

            def files = names.to_h { |name| [name, header(@rows.select { file_name(it) == name })] }

            def names = @rows.map { file_name(it) }.uniq

            def symbols? = types(@rows).include?(:Symbol)

            def strings? = types(@rows).include?(:String)

            def function_name(row) = "::#{namespace(row)}::#{row.function}"

            private

            def collect_exposed_types
              types = types(@rows).reject { CPP_TYPES.key?(it) || it.match?(FROZEN_TYPES) }
              types.flat_map { |type| [*enclosing_types(type), type] }.uniq
            end

            def types(rows)
              rows.flat_map { variables(it) }.map(&:type).reject { valueless?(it) }.map { non_nil_type(it) }
            end

            def rows(node)
              return [node] if node in Compiler::ASTIR::BareRubyAST::MethodDefinitionNode[kind: :native_def]

              node.sub_code_blocks.each_value.flat_map { |terminal| nodes(terminal).flat_map { rows(it) } }
            end

            def class_nodes(node)
              inner = node.sub_code_blocks.each_value.flat_map { nodes(it) }.flat_map { class_nodes(it) }
              node.is_a?(Compiler::ASTIR::BareRubyAST::ClassNode) ? [node, *inner] : inner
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
              objects = "#include \"objects.hpp\"" if @exposed_types.any?
              strings = "#include \"string.hpp\"" if types(rows).include?(:String)
              header_text([*strings, *objects, "", *namespaces])
            end

            def namespace(row) = row.namespace || "BareRuby::#{class_name(row)}"

            # The self of a program is an instance of Object, and the self of the body of a class is the class.
            def class_name(row)
              scope = row.parent
              nodes(scope.variables).first.type.to_s.delete_prefix("#<Class:").delete_suffix(">")
            end

            def declaration(row)
              passed = (variables(row) - [row.return_variable]).reject { valueless?(it.type) }
              types = passed.map { cpp_type(it.type) }
              "#{return_type(row)} #{row.function}(#{types.join(", ")});"
            end

            def variables(row) = nodes(row.body.after.variables)

            def instance?(type) = exposed?(non_nil_type(type))

            def struct_type(type) = "::BareRuby::aot::#{non_nil_type(type)}"
          end
        end
      end
    end
  end
end
