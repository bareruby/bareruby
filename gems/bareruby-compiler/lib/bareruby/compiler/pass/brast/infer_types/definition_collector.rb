# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InferTypes
          # DefinitionCollector stays one class instead of one per kind of definition statement,
          # so it grows with each kind of definition the language accepts.
          class DefinitionCollector # rubocop:disable Metrics/ClassLength
            UNDEF_METHOD = { kind: :undef_method, function: nil, forwarding: false, return_variable: nil }.freeze

            def initialize(root)
              @root = root
              @definitions = {}
              @lexical_classes = []
            end

            def collect
              program = @root.programs.after
              until program.terminal?
                @lexical_classes = [:Object]
                program.scope.after.variables.after.type = :Object
                collect_statements(program.scope.after)
                program = program.after
              end
              apply_parents
              @definitions
            end

            private

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every kind of definition statement
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every kind of definition statement
            def collect_statements(scope_node)
              class_span = (scope_node.parent.span if scope_node.parent.is_a?(Compiler::ASTIR::BareRubyAST::ClassNode))
              statement = scope_node.body.after
              until statement.terminal?
                following = statement.after
                owner =
                  case statement
                  in Compiler::ASTIR::BareRubyAST::ClassNode | Compiler::ASTIR::BareRubyAST::ModuleNode
                    class_name(statement)
                  in Compiler::ASTIR::BareRubyAST::SingletonClassNode then singleton_class_name(statement)
                  in Compiler::ASTIR::BareRubyAST::MethodDefinitionNode
                    register_method(method_definition_target(statement), statement)
                  in Compiler::ASTIR::BareRubyAST::CallNode[name: :include, span: ^class_span]
                    parent = lookup_constant(statement.arguments.after.value.after)
                    includes = @definitions[@lexical_classes.last][:includes]
                    includes.unshift(parent) unless includes.first == parent
                    statement.delete
                  in Compiler::ASTIR::BareRubyAST::CallNode[name: :include | :extend, receiver:]
                    register_include(@lexical_classes.last, statement) if receiver.after.terminal?
                  in Compiler::ASTIR::BareRubyAST::CallNode[name: :undef_method, receiver:]
                    replace_undef_method(@lexical_classes.last, statement) if receiver.after.terminal?
                  else nil
                  end
                if owner
                  statement.body.after.variables.after.type = :"#<Class:#{owner}>"
                  @lexical_classes.push(owner)
                  collect_statements(statement.body.after)
                  @lexical_classes.pop
                end
                statement = following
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

            def register_include(owner, call)
              includes = @definitions[call.name == :extend ? :"#<Class:#{owner}>" : owner][:includes]
              argument = call.arguments.before
              until argument.terminal?
                name = lookup_constant(argument.value.after)
                includes << name unless includes.include?(name)
                argument = argument.before
              end
              call.delete
            end

            def replace_undef_method(owner, call)
              argument = call.arguments.after
              until argument.terminal?
                attributes = { span: argument.span, name: argument.value.after.value, **UNDEF_METHOD }
                definition = Compiler::ASTIR::BareRubyAST::MethodDefinitionNode.new(**attributes)
                call.insert_before(definition)
                register_method(owner, definition)
                argument = argument.after
              end
              call.delete
            end

            def add_class(name, kind, owner)
              full_name = owner == :Object ? name : :"#{owner}::#{name}"
              (@definitions[full_name] ||= { includes: [], methods: {}, constants: {} })[:kind] = kind
              singleton = :"#<Class:#{full_name}>"
              @definitions[singleton] ||= { kind: :singleton_class, includes: [], methods: {}, constants: {} }
              (@definitions[owner] ||= { includes: [], methods: {}, constants: {} })[:constants][name] = full_name
              full_name
            end

            # rubocop:disable-next Metrics/MethodLength -- one branch per case of the parent rule
            def apply_parents
              @definitions.each do |name, entry|
                singleton_parent =
                  case [entry[:kind], name]
                  in [:module, _] then :Module
                  in [:class, :BasicObject] then :Class
                  in [:class, _]
                    entry[:includes].unshift(:Object) unless @definitions.dig(entry[:includes].first, :kind) == :class
                    :"#<Class:#{entry[:includes].first}>"
                  else next
                  end
                @definitions[:"#<Class:#{name}>"][:includes].unshift(singleton_parent)
              end
              nil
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
