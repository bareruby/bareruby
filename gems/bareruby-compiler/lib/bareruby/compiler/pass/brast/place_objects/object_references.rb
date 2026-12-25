# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Finds which objects each variable can refer to. An object stands for every object that one call of new
          # creates. A variable takes the objects of every value that any call or assignment gives it, so it can seem to
          # refer to more objects but never to fewer.
          # ObjectReferences stays one class because the value of every node depends on the same table.
          class ObjectReferences # rubocop:disable Metrics/ClassLength
            # A value of these types is not a reference to an object.
            VALUE_TYPES = %w[Bool Float Symbol never nil Int8 Int16 Int32 Int64 UInt8 UInt16 UInt32 UInt64].freeze

            # The values in these chains are not the value of the node.
            UNUSED_CHAINS = %i[predicate exceptions target variables ensure_clause ensure_clauses].freeze
            ELEMENT_CHAINS = %i[elements conditions rescue_clauses].freeze

            def self.reference?(type) = !type.nil? && !VALUE_TYPES.include?(type.to_s.delete_suffix("?"))

            def initialize(root)
              @referred = {}.compare_by_identity
              @created = {}.compare_by_identity
              @nodes = []
              collect(root)
              loop do
                size = references_size
                @nodes.each { give(it) }
                break if references_size == size
              end
            end

            def variables = @referred.keys.grep(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)

            def objects_of(holder) = @referred.fetch(holder, {}).keys

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every node that has a value
            # rubocop:disable-next Metrics/MethodLength -- one case covers every node that has a value
            def value(node)
              case node
              when Compiler::ASTIR::BareRubyAST::LocalVariableReadNode
                self.class.reference?(node.type) ? objects_of(node.variable) : []
              when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode then call_value(node)
              when Compiler::ASTIR::BareRubyAST::NewInstanceNode then @created.fetch(enclosing_method(node), [])
              when Compiler::ASTIR::BareRubyAST::YieldNode, Compiler::ASTIR::BareRubyAST::ProcCallNode
                (node.callees || []).flat_map { objects_of(it) }
              when Compiler::ASTIR::BareRubyAST::OrWriteNode, Compiler::ASTIR::BareRubyAST::AndWriteNode
                last_value(node.value) + target_value(node.target.after)
              when Compiler::ASTIR::BareRubyAST::WhileNode, Compiler::ASTIR::BareRubyAST::UntilNode,
                   Compiler::ASTIR::BareRubyAST::ForNode
                objects_of(node)
              else nested_value(node)
              end
            end

            private

            def collect(node)
              @nodes << node
              (@created[node.callee] ||= []) << node if creates?(node)
              node.sub_code_blocks.each_value { |terminal| nodes(terminal).each { collect(it) } }
            end

            def creates?(node)
              case node
              when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode
                return false unless node.callee

                body = node.callee.body.after.sub_code_blocks[:body]
                body&.before.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode)
              else false
              end
            end

            def references_size = @referred.each_value.sum(&:size)

            def nodes(terminal)
              nodes = []
              node = terminal.after
              until node.terminal?
                nodes << node
                node = node.after
              end
              nodes
            end

            def enclosing_method(node)
              node = node.parent until node.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              node
            end

            def refer(holder, objects)
              referred = (@referred[holder] ||= {}.compare_by_identity)
              objects.each { referred[it] = true }
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every node that gives a value to a variable
            # rubocop:disable-next Metrics/MethodLength -- one case covers every node that gives a value to a variable
            def give(node)
              case node
              when Compiler::ASTIR::BareRubyAST::WriteNode, Compiler::ASTIR::BareRubyAST::OrWriteNode,
                   Compiler::ASTIR::BareRubyAST::AndWriteNode
                target = node.target.after
                refer(target.variable, last_value(node.value)) if local?(target)
              when Compiler::ASTIR::BareRubyAST::ParameterNode then refer(node.variable, last_value(node.value))
              when Compiler::ASTIR::BareRubyAST::ScopeNode
                refer(node.parent, last_value(node.body))
              when Compiler::ASTIR::BareRubyAST::ReturnNode, Compiler::ASTIR::BareRubyAST::BreakNode,
                   Compiler::ASTIR::BareRubyAST::NextNode
                refer(node.target, last_value(node.value)) if node.target
              when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode,
                   Compiler::ASTIR::BareRubyAST::NewInstanceNode
                give_arguments(node)
              when Compiler::ASTIR::BareRubyAST::YieldNode, Compiler::ASTIR::BareRubyAST::ProcCallNode
                values = nodes(node.arguments).flat_map { last_value(it.value) }
                (node.callees || []).each { |literal| parameters(literal).each { refer(it, values) } }
              when Compiler::ASTIR::BareRubyAST::RescueNode
                refer(node.variable, raised_objects) if node.variable
              end
            end

            def local?(target) = target.is_a?(Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode)

            def parameters(definition)
              terminals = [definition.positional_parameters, definition.keyword_parameters]
              terminals.flat_map { nodes(it) }.map(&:variable)
            end

            def give_arguments(call)
              methods_called(call).reject { it.body.after.terminal? }.each do |method|
                refer(method.body.after.variables.after, receiver_value(call))
                nodes(call.arguments).each { give_argument(call, method, it) }
              end
            end

            # The tree keeps no parameter of nil_callee for an argument, so the argument can be any parameter.
            def give_argument(call, method, argument)
              taking = method.equal?(call.callee) ? [argument.parameter].compact : parameters(method)
              taking.each { refer(it, last_value(argument.value)) }
            end

            def methods_called(call)
              methods = [call.callee]
              methods << call.nil_callee if call.is_a?(Compiler::ASTIR::BareRubyAST::CallNode)
              methods.compact
            end

            def receiver_value(call)
              return value(call) if call.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode)
              if call.is_a?(Compiler::ASTIR::BareRubyAST::CallNode) && !call.receiver.after.terminal?
                return last_value(call.receiver)
              end

              objects_of(self_variable(call))
            end

            def self_variable(node)
              scope = node.parent
              until scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) && (scope.variables.after in { name: :self })
                scope = scope.parent
                scope = scope.body.after if scope.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              end
              scope.variables.after
            end

            def last_value(terminal) = terminal.after.terminal? ? [] : value(terminal.before)

            def target_value(target) = local?(target) ? objects_of(target.variable) : []

            def call_value(call)
              return last_value(call.arguments.before.value) if attribute_write?(call)
              return [call] if creates?(call)

              methods_called(call).flat_map { objects_of(it) }
            end

            def attribute_write?(call)
              call in Compiler::ASTIR::BareRubyAST::CallNode[attribute_write: true]
            end

            # A node that jumps out of other nodes gives its value to the node that it goes to.
            def nested_value(node)
              inner = node.sub_code_blocks.flat_map do |name, terminal|
                next [] if UNUSED_CHAINS.include?(name)
                next last_value(terminal) unless ELEMENT_CHAINS.include?(name)

                node.is_a?(Compiler::ASTIR::BareRubyAST::WhenNode) ? [] : nodes(terminal).flat_map { value(it) }
              end
              inner + objects_of(node)
            end

            def raised_objects
              raises = @nodes.grep(Compiler::ASTIR::BareRubyAST::RaiseExceptionNode)
              raises.flat_map { nodes(it.arguments) }.flat_map { last_value(it.value) }
            end
          end
        end
      end
    end
  end
end
