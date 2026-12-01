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
              @changed = false
              @inferred = {}.compare_by_identity
              @instances = {}.compare_by_identity
            end

            # rubocop:disable-next Metrics/MethodLength -- one loop infers every program again until no type changes
            def infer
              replace_int_names
              loop do
                @changed = false
                @inferred = {}.compare_by_identity
                program = @root.programs.after
                until program.terminal?
                  infer_program(program)
                  program = program.after
                end
                break unless @changed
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
              argument_types = infer_arguments(call)
              positional_types = argument_types.select { |argument, _| argument.name.nil? }.values
              rows = lookup_method(self_type, call.name) if self_type
              key = instance_key(self_type, argument_types)
              callee =
                if rows&.first&.kind == :native_def then select_row(rows, self_type, positional_types)
                elsif rows && key then instance_for(rows.first, key)
                end
              call.callee = callee
              return unless callee

              bind_arguments(callee, argument_types.keys)
              infer_method(callee, self_type, argument_types) if callee.kind == :def
              callee.return_variable.type
            end

            def infer_arguments(call)
              types = {}.compare_by_identity
              argument = call.arguments.after
              until argument.terminal?
                types[argument] = infer_statements(argument.value)
                argument = argument.after
              end
              types
            end

            # rubocop:disable-next Metrics/AbcSize -- one method builds the receiver, positional and keyword parts of a tuple
            def instance_key(self_type, argument_types)
              types = [self_type, *argument_types.values]
              return if types.include?(nil)

              elements = types.map do |type_name|
                next type_name unless class_of(type_name) == :Integer

                type_name[0] == "U" ? :UInt : :Int
              end
              self_element = elements.shift
              keyword_elements, positional_elements = argument_types.keys.zip(elements).partition { it.first.name }
              [self_element, positional_elements.map(&:last), keyword_elements.map { [it.first.name, it.last] }.sort]
            end

            def instance_for(method_definition, key)
              instances = @instances[method_definition] ||= { key => method_definition }
              return instances[key] if instances.key?(key)

              copy = method_definition.duplicate
              clear_types(copy)
              instances.values.last.insert_after(copy)
              instances[key] = copy
            end

            def clear_types(node)
              node.type = nil if node.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)
              node.sub_code_blocks.each_value do |terminal_node|
                child = terminal_node.after
                until child.terminal?
                  clear_types(child)
                  child = child.after
                end
              end
              nil
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method binds the positional and then the keyword arguments
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method binds the positional and then the keyword arguments
            def bind_arguments(callee, arguments)
              positional_arguments, keyword_arguments = arguments.partition { it.name.nil? }
              parameters = []
              parameter = callee.positional_parameters.after
              until parameter.terminal?
                parameters << parameter
                parameter = parameter.after
              end
              optional_count = positional_arguments.size - parameters.count { it.value.after.terminal? }
              bound_parameters = parameters.reject do |candidate|
                next false if candidate.value.after.terminal?

                optional_count -= 1
                optional_count.negative?
              end
              positional_arguments.zip(bound_parameters) { |argument, bound| argument.parameter = bound&.variable }
              keyword_arguments.each do |argument|
                parameter = callee.keyword_parameters.after
                parameter = parameter.after until parameter.terminal? || parameter.variable.name == argument.name
                argument.parameter = (parameter.variable unless parameter.terminal?)
              end
              nil
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method widens self and each parameter before the body
            # rubocop:disable-next Metrics/MethodLength -- one method widens self and each parameter before the body
            def infer_method(method_definition, self_type, argument_types)
              scope = method_definition.body.after
              widen(scope.variables.after, self_type)
              argument_types.each { |argument, type| widen(argument.parameter, type) if argument.parameter }
              return if @inferred.key?(method_definition)

              @inferred[method_definition] = true
              supplied = argument_types.keys.to_h { [it.parameter, true] }.compare_by_identity
              [method_definition.positional_parameters, method_definition.keyword_parameters].each do |terminal_node|
                parameter = terminal_node.after
                until parameter.terminal?
                  omitted = !supplied.key?(parameter.variable) && !parameter.value.after.terminal?
                  widen(parameter.variable, infer_statements(parameter.value)) if omitted
                  parameter = parameter.after
                end
              end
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

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method grades every row by the rules of the row selection
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method grades every row by the rules of the row selection
            def select_row(rows, self_type, argument_types)
              grades = {}.compare_by_identity
              rows.each do |row|
                declared = []
                parameter = row.positional_parameters.after
                until parameter.terminal?
                  declared << parameter.variable.type
                  parameter = parameter.after
                end
                next unless declared.size == argument_types.size

                self_declared = row.body.after.variables.after.type
                pairs = (self_declared ? [[self_type, self_declared]] : []) + argument_types.zip(declared)
                row_grades = []
                pairs.each do |actual, expected|
                  integers = class_of(actual) == :Integer && class_of(expected) == :Integer && actual[0] == expected[0]
                  widening = (expected[/\d+/].to_i - actual[/\d+/].to_i if integers)
                  distance = ancestors(class_of(actual)).index(expected)
                  grade =
                    if actual == expected then [0, 0]
                    elsif widening&.positive? then [1, widening]
                    elsif distance then [2, distance]
                    end
                  row_grades << grade if grade
                end
                grades[row] = row_grades if row_grades.size == pairs.size
              end
              best = grades.reject do |_, own|
                grades.any? { |_, other| other != own && other.zip(own).all? { (it.first <=> it.last) <= 0 } }
              end
              best.size == 1 ? best.keys.first : grades.keys.last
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

              chains = [%i[Int8 Int16 Int32 Int64], %i[UInt8 UInt16 UInt32 UInt64]]
              chain = chains.find { it.include?(type_name) && it.include?(other) }
              chain[[chain.index(type_name), chain.index(other)].max] if chain
            end

            def widen(variable_definition, type_name)
              type = least_upper_bound(variable_definition.type, type_name)
              return if type.nil? || type == variable_definition.type

              variable_definition.type = type
              @changed = true
              nil
            end
          end
        end
      end
    end
  end
end
