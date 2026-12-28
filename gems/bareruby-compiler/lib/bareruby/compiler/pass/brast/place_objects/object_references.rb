# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Finds which objects each variable can refer to, and which objects each of those objects keeps. An object
          # stands for every object that one call of new or one literal creates. A variable takes the objects of every
          # value that any call or assignment gives it, so it can seem to refer to more objects but never fewer.
          # The tree has no node that creates the main object, a class, or the place of the global variables, so a
          # Symbol stands for each of them. A class keeps its class variables and constants.
          # ObjectReferences stays one class because the value of every node depends on the same table.
          class ObjectReferences # rubocop:disable Metrics/ClassLength
            # A value of these types is not a reference to an object.
            VALUE_TYPES = %w[Bool Float Symbol never nil Int8 Int16 Int32 Int64 UInt8 UInt16 UInt32 UInt64].freeze

            # The values in these chains are not the value of the node.
            UNUSED_CHAINS = %i[predicate exceptions target variables ensure_clause ensure_clauses].freeze
            ELEMENT_CHAINS = %i[elements conditions rescue_clauses].freeze

            CLASS_DEFINITIONS = [
              Compiler::ASTIR::BareRubyAST::ClassNode, Compiler::ASTIR::BareRubyAST::ModuleNode,
              Compiler::ASTIR::BareRubyAST::SingletonClassNode
            ].freeze

            MAIN = :main
            GLOBALS = :globals
            OBJECT = :"#<Class:Object>"

            def self.reference?(type) = !type.nil? && !VALUE_TYPES.include?(type.to_s.delete_suffix("?"))

            # rubocop:disable-next Metrics/MethodLength -- one line makes each table that the nodes fill
            def initialize(root)
              @referred = {}.compare_by_identity
              @created = {}.compare_by_identity
              @contents = {}.compare_by_identity
              @nodes = []
              @classes = {}
              @variable_nodes = {}.compare_by_identity
              @led = {}.compare_by_identity
              @kept = {}.compare_by_identity
              collect(root)
              loop do
                size = references_size
                @nodes.each { give(it) }
                break if references_size == size
              end
            end

            def objects_of(holder) = @referred.fetch(holder, {}).keys

            def fields(object) = @contents.fetch(object, {}).keys

            def contents(object, field) = @contents.dig(object, field)&.keys || []

            # The objects that can refer to one of the given objects, directly or through other objects.
            # References that only the hidden objects keep do not count.
            def leading_objects(objects, hidden)
              leading = objects.to_h { [it, true] }.compare_by_identity
              loop do
                size = leading.size
                @contents.each do |object, fields|
                  next if hidden.any? { it.equal?(object) }

                  leading[object] = true if fields.each_value.any? { |kept| kept.each_key.any? { leading.key?(it) } }
                end
                break if leading.size == size
              end
              leading
            end

            # Whether an object that the source refers to can be, or can keep, one of the objects. A method that nothing
            # calls has no objects, so there every source can.
            def leads_to?(source, objects)
              led = led_objects(source)
              led.empty? || objects.empty? || objects.any? { led.key?(it) }
            end

            # Those of the objects that the node leads to, or what the node refers to when it leads to none of them.
            def objects_among(node, objects)
              led = led_objects(node)
              found = objects.select { led.key?(it) }
              found.empty? ? referred_objects(node) : found
            end

            # The root stands for everything that lasts until the program ends.
            def referred_objects(node)
              case node
              when Compiler::ASTIR::BareRubyAST::RootNode then permanent_objects
              when Compiler::ASTIR::BareRubyAST::VariableDefinitionNode then objects_of(node)
              else value(node)
              end
            end

            # Whether the variable can lead to something that one of the holders keeps, whatever way the object took.
            def shares?(variable, holders)
              kept = holders.flat_map { |holder| referred_objects(holder) }.flat_map { kept_contents(it) }
              kept.any? { led_objects(variable).key?(it) }
            end

            def permanent_objects = @contents.keys.grep(Symbol)

            # A constant that refers to the class, or nil when the source never reads one.
            def class_constant(class_object) = @classes[class_object]

            # A node that assigns the variable that the object keeps.
            def variable_node(object, name) = @variable_nodes.fetch(object).fetch(name)

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every node that has a value
            # rubocop:disable-next Metrics/MethodLength -- one case covers every node that has a value
            def value(node)
              case node
              when Compiler::ASTIR::BareRubyAST::LocalVariableReadNode then objects_of(node.variable)
              when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode then call_value(node)
              when Compiler::ASTIR::BareRubyAST::NewInstanceNode then @created.fetch(enclosing_method(node), [])
              when Compiler::ASTIR::BareRubyAST::ArrayNode, Compiler::ASTIR::BareRubyAST::RangeNode,
                   Compiler::ASTIR::BareRubyAST::InterpolatedStringNode
                [node]
              when Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode then text_value(node)
              when Compiler::ASTIR::BareRubyAST::RaiseExceptionNode then raised_value(node)
              when Compiler::ASTIR::BareRubyAST::BlockNode, Compiler::ASTIR::BareRubyAST::LambdaNode
                [node.environment].compact
              when Compiler::ASTIR::BareRubyAST::PrimitiveCallNode then primitive_value(node)
              when Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode,
                   Compiler::ASTIR::BareRubyAST::GlobalVariableReadNode,
                   Compiler::ASTIR::BareRubyAST::ClassVariableReadNode, Compiler::ASTIR::BareRubyAST::ConstantReadNode
                self.class.reference?(node.type) ? kept_value(node) : []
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

            def self_variable(node)
              scope = node.parent
              until scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) && (scope.variables.after in { name: :self })
                scope = scope.parent
                scope = scope.body.after if scope.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              end
              scope.variables.after
            end

            # The objects that keep the variable that the node reads or writes.
            # rubocop:disable-next Metrics/MethodLength -- one case covers every kind of variable
            def keepers(node)
              case node
              when Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode,
                   Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode
                objects_of(self_variable(node))
              when Compiler::ASTIR::BareRubyAST::GlobalVariableReadNode,
                   Compiler::ASTIR::BareRubyAST::GlobalVariableTargetNode
                [GLOBALS]
              when Compiler::ASTIR::BareRubyAST::ConstantTargetNode
                node.owners ? owner_classes(node) : assigned_classes(node)
              when Compiler::ASTIR::BareRubyAST::ClassVariableReadNode,
                   Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode, Compiler::ASTIR::BareRubyAST::ConstantReadNode
                owner_classes(node)
              else []
              end
            end

            # The objects and everything that they lead to.
            def kept_objects(objects)
              visited = {}.compare_by_identity
              until objects.empty?
                object, *objects = objects
                next if visited.key?(object)

                visited[object] = true
                objects += fields(object).flat_map { contents(object, it) }
              end
              visited.keys
            end

            private

            def owner_classes(node) = (node.owners || []).map { :"#<Class:#{it}>" }

            # InferTypes gives no owners to a target that only writes, because the place of the target tells the class
            # that keeps the constant.
            def assigned_classes(target)
              return last_value(target.receiver) unless target.receiver.after.terminal?
              return [OBJECT] if target.qualified

              definition = target.parent
              definition = definition.parent until definition.nil? || CLASS_DEFINITIONS.any? { definition.is_a?(it) }
              [definition ? definition.body.after.variables.after.type : OBJECT]
            end

            def kept_contents(object)
              @kept[object] ||= kept_objects(fields(object).flat_map { contents(object, it) })
            end

            def led_objects(source)
              @led[source] ||= kept_objects(referred_objects(source)).to_h { [it, true] }.compare_by_identity
            end

            def collect(node)
              @nodes << node
              (@created[node.callee] ||= []) << node if creates?(node)
              @classes[constant_class(node)] ||= node if class_constant?(node)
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

            def class_constant?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::ConstantReadNode) && class_type?(node.type)
            end

            def class_type?(type) = type.to_s.start_with?("#<Class:")

            # The type has a ? at the end when the constant can hold nil in place of its class.
            def constant_class(constant) = constant.type.to_s.delete_suffix("?").to_sym

            def references_size
              [@referred, *@contents.values].sum { |table| table.each_value.sum(&:size) }
            end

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
              return if holder.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode) && value_type?(holder.type)

              referred = (@referred[holder] ||= {}.compare_by_identity)
              objects.each { referred[it] = true }
            end

            def keep(object, field, objects)
              return if objects.empty? || value_type?(part_type(object, field))

              kept = ((@contents[object] ||= {})[field] ||= {}.compare_by_identity)
              objects.each { kept[it] = true }
            end

            # A place of such a type never refers to an object. The analysis does not follow the order of assignments,
            # so a variable that is always nil can seem to take what the assigned variable referred to earlier.
            def value_type?(type) = !type.nil? && !self.class.reference?(type)

            # The type of an element or an end. The target of the assignment tells the types of the other parts.
            def part_type(object, field)
              case [object, field]
              in [Compiler::ASTIR::BareRubyAST::ArrayNode, :element] then object.type.to_s[/\AArray\[(.*)\]\z/, 1]
              in [Compiler::ASTIR::BareRubyAST::RangeNode, :@begin] then object.type.to_s[/\ARange\[(.*), /, 1]
              in [Compiler::ASTIR::BareRubyAST::RangeNode, :@end] then object.type.to_s[/, (.*)\]\z/, 1]
              else nil
              end
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every node that gives a value to a variable
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every node that gives a value to a variable
            def give(node)
              case node
              when Compiler::ASTIR::BareRubyAST::WriteNode, Compiler::ASTIR::BareRubyAST::OrWriteNode,
                   Compiler::ASTIR::BareRubyAST::AndWriteNode
                assign(node.target.after, last_value(node.value))
              when Compiler::ASTIR::BareRubyAST::ParameterNode then refer(node.variable, last_value(node.value))
              when Compiler::ASTIR::BareRubyAST::ArrayNode
                keep(node, :element, nodes(node.elements).flat_map { value(it) })
              when Compiler::ASTIR::BareRubyAST::RangeNode
                keep(node, :@begin, last_value(node.left))
                keep(node, :@end, last_value(node.right))
              when Compiler::ASTIR::BareRubyAST::PrimitiveCallNode then store_element(node) if node.name == :array_store
              when Compiler::ASTIR::BareRubyAST::EnvironmentNode
                keep(node, :captured, [*node.variables.flat_map { objects_of(it) }, *node.outer])
              when Compiler::ASTIR::BareRubyAST::ScopeNode
                refer(node.variables.after, permanent_self(node))
                refer(node.parent, last_value(node.body))
              when Compiler::ASTIR::BareRubyAST::ReturnNode, Compiler::ASTIR::BareRubyAST::NextNode
                refer(node.target, last_value(node.value)) if node.target
              when Compiler::ASTIR::BareRubyAST::BreakNode
                # The call that takes the block gives the value.
                target = node.target
                target = target.parent if target.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode)
                refer(target, last_value(node.value)) if target
              when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode,
                   Compiler::ASTIR::BareRubyAST::NewInstanceNode, Compiler::ASTIR::BareRubyAST::RaiseExceptionNode
                give_arguments(node)
              when Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode
                bodies = methods_called(node).map(&:body).reject { it.after.terminal? }
                bodies.each { refer(it.after.variables.after, last_value(node.body)) }
              when Compiler::ASTIR::BareRubyAST::YieldNode, Compiler::ASTIR::BareRubyAST::ProcCallNode
                values = nodes(node.arguments).flat_map { last_value(it.value) }
                (node.callees || []).each do |literal|
                  parameters(literal).each { refer(it, values) }
                  give_block(node, literal)
                end
              when Compiler::ASTIR::BareRubyAST::RescueNode
                refer(node.variable, raised_objects) if node.variable
              end
            end

            # The programs and the bodies of the classes run with a self that no call gives them.
            def permanent_self(scope)
              case scope.parent
              when Compiler::ASTIR::BareRubyAST::ProgramNode then [MAIN]
              when Compiler::ASTIR::BareRubyAST::ClassNode, Compiler::ASTIR::BareRubyAST::ModuleNode,
                   Compiler::ASTIR::BareRubyAST::SingletonClassNode
                [scope.variables.after.type]
              else []
              end
            end

            # An assignment in a method that nothing calls has no type and stores no object. A target of a value type
            # stores no object either.
            def assign(target, objects)
              return refer(target.variable, objects) if local?(target)
              return unless self.class.reference?(target.type)

              keepers(target).each do |keeper|
                (@variable_nodes[keeper] ||= {})[target.name] = target
                keep(keeper, target.name, objects)
              end
            end

            def store_element(call)
              objects = last_value(call.arguments)
              objects_of(self_variable(call)).each { keep(it, :element, objects) }
            end

            def local?(target) = target.is_a?(Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode)

            def kept_value(node)
              return [constant_class(node)] if class_constant?(node)

              keepers(node).flat_map { contents(it, node.name) }
            end

            def primitive_value(call)
              return nested_value(call) unless call.name == :array_element

              objects_of(self_variable(call)).flat_map { contents(it, :element) }
            end

            def parameters(definition)
              terminals = [definition.positional_parameters, definition.keyword_parameters]
              terminals.flat_map { nodes(it) }.map(&:variable)
            end

            def give_arguments(call)
              methods_called(call).each do |method|
                next if method.body.after.terminal?

                refer(method.body.after.variables.after, receiver_value(call))
                nodes(call.arguments).each { give_argument(call, method, it) }
                give_block(call, method)
              end
            end

            def give_block(call, method)
              nodes(method.block_parameter).each { refer(it.variable, block_value(call)) }
            end

            # The tree keeps no parameter of nil_callee for an argument, so the argument can be any parameter.
            def give_argument(call, method, argument)
              taking = method.equal?(call.callee) ? [argument.parameter].compact : parameters(method)
              taking.each { refer(it, last_value(argument.value)) }
            end

            def block_value(call)
              call.sub_code_blocks.key?(:block) ? last_value(call.block) : []
            end

            # These nodes call initialize of the object that they create.
            def creates_receiver?(call)
              call.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode) ||
                call.is_a?(Compiler::ASTIR::BareRubyAST::RaiseExceptionNode)
            end

            def methods_called(call)
              case call
              when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode
                [call.callee, call.nil_callee].compact
              else [call.callee].compact
              end
            end

            def receiver_value(call)
              return value(call) if creates_receiver?(call)
              if call.is_a?(Compiler::ASTIR::BareRubyAST::CallNode) && !call.receiver.after.terminal?
                return last_value(call.receiver)
              end

              objects_of(self_variable(call))
            end

            def last_value(terminal) = terminal.after.terminal? ? [] : value(terminal.before)

            def target_value(target)
              local?(target) ? objects_of(target.variable) : keepers(target).flat_map { contents(it, target.name) }
            end

            def call_value(call)
              return last_value(call.arguments.before.value) if attribute_write?(call)
              return [call] if creates?(call)

              gives_block = methods_called(call).any? { it in { kind: :builtin_def, name: :proc | :lambda } }
              given = gives_block ? last_value(call.block) : methods_called(call).flat_map { objects_of(it) }
              given + objects_of(call)
            end

            # An interpolated string calls to_s of every value that is not a String.
            def text_value(node)
              text = node.callee ? [] : last_value(node.body)
              text + methods_called(node).flat_map { objects_of(it) }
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

            # A raise of a class creates the exception, and other raises take an exception.
            def raised_value(node)
              node.exception_class ? [node] : nodes(node.arguments).flat_map { last_value(it.value) }
            end

            def raised_objects
              @nodes.grep(Compiler::ASTIR::BareRubyAST::RaiseExceptionNode).flat_map { value(it) }
            end
          end
        end
      end
    end
  end
end
