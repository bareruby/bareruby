# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InferTypes
          class TypeInferrer
            INT_WIDTH = 32

            def initialize(root, definitions)
              @root = root
              @definitions = definitions
            end

            def infer
              replace_int_names
              program = @root.programs.after
              until program.terminal?
                infer_program(program)
                program = program.after
              end
              nil
            end

            private

            # rubocop:disable-next Metrics/AbcSize -- one loop walks the variable chain of every native_def row in the table
            def replace_int_names
              names = { Int: :"Int#{INT_WIDTH}", Byte: :UInt8, Int?: :"Int#{INT_WIDTH}?", Byte?: :UInt8? }
              rows = @definitions.values.flat_map { it[:methods].values.flatten }.select { it.kind == :native_def }
              rows.each do |row|
                variable = row.body.after.variables.after
                until variable.terminal?
                  variable.type = names.fetch(variable.type, variable.type)
                  variable = variable.after
                end
              end
              nil
            end

            def infer_program(program)
              infer_statements(program.scope.after.body)
              nil
            end

            def infer_statements(terminal)
              type = :nil
              statement = terminal.after
              until statement.terminal?
                type = infer_node(statement)
                statement = statement.after
              end
              type
            end

            # rubocop:disable-next Metrics/CyclomaticComplexity, Metrics/MethodLength -- one case covers every kind of node it infers
            def infer_node(node)
              case node
              in Compiler::ASTIR::BareRubyAST::IntegerNode[value:] then integer_type(value)
              in Compiler::ASTIR::BareRubyAST::FloatNode then :Float
              in Compiler::ASTIR::BareRubyAST::TrueNode | Compiler::ASTIR::BareRubyAST::FalseNode then :Bool
              in Compiler::ASTIR::BareRubyAST::NilNode then :nil
              in Compiler::ASTIR::BareRubyAST::VariableReadNode[
                variable: Compiler::ASTIR::BareRubyAST::VariableDefinitionNode => variable
              ]
                variable.type
              in Compiler::ASTIR::BareRubyAST::WriteNode[target:, value:]
                return unless target.after in { variable: Compiler::ASTIR::BareRubyAST::VariableDefinitionNode => variable }

                type = infer_statements(value)
                widen(variable, type)
                type
              in Compiler::ASTIR::BareRubyAST::ClassNode | Compiler::ASTIR::BareRubyAST::ModuleNode |
                 Compiler::ASTIR::BareRubyAST::SingletonClassNode
                infer_statements(node.body.after.body)
              else nil
              end
            end

            def integer_type(value) = value.bit_length < 32 ? :Int32 : :Int64

            def least_upper_bound(type_name, other)
              return other if type_name.nil?
              return type_name if other.nil? || type_name == other

              nil
            end

            def widen(variable_definition, type_name)
              type = least_upper_bound(variable_definition.type, type_name)
              variable_definition.type = type if type
              nil
            end
          end
        end
      end
    end
  end
end
