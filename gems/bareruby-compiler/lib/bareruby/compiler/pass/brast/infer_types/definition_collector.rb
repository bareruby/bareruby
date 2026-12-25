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
            NO_FUNCTION = { function: nil, namespace: nil }.freeze
            UNDEF_METHOD = { kind: :undef_method, **NO_FUNCTION, forwarding: false, return_variable: nil }.freeze

            def initialize(root)
              @root = root
              @definitions = {}
              @lexical_classes = []
              @body_self_classes = []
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
              link_body_self_parents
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
                case statement
                in Compiler::ASTIR::BareRubyAST::MethodDefinitionNode
                  register_method(method_definition_target(statement), statement)
                in Compiler::ASTIR::BareRubyAST::CallNode[name: :include, span: ^class_span]
                  parent = lookup_constant(statement.arguments.after.value.after, @lexical_classes[...-1])
                  includes = @definitions[@lexical_classes.last][:includes]
                  includes.unshift(parent) unless includes.first == parent
                  statement.delete
                in Compiler::ASTIR::BareRubyAST::CallNode[name: :include | :extend,
                                                          receiver:] if receiver.after.terminal?
                  register_include(@lexical_classes.last, statement)
                in Compiler::ASTIR::BareRubyAST::CallNode[name: :undef_method, receiver:] if receiver.after.terminal?
                  replace_undef_method(@lexical_classes.last, statement)
                in Compiler::ASTIR::BareRubyAST::CallNode[name: :attr_reader | :attr_writer | :attr_accessor,
                                                          receiver:] if receiver.after.terminal?
                  replace_attribute(@lexical_classes.last, statement) if @lexical_classes.size > 1
                else collect_values(statement)
                end
                statement = following
              end
            end

            # rubocop:disable-next Metrics/MethodLength -- one method either collects the node or walks the blocks it always evaluates
            def collect_values(node)
              case node
              in Compiler::ASTIR::BareRubyAST::ClassNode | Compiler::ASTIR::BareRubyAST::ModuleNode |
                 Compiler::ASTIR::BareRubyAST::SingletonClassNode
                collect_definition(node)
              else
                evaluated_blocks(node).each do |terminal|
                  value = terminal.after
                  until value.terminal?
                    collect_values(value)
                    value = value.after
                  end
                end
              end
              nil
            end

            # The blocks are listed here instead of read from sub_code_blocks alone, because a definition that a branch,
            # a repetition or a method runs would change the definitions at run time.
            # rubocop:disable-next Metrics/MethodLength -- one case lists the blocks that every kind of node always evaluates
            def evaluated_blocks(node)
              case node
              in Compiler::ASTIR::BareRubyAST::MethodDefinitionNode | Compiler::ASTIR::BareRubyAST::BlockNode |
                 Compiler::ASTIR::BareRubyAST::LambdaNode | Compiler::ASTIR::BareRubyAST::WhileNode |
                 Compiler::ASTIR::BareRubyAST::UntilNode | Compiler::ASTIR::BareRubyAST::BeginNode
                []
              in Compiler::ASTIR::BareRubyAST::IfNode | Compiler::ASTIR::BareRubyAST::CaseNode then [node.predicate]
              in Compiler::ASTIR::BareRubyAST::ForNode then [node.collection]
              in Compiler::ASTIR::BareRubyAST::AndNode | Compiler::ASTIR::BareRubyAST::OrNode then [node.left]
              in Compiler::ASTIR::BareRubyAST::AndWriteNode | Compiler::ASTIR::BareRubyAST::OrWriteNode
                [node.target]
              in Compiler::ASTIR::BareRubyAST::CallNode[safe_navigation: true] then [node.receiver]
              else node.sub_code_blocks.values
              end
            end

            # rubocop:disable-next Metrics/MethodLength -- one method registers the definition and opens it around its body
            def collect_definition(definition_node)
              owner =
                case definition_node
                in Compiler::ASTIR::BareRubyAST::SingletonClassNode
                  opened = singleton_class_name(definition_node)
                  body_self = :"#<Class:#{opened}>"
                  @definitions[body_self] ||= { kind: :singleton_class, includes: [], methods: {}, constants: {} }
                  @body_self_classes << body_self unless @body_self_classes.include?(body_self)
                  opened
                else class_name(definition_node)
                end
              definition_node.body.after.variables.after.type = :"#<Class:#{owner}>"
              @lexical_classes.push(owner)
              collect_statements(definition_node.body.after)
              @lexical_classes.pop
              nil
            end

            def class_name(definition_node)
              definition_node.constant_path.after => { name:, qualified:, receiver: }
              owner = @lexical_classes.last
              if qualified
                owner = receiver.after.terminal? ? :Object : lookup_constant(receiver.after, @lexical_classes)
              end
              kind = definition_node.is_a?(Compiler::ASTIR::BareRubyAST::ClassNode) ? :class : :module
              @definitions.dig(owner, :constants, name) || add_class(name, kind, owner)
            end

            def singleton_class_name(definition_node)
              expression = definition_node.expression.after
              owner =
                case expression
                in Compiler::ASTIR::BareRubyAST::LocalVariableReadNode then @lexical_classes.last
                else lookup_constant(expression, @lexical_classes)
                end
              :"#<Class:#{owner}>"
            end

            def method_definition_target(method_definition)
              receiver = method_definition.receiver.after
              return @lexical_classes.last if receiver.terminal?

              owner =
                case receiver
                in Compiler::ASTIR::BareRubyAST::LocalVariableReadNode then @lexical_classes.last
                else lookup_constant(receiver, @lexical_classes)
                end
              :"#<Class:#{owner}>"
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
                name = lookup_constant(argument.value.after, @lexical_classes)
                includes << name unless includes.include?(name)
                argument = argument.before
              end
              # Deleting the call would make the statement before it the value of the body.
              call.replace(Compiler::ASTIR::BareRubyAST::NilNode.new(span: call.span))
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

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one loop places the reader and the writer of every name
            def replace_attribute(owner, call)
              argument = call.arguments.after
              until argument.terminal?
                name = argument.value.after.value
                definitions = []
                definitions << attribute_reader(argument.span, name) unless call.name == :attr_writer
                definitions << attribute_writer(argument.span, name) unless call.name == :attr_reader
                definitions.each do |definition|
                  call.insert_before(definition)
                  register_method(owner, definition)
                end
                argument = argument.after
              end
              call.delete
            end

            # rubocop:disable-next Metrics/MethodLength -- one method builds the scope and the read of a reader
            def attribute_reader(span, name)
              scope = Compiler::ASTIR::BareRubyAST::ScopeNode.new(span:)
              self_variable = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: nil, name: :self)
              scope.variables.insert_before(self_variable)
              return_variable = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: nil, name: nil)
              scope.variables.insert_before(return_variable)
              read = Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode.new(span:, name: :"@#{name}")
              scope.body.insert_before(read)
              attributes = { span:, name:, kind: :attr_reader, **NO_FUNCTION, forwarding: false, return_variable: }
              definition = Compiler::ASTIR::BareRubyAST::MethodDefinitionNode.new(**attributes)
              definition.body.insert_before(scope)
              definition
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one method builds the scope, the parameter and the assignment of a writer
            def attribute_writer(span, name)
              scope = Compiler::ASTIR::BareRubyAST::ScopeNode.new(span:)
              self_variable = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: nil, name: :self)
              scope.variables.insert_before(self_variable)
              variable = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: nil, name: nil)
              scope.variables.insert_before(variable)
              return_variable = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: nil, name: nil)
              scope.variables.insert_before(return_variable)
              write = Compiler::ASTIR::BareRubyAST::WriteNode.new(span:)
              target = Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode.new(span:, name: :"@#{name}")
              write.target.insert_before(target)
              write.value.insert_before(Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span:, variable:))
              scope.body.insert_before(write)
              attributes = { span:, name: :"#{name}=", kind: :attr_writer, **NO_FUNCTION, forwarding: false,
                             return_variable: }
              definition = Compiler::ASTIR::BareRubyAST::MethodDefinitionNode.new(**attributes)
              parameter = Compiler::ASTIR::BareRubyAST::ParameterNode.new(span:, variable:)
              definition.positional_parameters.insert_before(parameter)
              definition.body.insert_before(scope)
              definition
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

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one loop links each body self and the singleton classes above it
            def link_body_self_parents
              pending = @body_self_classes.dup
              until pending.empty?
                body_self = pending.shift
                opened = body_self.to_s.delete_prefix("#<Class:").delete_suffix(">").to_sym
                parent = @definitions.dig(opened, :includes, 0)
                next unless parent

                parent_singleton = :"#<Class:#{parent}>"
                includes = @definitions[body_self][:includes]
                next if includes.first == parent_singleton

                includes.unshift(parent_singleton)
                next unless @definitions.dig(parent, :kind) == :singleton_class

                @definitions[parent_singleton] ||= { kind: :singleton_class, includes: [], methods: {}, constants: {} }
                pending << parent_singleton
              end
              nil
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one method follows the three forms of a constant to the definition it reaches
            def lookup_constant(read, lexical_classes)
              read => { name:, qualified:, receiver: }
              owners =
                if !qualified
                  lexical = lexical_classes.reverse - [:Object]
                  [*lexical, *ancestors(lexical.first || :Object), *ancestors(:Object)]
                elsif receiver.after.terminal? then ancestors(:Object)
                else
                  base = lookup_constant(receiver.after, lexical_classes)
                  base == :Object ? ancestors(base) : ancestors(base).take_while { it != :Object }
                end
              owner = owners.find { @definitions.dig(it, :constants, name) }
              return @definitions.dig(owner, :constants, name) if owner

              raise Compiler::Error, "#{read.span.path}:#{read.span.start_line}: cannot resolve constant #{name}"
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
          end
        end
      end
    end
  end
end
