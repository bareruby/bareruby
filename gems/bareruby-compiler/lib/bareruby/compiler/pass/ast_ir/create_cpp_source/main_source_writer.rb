# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          class MainSourceWriter # rubocop:disable Metrics/ClassLength -- one class writes every kind of node into main.cpp
            def initialize(root)
              @root = root
              @names = {}.compare_by_identity
            end

            def source
              lines = ["#include <cstdint>", "#include \"nilable.hpp\"", ""]
              lines.push("namespace BareRuby::aot {", "struct Object {};", "}", "")
              lines.push("int main() {", "  BareRuby::aot::Object main_object{};")
              chain(@root.programs).each { lines.concat(program_lines(it)) }
              lines << "}"
              "#{lines.join("\n")}\n"
            end

            private

            def chain(terminal)
              nodes = []
              node = terminal.after
              until node.terminal?
                nodes << node
                node = node.after
              end
              nodes
            end

            def program_lines(program)
              scope = program.scope.after
              declarations = declaration_lines(scope)
              statements = chain(scope.body).map { expression(it) }.compact.map { "    #{it};" }
              ["  {", *declarations, *statements, "  }"]
            end

            def declaration_lines(scope)
              variables = chain(scope.variables).reject { it.type == :nil }
              variables.each { @names[it] = "#{it.name}_#{@names.size + 1}" }
              variables.map { "    #{cpp_type(it.type)} #{@names[it]}{#{initial_value(it)}};" }
            end

            def initial_value(variable)
              return "&main_object" if variable.name == :self

              "2" if variable.type == :Bool?
            end

            def cpp_type(type)
              case type
              in :Object then "BareRuby::aot::Object*"
              in :Float then "float"
              in :Bool then "bool"
              in :Bool? then "uint8_t"
              in /\?\z/ then "BareRuby::Nilable<#{cpp_type(type.to_s.delete_suffix("?").to_sym)}>"
              in /\AU?Int\d+\z/ then "#{type.downcase}_t"
              end
            end

            def nilable?(type) = type.end_with?("?")

            # rubocop:disable-next Metrics/CyclomaticComplexity -- one case gives the type of every kind of expression
            def expression_type(node)
              case node
              in Compiler::ASTIR::BareRubyAST::IntegerNode then node.value.bit_length < 32 ? :Int32 : :Int64
              in Compiler::ASTIR::BareRubyAST::FloatNode then :Float
              in Compiler::ASTIR::BareRubyAST::TrueNode | Compiler::ASTIR::BareRubyAST::FalseNode then :Bool
              in Compiler::ASTIR::BareRubyAST::NilNode then :nil
              in Compiler::ASTIR::BareRubyAST::LocalVariableReadNode then node.type
              in Compiler::ASTIR::BareRubyAST::WriteNode then expression_type(node.value.after)
              end
            end

            # rubocop:disable-next Metrics/CyclomaticComplexity -- one case writes every kind of expression
            def expression(node)
              case node
              in Compiler::ASTIR::BareRubyAST::IntegerNode then node.value.to_s
              in Compiler::ASTIR::BareRubyAST::FloatNode then "#{node.value}f"
              in Compiler::ASTIR::BareRubyAST::TrueNode then "true"
              in Compiler::ASTIR::BareRubyAST::FalseNode then "false"
              in Compiler::ASTIR::BareRubyAST::NilNode then nil
              in Compiler::ASTIR::BareRubyAST::LocalVariableReadNode then read(node)
              in Compiler::ASTIR::BareRubyAST::WriteNode then write(node)
              in Compiler::ASTIR::BareRubyAST::ClassNode then chain(node.body.after.body) => []
              end
            end

            def read(node)
              return nil if node.type == :nil

              storage_type = node.variable.type
              name = @names.fetch(node.variable)
              return name if node.type == storage_type
              return "(#{name} == 1)" if storage_type == :Bool?

              "#{name}.value"
            end

            def write(node)
              variable = node.target.after.variable
              value = node.value.after
              return expression(value) if variable.type == :nil

              written = value.is_a?(Compiler::ASTIR::BareRubyAST::WriteNode)
              value_code = written ? write_value(value) : expression(value)
              "#{@names.fetch(variable)} = #{convert(value_code, expression_type(value), variable.type)}"
            end

            def write_value(node)
              code = write(node)
              storage_type = node.target.after.variable.type
              value_type = expression_type(node)
              return code if storage_type == :nil
              return "(#{code})" unless nilable?(storage_type) && !nilable?(value_type) && value_type != :nil
              return "((#{code}) == 1)" if storage_type == :Bool?

              "(#{code}).value"
            end

            def convert(code, from_type, to_type)
              return code unless nilable?(to_type) && !nilable?(from_type)
              return nil_value(code, to_type) if from_type == :nil
              return "static_cast<uint8_t>(#{code})" if to_type == :Bool?

              "#{cpp_type(to_type)}{true, #{code}}"
            end

            def nil_value(code, type)
              value = type == :Bool? ? "2" : "#{cpp_type(type)}{}"
              code ? "(#{code}, #{value})" : value
            end
          end
        end
      end
    end
  end
end
