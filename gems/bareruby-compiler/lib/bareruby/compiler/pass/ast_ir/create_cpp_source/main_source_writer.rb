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
              statements = chain(scope.body).map { "    #{expression(it)};" }
              ["  {", *declarations, *statements, "  }"]
            end

            def declaration_lines(scope)
              variables = chain(scope.variables).reject { it.name == :self || it.type == :nil }
              variables.each { @names[it] = "#{it.name}_#{@names.size + 1}" }
              variables.map { "    #{cpp_type(it.type)} #{@names[it]}{};" }
            end

            def cpp_type(type)
              case type
              in :Float then "float"
              in :Bool then "bool"
              in /\AU?Int\d+\z/ then "#{type.downcase}_t"
              end
            end

            def expression(node)
              case node
              in Compiler::ASTIR::BareRubyAST::IntegerNode then node.value.to_s
              in Compiler::ASTIR::BareRubyAST::FloatNode then "#{node.value}f"
              in Compiler::ASTIR::BareRubyAST::TrueNode then "true"
              in Compiler::ASTIR::BareRubyAST::FalseNode then "false"
              in Compiler::ASTIR::BareRubyAST::LocalVariableReadNode then @names.fetch(node.variable)
              in Compiler::ASTIR::BareRubyAST::WriteNode
                "#{@names.fetch(node.target.after.variable)} = #{expression(node.value.after)}"
              end
            end
          end
        end
      end
    end
  end
end
