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
              lines = ["#include <cstdint>", "#include \"nilable.hpp\"", "", *namespace_lines, ""]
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

            def method_definitions(program)
              chain(program.scope.after.body).select { |node| function?(node) }
            end

            def function?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode) && node.kind == :def &&
                !self_variable(node.body.after).type.nil?
            end

            def self_variable(scope) = chain(scope.variables).find { it.name == :self }

            def function_name(name) = name.to_s.sub(/\?\z/, "_p").sub(/!\z/, "_bang")

            def namespace_lines
              functions = chain(@root.programs).flat_map { method_definitions(it) }
              functions.each { @names[it] = "#{function_name(it.name)}_#{@names.size + 1}" }
              declarations = functions.map { function_declaration(it) }
              definitions = functions.flat_map { function_lines(it) }
              ["namespace BareRuby::aot {", "struct Object {};", *declarations, *definitions, "}"]
            end

            def function_declaration(method)
              "#{function_header(method, parameter_variables(method).map { cpp_type(it.type) })};"
            end

            def positional_variables(method) = chain(method.positional_parameters).map(&:variable)

            def parameter_variables(method)
              [self_variable(method.body.after), *positional_variables(method)].reject { it.type == :nil }
            end

            def function_header(method, parameters)
              type = method.return_variable.type
              "#{type == :nil ? "void" : cpp_type(type)} #{@names.fetch(method)}(#{parameters.join(", ")})"
            end

            def function_lines(method)
              @self_variable = self_variable(method.body.after)
              parameters = name_variables(parameter_variables(method)).map { "#{cpp_type(it.type)} #{@names[it]}" }
              header = "#{function_header(method, parameters)} {"
              [header, *declaration_lines(local_variables(method), "  "), *function_body_lines(method), "}"]
            end

            def local_variables(method)
              excluded = [@self_variable, *positional_variables(method), method.return_variable]
              chain(method.body.after.variables) - excluded
            end

            def function_body_lines(method)
              *statements, last = chain(method.body.after.body)
              codes = statements.map { expression(it) }
              codes << return_code(last, method.return_variable.type) if last
              codes.compact.map { "  #{it};" }
            end

            def return_code(node, type)
              return expression(node) if type == :nil || node.is_a?(Compiler::ASTIR::BareRubyAST::ReturnNode)

              "return #{convert(value_code(node), expression_type(node), type)}"
            end

            def program_lines(program)
              scope = program.scope.after
              @self_variable = self_variable(scope)
              declarations = declaration_lines(chain(scope.variables), "    ")
              statements = chain(scope.body).map { expression(it) }.compact.map { "    #{it};" }
              ["  {", *declarations, *statements, "  }"]
            end

            def name_variables(variables) = variables.each { @names[it] = "#{it.name}_#{@names.size + 1}" }

            def declaration_lines(variables, indent)
              name_variables(variables.reject { it.type == :nil }).map do |variable|
                "#{indent}#{cpp_type(variable.type)} #{@names[variable]}{#{initial_value(variable)}};"
              end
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
              in Compiler::ASTIR::BareRubyAST::CallNode then node.callee.return_variable.type
              in Compiler::ASTIR::BareRubyAST::ReturnNode then :never
              end
            end

            # rubocop:disable-next Metrics/CyclomaticComplexity, Metrics/MethodLength -- one case writes every kind of expression
            def expression(node)
              case node
              in Compiler::ASTIR::BareRubyAST::IntegerNode then node.value.to_s
              in Compiler::ASTIR::BareRubyAST::FloatNode then "#{node.value}f"
              in Compiler::ASTIR::BareRubyAST::TrueNode then "true"
              in Compiler::ASTIR::BareRubyAST::FalseNode then "false"
              in Compiler::ASTIR::BareRubyAST::NilNode | Compiler::ASTIR::BareRubyAST::MethodDefinitionNode then nil
              in Compiler::ASTIR::BareRubyAST::LocalVariableReadNode then read(node)
              in Compiler::ASTIR::BareRubyAST::WriteNode then write(node)
              in Compiler::ASTIR::BareRubyAST::CallNode then call(node)
              in Compiler::ASTIR::BareRubyAST::ReturnNode then return_statement(node)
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

              "#{@names.fetch(variable)} = #{convert(value_code(value), expression_type(value), variable.type)}"
            end

            def value_code(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::WriteNode) ? write_value(node) : expression(node)
            end

            def return_statement(node)
              value = node.value.after
              type = node.target.return_variable.type
              code = value_code(value) unless value.terminal?
              return "return #{code}".rstrip if type == :nil

              "return #{convert(code, value.terminal? ? :nil : expression_type(value), type)}"
            end

            def call(node)
              receiver = node.receiver.after
              receiver_code = receiver.terminal? ? @names.fetch(@self_variable) : expression(receiver)
              arguments = chain(node.arguments).reject { it.parameter.type == :nil }.map { argument_code(it) }
              "BareRuby::aot::#{@names.fetch(node.callee)}(#{[receiver_code, *arguments].join(", ")})"
            end

            def argument_code(argument)
              value = argument.value.after
              convert(value_code(value), expression_type(value), argument.parameter.type)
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
