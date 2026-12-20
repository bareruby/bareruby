# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          class MainSourceWriter
            def initialize(root)
              @root = root
              @names = {}.compare_by_identity
            end

            def source
              lines = ["#include <cstdint>", "#include \"nilable.hpp\"", "", "int main() {"]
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
              variables = chain(scope.variables).reject { it.name == :self || it.type == :nil }
              variables.each { @names[it] = "#{it.name}_#{@names.size + 1}" }
              variables.map { "    #{cpp_type(it.type)} #{@names[it]}{#{"2" if it.type == :Bool?}};" }
            end

            def cpp_type(type)
              case type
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
              storage_type = node.target.after.variable.type
              value = node.value.after
              return expression(value) if storage_type == :nil

              "#{@names.fetch(node.target.after.variable)} = " \
                "#{convert(expression(value), expression_type(value), storage_type)}"
            end

            def convert(code, from_type, to_type)
              return code unless nilable?(to_type) && !nilable?(from_type)
              return (to_type == :Bool? ? "2" : "#{cpp_type(to_type)}{}") if from_type == :nil
              return "static_cast<uint8_t>(#{code})" if to_type == :Bool?

              "#{cpp_type(to_type)}{true, #{code}}"
            end
          end
        end
      end
    end
  end
end
