# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InferTypes
          # TypeInferrer stays one class instead of one per kind of node, so it grows with each kind of node it infers.
          class TypeInferrer # rubocop:disable Metrics/ClassLength
            INT_WIDTH = 32

            def initialize(root, definitions)
              @root = root
              @definitions = definitions
              @inferred = {}.compare_by_identity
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

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every kind of node it infers
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every kind of node it infers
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
              in Compiler::ASTIR::BareRubyAST::CallNode then infer_call(node)
              in Compiler::ASTIR::BareRubyAST::ReturnNode[target:, value:]
                type = infer_statements(value)
                widen(target.return_variable, type) if target.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
                nil
              in Compiler::ASTIR::BareRubyAST::ClassNode | Compiler::ASTIR::BareRubyAST::ModuleNode |
                 Compiler::ASTIR::BareRubyAST::SingletonClassNode
                infer_statements(node.body.after.body)
              else nil
              end
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method follows a call in the order it evaluates
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method follows a call in the order it evaluates
            def infer_call(call)
              receiver = call.receiver.after
              if receiver.terminal?
                scope = call.parent
                until scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) && (scope.variables.after in { name: :self })
                  scope = scope.parent
                end
                self_type = scope.variables.after.type
              else
                self_type = infer_node(receiver)
              end
              arguments = []
              argument = call.arguments.after
              until argument.terminal?
                arguments << argument if argument.name.nil?
                argument = argument.after
              end
              argument_types = arguments.map { infer_statements(it.value) }
              rows = lookup_method(self_type, call.name) if self_type
              callee = (rows.first if rows&.first&.kind == :def)
              call.callee = callee
              parameter = callee&.positional_parameters&.after
              arguments.each do |positional|
                positional.parameter = (parameter.variable if parameter in Compiler::ASTIR::BareRubyAST::ParameterNode)
                parameter = parameter.after if parameter in Compiler::ASTIR::BareRubyAST::ParameterNode
              end
              return unless callee

              infer_method(callee, self_type, argument_types)
              callee.return_variable.type
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one method widens self and each parameter before the body
            def infer_method(method_definition, self_type, argument_types)
              scope = method_definition.body.after
              widen(scope.variables.after, self_type)
              parameter = method_definition.positional_parameters.after
              argument_types.each do |type|
                break if parameter.terminal?

                widen(parameter.variable, type)
                parameter = parameter.after
              end
              return if @inferred.key?(method_definition)

              @inferred[method_definition] = true
              widen(method_definition.return_variable, infer_statements(scope.body))
              nil
            end

            def lookup_method(type_name, name)
              rows = ancestors(class_of(type_name)).filter_map { @definitions[it][:methods][name] }.first
              rows unless rows&.first&.kind == :undef_method
            end

            # rubocop:disable-next Metrics/MethodLength -- one loop applies the insertion rule of the search order to every include
            def ancestors(class_name)
              entry = @definitions[class_name]
              return [] unless entry

              list = [class_name]
              entry[:includes].each do |included|
                position = 1
                ancestors(included).each do |ancestor|
                  index = list.index(ancestor)
                  if index.nil?
                    list.insert(position, ancestor)
                    position += 1
                  elsif index >= position
                    position = index + 1
                  end
                end
              end
              list
            end

            def class_of(type_name)
              case type_name
              in :Int8 | :Int16 | :Int32 | :Int64 | :UInt8 | :UInt16 | :UInt32 | :UInt64 then :Integer
              in :nil then :NilClass
              else type_name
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
