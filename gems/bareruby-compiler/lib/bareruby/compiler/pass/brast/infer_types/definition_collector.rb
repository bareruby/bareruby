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

            def collect_statements(scope_node)
              statement = scope_node.body.after
              until statement.terminal?
                if statement in Compiler::ASTIR::BareRubyAST::ClassNode | Compiler::ASTIR::BareRubyAST::ModuleNode
                  @lexical_classes.push(class_name(statement))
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
