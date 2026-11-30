# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InferTypes
          class DefinitionCollector
            def initialize(root)
              @root = root
              @definitions = {}
              @lexical_classes = []
            end

            def collect
              program = @root.programs.after
              until program.terminal?
                @lexical_classes = [:Object]
                collect_statements(program.scope.after)
                program = program.after
              end
              @definitions
            end

            private

            # rubocop:disable-next Metrics/MethodLength -- one case covers every kind of definition statement
            def collect_statements(scope_node)
              statement = scope_node.body.after
              until statement.terminal?
                owner =
                  case statement
                  in Compiler::ASTIR::BareRubyAST::ClassNode | Compiler::ASTIR::BareRubyAST::ModuleNode
                    class_name(statement)
                  in Compiler::ASTIR::BareRubyAST::SingletonClassNode then singleton_class_name(statement)
                  in Compiler::ASTIR::BareRubyAST::MethodDefinitionNode
                    register_method(method_definition_target(statement), statement)
                  else nil
                  end
                if owner
                  @lexical_classes.push(owner)
                  collect_statements(statement.body.after)
                  @lexical_classes.pop
                end
                statement = statement.after
              end
            end

            def class_name(definition_node)
              definition_node.constant_path.after => { name:, qualified:, receiver: }
              owner = @lexical_classes.last
              owner = receiver.after.terminal? ? :Object : lookup_constant(receiver.after) if qualified
              kind = definition_node.is_a?(Compiler::ASTIR::BareRubyAST::ClassNode) ? :class : :module
              @definitions.dig(owner, :constants, name) || add_class(name, kind, owner)
            end

            def singleton_class_name(definition_node)
              expression = definition_node.expression.after
              :"#<Class:#{expression.name ? lookup_constant(expression) : @lexical_classes.last}>"
            end

            def method_definition_target(method_definition)
              receiver = method_definition.receiver.after
              return @lexical_classes.last if receiver.terminal?

              :"#<Class:#{receiver.name ? lookup_constant(receiver) : @lexical_classes.last}>"
            end

            def register_method(owner, method_definition)
              same_names = (@definitions[owner][:methods][method_definition.name] ||= [])
              rows = method_definition.kind == :native_def && same_names.all? { it.kind == :native_def }
              same_names.clear unless rows
              same_names << method_definition
              nil
            end

            def add_class(name, kind, owner)
              full_name = owner == :Object ? name : :"#{owner}::#{name}"
              (@definitions[full_name] ||= { includes: [], methods: {}, constants: {} })[:kind] = kind
              singleton = :"#<Class:#{full_name}>"
              @definitions[singleton] ||= { kind: :singleton_class, includes: [], methods: {}, constants: {} }
              (@definitions[owner] ||= { includes: [], methods: {}, constants: {} })[:constants][name] = full_name
              full_name
            end

            def lookup_constant(read)
              read => { name:, qualified:, receiver: }
              owners =
                if !qualified then @lexical_classes.reverse
                elsif receiver.after.terminal? then [:Object]
                else [lookup_constant(receiver.after)]
                end
              owner = owners.find { @definitions.dig(it, :constants, name) }
              @definitions.dig(owner, :constants, name)
            end
          end
        end
      end
    end
  end
end
